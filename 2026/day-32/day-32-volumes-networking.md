# Docker Volumes and Networking (Day 32)

On Day 30 I saw that removing a container throws away everything it wrote. And every container I've run so far lived alone, nothing talked to anything else. Today fixes both: volumes, so data lives longer than the container, and networks, so containers can find each other by name.

Setup: Ubuntu 22.04 on WSL2, Docker Engine 29.10.1 inside Ubuntu.

Images I used today:

| Image | What for |
|---|---|
| `postgres:18-alpine` | the database in Tasks 1, 2 and 6 |
| `nginx:alpine` | the web server for the bind mount, and a service to call by name |
| `alpine:3.23` | a small box for ping, wget and looking inside volumes |

The database password in the commands (`practice123`) is a throwaway for containers that only live on my laptop for an hour.

My test data is the challenge itself: a `progress` table with one row per Docker day.

---

## Task 1: The problem, a database without a volume

```bash
docker volume ls
docker run -d --name throwaway-db -e POSTGRES_PASSWORD=practice123 postgres:18-alpine
until docker exec throwaway-db pg_isready -q -h 127.0.0.1; do sleep 1; done
docker exec throwaway-db psql -U postgres \
  -c "CREATE TABLE progress (day int PRIMARY KEY, topic text);" \
  -c "INSERT INTO progress VALUES (29, 'docker basics'), (30, 'images and containers'), (31, 'dockerfile');" \
  -c "SELECT * FROM progress;"

docker stop throwaway-db && docker rm throwaway-db

docker run -d --name throwaway-db -e POSTGRES_PASSWORD=practice123 postgres:18-alpine
until docker exec throwaway-db pg_isready -q -h 127.0.0.1; do sleep 1; done
docker exec throwaway-db psql -U postgres -c "SELECT * FROM progress;"
docker volume ls
```

- the `until` line waits until Postgres really takes connections. While the image sets up a new database, it first runs a temporary server that only listens on a local socket. Asking `127.0.0.1` waits for the real one
- `docker exec ... psql -U postgres` needs no password: inside the container psql talks to the server through a local socket, and the image trusts that
- `docker stop` first, so Postgres shuts down cleanly, then `docker rm`

![no volume](Screenshot/01-no-volume.png)

- `docker volume ls` at the start: empty, no volumes on my machine yet
- `postgres:18-alpine` wasn't on my machine, so `docker run` pulled it first
- `CREATE TABLE`, `INSERT 0 3`, and the `SELECT` showed my 3 rows: 29, 30, 31
- after `docker stop` and `docker rm` I started a new container with the same name and the same command
- `SELECT * FROM progress` in the new one: `ERROR:  relation "progress" does not exist`. Not only the rows, the whole table is gone. The new container started with a brand new, empty database
- then a surprise: `docker volume ls` showed **two** volumes with long random names. I never created a volume

What happened and why: a container writes into its own thin layer on top of the image (Day 30). `docker rm` deletes that layer. The new container is a fresh copy of the image, and the image never had my table.

### Where did the data go?

```bash
docker image inspect postgres:18-alpine --format 'VOLUME: {{json .Config.Volumes}}'
docker image inspect postgres:18-alpine --format '{{range .Config.Env}}{{println .}}{{end}}' | grep PGDATA
docker rm -f -v throwaway-db
docker volume ls
docker volume prune -f
docker volume ls
```

![orphan volumes](Screenshot/01b-orphan-volumes.png)

- `VOLUME: {"/var/lib/postgresql":{}}`: the postgres image itself says "this folder should be a volume". So each time I ran it without `-v`, Docker quietly made a new volume with a random name for that folder
- `PGDATA=/var/lib/postgresql/18/docker`: that's where Postgres keeps its data, inside that same folder
- so one random volume per container: `b9a53de2...` from the first container, `73cb3e9a...` from the second
- `docker rm -f -v throwaway-db`: `-v` also deletes the container's unnamed volumes. After it only `b9a53de2...` was left, the first container's
- `docker volume prune -f` deleted that one: `Total reclaimed space: 41.07MB`

So after the first `docker rm`, my table wasn't really deleted. It was lost: still on disk in `b9a53de2...`, 41 MB of it, but no container would ever look there again, because a new container gets a new empty volume. A volume without a name is easy to lose. Task 2 gives it a name.

---

## Task 2: A named volume

```bash
docker volume create tracker-data
docker run -d --name tracker-db -e POSTGRES_PASSWORD=practice123 \
  -v tracker-data:/var/lib/postgresql postgres:18-alpine
until docker exec tracker-db pg_isready -q -h 127.0.0.1; do sleep 1; done
docker exec tracker-db psql -U postgres \
  -c "CREATE TABLE progress (day int PRIMARY KEY, topic text);" \
  -c "INSERT INTO progress VALUES (29, 'docker basics'), (30, 'images and containers'), (31, 'dockerfile');"

docker stop tracker-db && docker rm tracker-db

docker run -d --name tracker-db-new -e POSTGRES_PASSWORD=practice123 \
  -v tracker-data:/var/lib/postgresql postgres:18-alpine
until docker exec tracker-db-new pg_isready -q -h 127.0.0.1; do sleep 1; done
docker exec tracker-db-new psql -U postgres -c "SELECT * FROM progress;"
docker volume ls
```

- `-v tracker-data:/var/lib/postgresql`: left of the colon is my volume, right is where it shows up inside the container. A plain name on the left means a Docker volume. A path starting with `/` would mean a folder on my machine, that's Task 3
- the path is `/var/lib/postgresql`, not `/var/lib/postgresql/data` like in older guides. In the Postgres 18 images the data moved one level down (`PGDATA=/var/lib/postgresql/18/docker`), and the image's own volume moved up to `/var/lib/postgresql`
- the second container has a different name on purpose. The data isn't tied to the old container, only to the volume

![named volume](Screenshot/02-named-volume.png)

- `docker volume create tracker-data` printed the name back
- same steps as Task 1: table, rows 29 to 31, then `docker stop` and `docker rm tracker-db`
- new container with a new name, `tracker-db-new`, and the same `-v tracker-data:/var/lib/postgresql`
- `SELECT * FROM progress`: all 3 rows are there. The container is new, the data isn't
- I typed `docker vloume ls` first and got `docker: unknown command: docker vloume`. Fixed it on the next line
- `docker volume ls`: only `tracker-data`. No random volume this time, because my named volume already sits on `/var/lib/postgresql`, the folder the image wanted a volume for

### Looking at the volume

```bash
docker volume inspect tracker-data
sudo ls /var/lib/docker/volumes/tracker-data/_data/18/docker
docker run --rm -v tracker-data:/peek alpine:3.23 du -sh /peek
docker stop tracker-db-new && docker rm tracker-db-new
docker volume ls
```

- `sudo ls`: Docker runs inside my Ubuntu, so the volume is a real folder on my WSL disk and I can look at it from outside the container
- the alpine line mounts the same volume into a second container while Postgres still has it, and asks how big it is

![volume inspect](Screenshot/02b-volume-inspect.png)

- `docker volume inspect tracker-data`:
  - `Mountpoint: /var/lib/docker/volumes/tracker-data/_data`, the real folder behind the volume
  - `Driver: local`, stored on this machine's own disk
  - `CreatedAt: 2026-12-12T12:21:33+05:30`, the moment I ran `docker volume create`, in my local time
- `sudo ls .../_data/18/docker`: Postgres's own files, like `PG_VERSION`, `base`, `global`, `pg_wal` and `postgresql.conf`. `postmaster.pid` is there because `tracker-db-new` was still running. My user can't open this folder, that's why it needs `sudo`
- `alpine:3.23` wasn't on my machine yet, so it got pulled here
- `du -sh /peek`: `39.3M`, close to the 41 MB lost volume from Task 1. A new Postgres database plus my tiny table is about 40 MB
- that `du` ran in a second container (alpine) while Postgres still used the volume. A volume doesn't belong to one container
- after `docker stop` and `docker rm tracker-db-new`, `docker volume ls` still shows `tracker-data`. Removing a container never touches a named volume

---

## Task 3: A bind mount

A folder in my WSL home, mounted straight into nginx:

```bash
mkdir -p ~/day32-live
cat > ~/day32-live/index.html <<'EOF'
<!doctype html>
<html>
<head><title>Day 32 - served from my folder</title></head>
<body style="font-family: sans-serif; background: #10202b; color: #e8f1f5; padding: 40px">
  <h1>This file lives in ~/day32-live on my WSL disk</h1>
  <p>Status: first draft</p>
</body>
</html>
EOF

docker run -d --name live-web -p 8032:80 \
  -v "$HOME/day32-live:/usr/share/nginx/html:ro" nginx:alpine
curl -s localhost:8032 | grep Status
```

- `-v "$HOME/day32-live:/usr/share/nginx/html:ro"`: a path on the left, so this is a bind mount. My folder sits on top of nginx's web folder. nginx's own welcome page is still in the image, it's just hidden while my folder is mounted there
- `:ro` makes the mount read-only for the container. nginx only needs to read the files
- I made the folder on the Linux side (`~`), not on my `S:` drive. Docker on WSL reads Linux files directly, files under `/mnt/s` have to go through Windows first, which is slower

![bind mount](Screenshot/03-bind-mount.png)

- `nginx:alpine` wasn't on my machine, so it got pulled first
- `curl ... | grep Status`: `<p>Status: first draft</p>`. nginx is serving my file, not its welcome page

Then I changed one line on my side and checked again. I ran this part in a second terminal window:

```bash
sed -i 's/Status: first draft/Status: changed on my machine, no rebuild, no restart/' ~/day32-live/index.html
curl -s localhost:8032 | grep Status

docker exec live-web sh -c 'echo hi > /usr/share/nginx/html/note.txt'

docker run --rm -v "$HOME/day32-live:/out" alpine:3.23 sh -c 'date > /out/from-container.txt'
ls -l ~/day32-live
curl -s localhost:8032/from-container.txt
```

- the `docker exec` line tries to write into the web folder from inside nginx, to test `:ro`
- the alpine line mounts the same folder without `:ro` and writes a file into it. I want to see who owns that file on my side, and whether nginx serves it

![bind mount edit](Screenshot/03b-bind-edit.png)

The second window is the one on the right.

- after `sed` changed the line in my file, `curl` showed `Status: changed on my machine, no rebuild, no restart`, in both windows. I edited a file on my side and the running container served the new version straight away. No `docker build`, no restart, because the container reads my folder directly
- `docker exec live-web sh -c 'echo hi > ...'`: `sh: can't create /usr/share/nginx/html/note.txt: Read-only file system`. That's `:ro`: nginx can read my folder but can't change it
- alpine mounted the same folder without `:ro` and wrote `from-container.txt`. `ls -l`:
  - `index.html`, owner `rax-linux`, my user
  - `from-container.txt`, owner `root`. The container ran as root, so the file it made on my disk belongs to root
- `curl localhost:8032/from-container.txt`: `Sat Dec 12 06:55:40 UTC 2026`. nginx served a file another container wrote a moment before. `ls -l` said `12:25` for that same moment: my Ubuntu shows India time, the alpine container has no time zone set, so it uses UTC
- `:ro` is a setting of the mount, not of the folder. The same folder was read-only for nginx and writable for alpine at the same time

I checked the page with `curl` only, I didn't take a browser screenshot this time.

### Named volume vs bind mount

| | Named volume (`tracker-data`) | Bind mount (`~/day32-live`) |
|---|---|---|
| What comes before the colon in `-v` | a name: `tracker-data` | a path: `$HOME/day32-live` |
| Where the files are | where Docker decides: `/var/lib/docker/volumes/tracker-data/_data` | where I decide: my own folder |
| Can I open them easily | no, I needed `sudo` just to list them | yes, I changed the page with a normal `sed` |
| Who makes it | Docker (`docker volume create`, or on its own, like the random ones in Task 1) | me, with `mkdir` |
| Best for | data the app owns, like a database | my own files while I work on them: code, config, a web page |

In one line: a volume is storage Docker looks after for the container, a bind mount is my own folder lent to the container.

---

## Task 4: The default bridge

```bash
docker network ls
docker network inspect bridge --format '{{json .IPAM.Config}}'
ip -br addr show docker0

docker run -d --name ping-left alpine:3.23 sleep 86400
docker run -d --name ping-right alpine:3.23 sleep 86400
docker network inspect bridge --format '{{range .Containers}}{{.Name}} {{.IPv4Address}}{{println}}{{end}}'

docker exec ping-left ping -c 2 ping-right
RIGHT_IP=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' ping-right)
echo "$RIGHT_IP"
docker exec ping-left ping -c 2 "$RIGHT_IP"
```

- no `--network`, so both land on the default `bridge`, like every container I ran on Days 29 to 31. On Day 30 `inspect` showed my nginx at `172.17.0.2` on this same network
- `sleep 86400` (one day) only keeps the containers alive, so I can `exec` into them
- `ip -br addr show docker0`: the host end of the bridge, in my Ubuntu

![default bridge](Screenshot/04-default-bridge.png)

- `docker network ls`: three networks that come with Docker: `bridge`, `host` and `none`
- `bridge` uses `172.17.0.0/16` with the gateway `172.17.0.1`. `ip -br addr show docker0` shows the same `172.17.0.1/16` on my Ubuntu. `docker0` is the host's side of this network, the address containers see as "the host" (Day 31's ping-demo pinged it)
- the containers on the bridge: `live-web 172.17.0.2`, `ping-left 172.17.0.3`, `ping-right 172.17.0.4`. live-web from Task 3 was still running, so it took `.2`, the same address my nginx had on Day 30. The new two got `.3` and `.4`
- by name: `ping: bad address 'ping-right'`. ping-left has no idea what "ping-right" means
- by IP: `172.17.0.4`, 2 of 2 answered, 0% loss, about 0.1 ms

On the default bridge the containers are connected and the IP works, but names don't.

---

## Task 5: My own network, my-app-net

This time the two containers are a small web service and a client that calls it:

```bash
docker network create my-app-net
docker network inspect my-app-net --format '{{json .IPAM.Config}}'
docker run -d --name api --network my-app-net nginx:alpine
docker run -d --name worker --network my-app-net alpine:3.23 sleep 86400

docker exec worker ping -c 2 api
docker exec worker wget -qO- http://api | grep title
docker exec worker nslookup api

docker exec worker cat /etc/resolv.conf
docker exec ping-left cat /etc/resolv.conf
```

- `api` is nginx, the service. `worker` is the client
- `wget -qO- http://api`: not just a ping, a real HTTP request to the service by its name
- the last two lines show where each container sends its DNS questions: `worker` on `my-app-net`, `ping-left` on the default bridge

![custom network](Screenshot/05-custom-network.png)

- `my-app-net` got its own range, `172.18.0.0/16` with the gateway `172.18.0.1`. The next free range after the bridge's `172.17`
- `ping -c 2 api`: `PING api (172.18.0.2)`. The name turned into an IP by itself, and 2 of 2 answered
- `wget -qO- http://api | grep title`: `<title>Welcome to nginx!</title>`. worker loaded the page from api by its name. api has no `-p` at all, it isn't published to my laptop, and worker still reached it
- `nslookup api`: the answer came from `Server: 127.0.0.11`, and it says `api` is `172.18.0.2`
- `/etc/resolv.conf` is the file that tells a container who to ask about names:
  - worker on my-app-net: `nameserver 127.0.0.11`, marked `(internal resolver)`, with `ExtServers: [host(172.20.64.1)]`
  - ping-left on the default bridge: `nameserver 172.20.64.1`, marked `(legacy)`

`172.20.64.1` came from my Ubuntu's own `/etc/resolv.conf`, the file says so (`Based on host file`). It's the DNS server my Ubuntu itself uses.

### Networks are walls, and a container can join more than one

```bash
API_IP=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' api)
echo "$API_IP"
docker exec ping-left ping -c 2 -W 2 "$API_IP"

docker network connect my-app-net ping-left
docker exec ping-left ping -c 2 api
docker exec ping-left cat /etc/resolv.conf
docker inspect -f '{{range $net, $cfg := .NetworkSettings.Networks}}{{$net}} {{$cfg.IPAddress}}{{println}}{{end}}' ping-left
```

- `ping-left` (default bridge) tries to reach `api` (my-app-net) by IP. By IP is what worked inside the default bridge in Task 4
- then `docker network connect` adds the running `ping-left` to `my-app-net`, and I try by name again

![connect network](Screenshot/05b-connect-network.png)

- api is `172.18.0.2`. From ping-left: `2 packets transmitted, 0 packets received, 100% packet loss`. In Task 4 the IP worked, here it doesn't. Two different networks are walled off from each other, knowing the IP isn't enough
- `docker network connect my-app-net ping-left` printed nothing, and right after it `ping -c 2 api` worked by name, 2 of 2
- ping-left's `resolv.conf` changed: before it was `nameserver 172.20.64.1` `(legacy)`, now it's `nameserver 127.0.0.11` `(internal resolver)`. Joining a custom network gave it Docker's DNS server. (I ran the `cat` twice by accident, same output both times)
- ping-left now has two IPs, one on each network: `bridge 172.17.0.3` and `my-app-net 172.18.0.4`

### Why names work on my-app-net and not on the default bridge

Every container has `/etc/resolv.conf`, which says who to ask when it meets a name like `api`.

- On a custom network, Docker gives every container its own small DNS server at `127.0.0.11`. Docker knows all the containers on that network by name, so `api` becomes `172.18.0.2`. Names it doesn't know, like `github.com`, it passes on to my normal DNS server, that's the `ExtServers` line
- On the default bridge Docker skips that and copies my host's DNS server (`172.20.64.1`) into the container. That server has never heard of `ping-right`, so: `bad address`. Docker even marks this setup as `(legacy)` in the file

The best proof was ping-left: the same container couldn't use names before `docker network connect`, and could right after. The only thing that changed was its DNS server, from `172.20.64.1` to `127.0.0.11`.

The default bridge is the old setup that Docker keeps for older setups that still use it. My rule from today: containers that need to talk to each other get their own network.

---

## Task 6: Put it together

A database on its own network, with the volume from Task 2, and an app container that talks to it by name:

```bash
# the network, then the database on it, with the volume from Task 2
docker network create tracker-net
docker run -d --name tracker-db --network tracker-net -e POSTGRES_PASSWORD=practice123 \
  -v tracker-data:/var/lib/postgresql postgres:18-alpine

# the checks
docker ps
docker run --rm --network tracker-net alpine:3.23 ping -c 2 tracker-db
docker run --rm --network tracker-net -e PGPASSWORD=practice123 postgres:18-alpine \
  psql -h tracker-db -U postgres -c "SELECT * FROM progress;"
```

- `tracker-data` is the same volume from Task 2. No container has used it since I removed `tracker-db-new`
- the alpine container is the first "app": it's on `tracker-net` too, and it pings the database by its name
- the last line is an app really talking to the database: the `postgres:18-alpine` image again, but only for its `psql` client. `-h tracker-db` is the database's name, `-U postgres` the user, `-c` the query. Over the network Postgres asks for the password, that's what `PGPASSWORD` gives it

![together](Screenshot/06-together.png)

- the two errors at the top are from running the first two lines a second time. My first try had already made `tracker-net` and `tracker-db`, and Docker won't make a second network or container with a name that's already taken
- `docker ps`: `tracker-db` up for 4 minutes, `PORTS 5432/tcp`. There's no `0.0.0.0:...->` part like `live-web` has, so the database isn't published to my laptop at all. Only containers on its network can reach it
- the first app pinged `tracker-db` by name and got `172.19.0.2`. `tracker-net` took the next range, `172.19`
- the second app ran `psql -h tracker-db` and got 4 rows:
  - 29, 30 and 31 are from Task 2. The volume kept them through three containers (`tracker-db`, `tracker-db-new`, and this new `tracker-db`) and onto a new network
  - 32 I added on my first try of this block, from an app container with the same kind of psql command (an `INSERT` instead of a `SELECT`)

The app never used an IP. Same network plus the database's name, and it connected. That's how a real app finds its database: its setting just says `tracker-db`, and that keeps working even when the database container comes back with a different IP.

---

## Cleanup

```bash
docker rm -f live-web ping-left ping-right api worker tracker-db
docker network rm my-app-net tracker-net
docker volume rm tracker-data
docker image rm postgres:18-alpine nginx:alpine alpine:3.23
rm -rf ~/day32-live
docker ps -a; docker network ls; docker volume ls; docker images
```

`docker volume rm tracker-data` is the one line today that really deletes the database.

![cleanup](Screenshot/07-cleanup.png)

- removed the 6 containers, both of my networks, the `tracker-data` volume (now my `progress` table is really gone), the 3 images and `~/day32-live`
- `rm -rf ~/day32-live` worked without `sudo`, even with the root-owned `from-container.txt` inside. Whether I can delete a file depends on the folder it's in, and that folder is mine
- at the end: no containers, only the 3 built-in networks, no volumes, no images

---

## What I learned

- A container's own files die with `docker rm`. My `progress` table was gone in Task 1
- The postgres image asks for a volume by itself (`VOLUME /var/lib/postgresql`). Without `-v`, Docker makes one with a random name, and every new container gets a new empty one. My "deleted" table was sitting there as 41 MB until I pruned it
- A named volume fixes it. My rows stayed through three containers and a move to another network
- `docker volume inspect` shows where a volume really lives: `/var/lib/docker/volumes/<name>/_data`
- A bind mount lends my own folder to a container. I edited the page and nginx served it at once, no rebuild. `:ro` kept the container from writing to it
- Files a root container writes into my folder belong to root on my side
- The default bridge connects containers by IP only. A custom network adds Docker's DNS at `127.0.0.11`, and that's why names work there
- Two networks can't reach each other, not even by IP. `docker network connect` puts a container on a second network
- Containers on the same network don't need `-p` to talk. `-p` is only for reaching a container from my laptop
