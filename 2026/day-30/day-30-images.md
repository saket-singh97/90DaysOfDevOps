# Docker Images and Container Lifecycle (Day 30)

Day 29 was about running containers. Today was about what sits under them: the image, the layers it is made of, and every state a container can be in between `create` and `rm`.

Setup: same as Day 29, Ubuntu 22.04 on WSL2 with Docker Engine installed inside Ubuntu. I removed every image at the end of Day 29, so every pull today started from zero.

---

## Task 1: Docker images

### Pull three images and compare sizes

```bash
docker images
docker pull nginx
docker pull ubuntu
docker pull alpine
docker images
```

![pull images](Screenshot/01-pull-images.png)

- `docker version` printed `29.10.1` for the server, so the daemon was up, and the first `docker images` was empty, the Day 29 cleanup held
- every pull shows its layers one by one: 7 `Pull complete` lines for nginx, 2 for ubuntu, 1 for alpine. The extra `Download complete` lines are the small files that describe the image (manifest and config), not filesystem layers
- `docker images` on Docker 29 has two size columns:

| Image | Disk usage | Content size |
|---|---|---|
| `alpine:latest` | 13.1 MB | 3.96 MB |
| `ubuntu:latest` | 163 MB | 45.9 MB |
| `nginx:latest` | 255 MB | 69.8 MB |

Content size is what came over the network (compressed). Disk usage is after unpacking. Alpine is about 12 times smaller than ubuntu on disk.

One more thing: on Day 29 nginx was 243 MB, today it's 255 MB with a different image ID. The `latest` tag got a new image in between (the history below says the image was built 19 hours ago, nginx 1.31.11 instead of 1.31.10). `latest` is a label that moves, not a fixed version.

### Why is alpine so much smaller than ubuntu?

Both are a Linux userland for a container, but they are built for different goals:

- **ubuntu** brings the normal GNU tools (`ls`, `cp`, `grep` and the rest are separate programs), `bash`, `apt`, and glibc as the C library. Everything you'd expect on an Ubuntu server is there
- **alpine** is made to be tiny. One program, BusyBox, plays the part of almost every command, the C library is musl instead of glibc, and the shell is `sh`, not `bash`

Small means faster pulls and less to patch. The price is compatibility: a program built against glibc may not run on musl.

I checked it from inside both images:

```bash
docker run --rm ubuntu ls -l /bin/ls
docker run --rm alpine ls -l /bin/ls
docker run --rm ubuntu ls /usr/bin | wc -l
docker run --rm alpine ls /usr/bin | wc -l
docker run --rm alpine sh -c 'ls /bin/bash'
```

![ubuntu vs alpine](Screenshot/02-ubuntu-vs-alpine.png)

- alpine: `/bin/ls -> /bin/busybox`, a 12-byte link. `ls` is not its own program, it's BusyBox answering to the name `ls`
- ubuntu: `/bin/ls -> ../lib/cargo/bin/coreutils/ls`. I expected a normal GNU `ls` binary here, but Ubuntu 26.04 ships the Rust rewrite of coreutils (that's what `cargo` in the path means). Still a full set of real tools, just written in another language
- `/usr/bin` has 393 entries in ubuntu and 144 in alpine
- `ls /bin/bash` in alpine: `No such file or directory`. There's only `sh`, so `docker exec -it <alpine-container> bash` would fail, I'd have to use `sh`
- `--rm` removed each container as soon as its command finished, so these 5 test runs left nothing behind in `docker ps -a`

### Inspect an image, then remove one

```bash
docker image inspect nginx --format 'OS/Arch:    {{.Os}}/{{.Architecture}}
Entrypoint: {{.Config.Entrypoint}}
Cmd:        {{.Config.Cmd}}
Ports:      {{.Config.ExposedPorts}}
WorkingDir: {{.Config.WorkingDir}}
Layers:     {{len .RootFS.Layers}}'
for i in nginx ubuntu alpine; do echo "$i: $(docker image inspect -f '{{len .RootFS.Layers}}' $i) layers"; done
docker rmi alpine
docker images
```

![inspect and rmi](Screenshot/03-inspect-rmi.png)

`docker image inspect` returns a long JSON. With `--format` I picked out only the parts I wanted:

- `OS/Arch: linux/amd64`
- `Entrypoint: [/docker-entrypoint.sh]` and `Cmd: [nginx -g daemon off;]`. When the container starts, Docker runs the entrypoint script with the Cmd as its arguments. The script does some setup and then starts nginx. `daemon off;` keeps nginx in the foreground, because a container stops when its main process ends
- `Ports: map[80/tcp:{}]`. The image says nginx listens on 80. This alone doesn't publish anything, that's still `-p`'s job
- `WorkingDir:` is empty, so commands run from `/`
- layers: nginx 7, ubuntu 2, alpine 1

`docker rmi alpine` printed `Untagged: alpine:latest` and `Deleted: sha256:...`. It worked straight away because no container was using alpine (the `--rm` ones were already gone). `docker images` now shows only nginx and ubuntu.

---

## Task 2: Image layers

```bash
docker image history nginx
```

![image history](Screenshot/04-history.png)

Read it from the bottom up, that's the build order:

- bottom line, 2 weeks ago, `87.7MB`: `debian.sh ... 'trixie'`. That's the Debian 13 base image. nginx is built on top of it, which is why the shell inside nginx on Day 29 turned out to be Debian 13
- `LABEL` and a row of `ENV` lines (`NGINX_VERSION=1.31.11`, `NJS_VERSION`, `PKG_RELEASE`...): all `0B`
- one big `RUN`, `97.1MB`. That's where nginx gets installed with apt. It's the largest layer
- `COPY docker-entrypoint.sh` and four `COPY` lines for the scripts in `/docker-entrypoint.d/`, between 8 kB and 16 kB each
- `ENTRYPOINT`, `EXPOSE`, `STOPSIGNAL SIGQUIT`, `CMD`: all `0B` again
- only the top row has an image ID. The others say `<missing>`, because I pulled the image instead of building it, so those steps don't exist as separate images on my machine

Counting the rows that have a size: the base, the `RUN`, and 5 `COPY` lines. 7 in total, the same number `inspect` gave for `Layers` and the same number of `Pull complete` lines in screenshot 01. Only steps that write files make a real layer.

`STOPSIGNAL SIGQUIT` was new to me. `docker stop` doesn't always send SIGTERM, it sends whatever the image asks for. For nginx that's SIGQUIT, which tells nginx to finish its current requests and then exit.

### What layers are and why Docker uses them

An image is not one big file. It is a stack of layers, and each layer holds only what changed compared to the layer below it. Every step that writes files when the image is built (installing packages, copying files) becomes a new layer. Docker stacks them, and the container sees one normal filesystem.

Steps that only change settings (`CMD`, `EXPOSE`, `ENV`, `ENTRYPOINT`, `STOPSIGNAL`) write no files, so their layer is `0B`. They change how the container starts, not what's on the disk.

All the layers of an image are read-only. When I run a container, Docker adds one thin writable layer on top for that container only. That's how many containers can share one image without touching each other's files.

Why Docker does it this way:

- **Pull only what's missing.** Layers are stored by their hash. If I already have a layer, Docker doesn't download it again
- **Share on disk.** Ten images built on the same base keep that base once, not ten times
- **Fast rebuilds.** When I build my own image, only the step I changed and the steps after it run again. Everything before comes from cache

---

## Task 3: Container lifecycle

One container, every state, and `docker ps -a` after each step. A small shell function saves me from typing the same `ps` line eight times:

```bash
st() { docker ps -a --filter name=life --format '{{.Names}}: {{.Status}}'; }

docker create --name life nginx;  st
docker start life;                st
docker pause life;                st
docker unpause life;              st
docker stop life;                 st
docker restart life;              st
docker kill life;                 st
docker rm life;                   st; echo "(nothing above = gone)"
```

![lifecycle](Screenshot/05-lifecycle.png)

| Step | What `docker ps -a` said | What happened |
|---|---|---|
| `create` | `Created` | the container exists, but no process runs. `create` printed the full container ID |
| `start` | `Up Less than a second` | nginx starts |
| `pause` | `Up 5 seconds (Paused)` | every process in it is frozen, not stopped. Memory stays as it is |
| `unpause` | `Up 9 seconds` | carries on where it was. The uptime kept counting while it was paused |
| `stop` | `Exited (0)` | asked nginx to quit (with SIGQUIT, see Task 2). It finished cleanly, exit code 0 |
| `restart` | `Up Less than a second` | started again, the uptime starts from zero |
| `kill` | `Exited (137)` | SIGKILL straight away, no chance to clean up. 137 = 128 + 9, and 9 is SIGKILL |
| `rm` | nothing | the container is gone |

`stop` vs `kill` is the important pair. `stop` lets the app finish what it's doing (Docker waits 10 seconds by default, then kills it anyway). `kill` is like pulling the power cable. The exit code tells you afterwards which one happened: 0 here, 137 there.

The state that surprised me is `Created`. Day 29's `docker run` is really `create` plus `start` in one command.

---

## Task 4: Working with a running container

### Logs, and logs in follow mode

```bash
docker run -d --name web -p 8080:80 nginx
curl -s -o /dev/null -w "%{http_code}\n" http://localhost:8080
docker logs web
```

Then follow mode with two Ubuntu windows side by side.

Window 1:

```bash
docker logs -f --tail 0 web
```

Window 2:

```bash
for i in 1 2 3; do curl -s -o /dev/null http://localhost:8080; sleep 2; done
```

![logs follow](Screenshot/06-logs-follow.png)

- the first `curl` returned `200`
- `docker logs web` shows everything since the start: the entrypoint running each script in `/docker-entrypoint.d/` (the same files from the `COPY` layers in Task 2), then nginx's own lines: `nginx/1.31.11`, `built by gcc 14.2.0 (Debian 14.2.0-19)`, and `OS: Linux 6.18.58.1-microsoft-standard-WSL2`. Even nginx sees my WSL kernel, not a Debian one
- `start worker process 29` to `40`: 12 workers. One of the entrypoint scripts (`30-tune-worker-processes.sh`) sets one worker per CPU
- the last line is my curl: `172.17.0.1 ... "GET / HTTP/1.1" 200 896 "-" "curl/7.81.0"`. 172.17.0.1 is the host side of the Docker network, and curl 7.81.0 is the one in my Ubuntu 22.04

My first try went wrong: I started `docker logs -f` and ran the curl loop in the same window. `-f` holds the terminal, so I pressed Ctrl+C, which printed `read unix @->/run/docker.sock: use of closed network connection`. That only means the client closed its connection to the daemon, nothing broke. Then I ran the loop there anyway, before starting `-f` again.

Those 3 requests never showed up in follow mode, because `--tail 0` means "no old lines, only new ones from now on". Then I did it properly: `docker logs -f --tail 0 web` in the left window, the loop in the right one. Three lines appeared live at `15:55:16`, `15:55:18` and `15:55:20`, two seconds apart, the same as the `sleep 2` in the loop.

### Exec: go inside, and run one command without going inside

```bash
docker exec -it web bash
```

Inside the container:

```bash
ls /
ls /etc/nginx
ls -l /var/log/nginx
cat /usr/share/nginx/html/index.html | head -5
exit
```

Back on my shell, one command each without entering:

```bash
docker exec web ls /usr/share/nginx/html
docker exec web nginx -t
```

![exec](Screenshot/07-exec.png)

- the prompt changed to `root@9ba0e3bea646:/#`: root user, hostname is the container ID, starting in `/`
- `ls /` looks like a normal Linux root, plus two things that aren't normal: `docker-entrypoint.d` and `docker-entrypoint.sh`. Those are the `COPY` layers from Task 2, sitting right where the image put them
- `/etc/nginx`: `nginx.conf`, `conf.d`, `mime.types` and the rest, a normal nginx setup
- `ls -l /var/log/nginx` answered a question I had from Day 29: `access.log -> /dev/stdout` and `error.log -> /dev/stderr`. nginx thinks it's writing log files, but they're links to the process output, and that output is what `docker logs` collects. That's why the access lines show up in `docker logs` with no extra setup
- `index.html` is the "Welcome to nginx!" page I saw in the browser on Day 29

One command without going inside, each finishes and gives my shell back:

- `docker exec web ls /usr/share/nginx/html`: `50x.html` and `index.html`
- `docker exec web nginx -t`: `syntax is ok` and `test is successful`. A handy way to check the config of a running container before reloading it

### Inspect the container: IP, ports, mounts

```bash
docker inspect web --format 'IP:     {{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}
Ports:  {{json .NetworkSettings.Ports}}
Mounts: {{json .Mounts}}'
docker port web
IP=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' web)
curl -s http://$IP | grep title
```

![inspect container](Screenshot/08-inspect-container.png)

- `IP: 172.17.0.2`. The container's own address on Docker's default bridge network. My side of that network is `172.17.0.1`, the address in the access log
- `Ports`: `80/tcp` is published on `0.0.0.0:8080` and on `[::]:8080`, so both IPv4 and IPv6 on the host. `docker port web` shows the same thing in a shorter form
- `Mounts: []`. No volumes, nothing from my disk is inside. Everything this container writes lives in its own writable layer and is gone with `docker rm`
- `curl http://172.17.0.2` (straight to the container IP, port 80, no 8080) also returned `Welcome to nginx!`. From inside WSL I can reach the container directly on the bridge network. `-p` is for everything outside, like my Windows browser on Day 29

The `{{range .NetworkSettings.Networks}}` part loops over the networks the container is on. There's only one here, `bridge`, so it prints one IP.

---

## Task 5: Cleanup

```bash
docker system df
docker stop $(docker ps -q)
docker rm $(docker ps -aq)
docker image prune -a
docker system df
docker images
```

![cleanup](Screenshot/09-cleanup.png)

`docker system df` before:

| Type | Total | Active | Size | Reclaimable |
|---|---|---|---|---|
| Images | 2 | 1 | 417.3 MB | 162.7 MB (38%) |
| Containers | 1 | 1 | 90.11 kB | 0 B |
| Local Volumes | 0 | 0 | 0 B | 0 B |
| Build Cache | 0 | 0 | 0 B | 0 B |

- 2 images, 1 active: `web` was still using nginx. Only ubuntu (about 163 MB) counted as reclaimable, Docker won't free an image a container still needs
- the container itself is only 90.11 kB. That's its writable layer, what it changed on top of the image. The 255 MB of nginx is shared, not copied
- `docker stop $(docker ps -q)`: `ps -q` gives the IDs of running containers, `stop` stops them all. Only one here, `9ba0e3bea646`
- `docker rm $(docker ps -aq)`: `-a` adds the stopped ones, so this removes every container
- `docker image prune -a` warned `This will remove all images without at least one container associated to them` and asked `[y/N]`. Without `-a` it would only remove untagged leftover images. With no containers left, every image was unused: nginx and ubuntu were both untagged and deleted. `Total reclaimed space: 417.3MB`
- `docker system df` after: all zeros, and `docker images` is empty

The order matters, same as Day 29: containers first, then images.

---

## What I learned

- An image is a stack of read-only layers. Only steps that write files make a layer, settings like `ENV`, `CMD` and `EXPOSE` show up as `0B`. nginx: 7 layers, the same count in `history`, `inspect` and the pull output
- A container is the image plus one thin writable layer of its own. My running nginx was 90 kB on top of a shared 255 MB image
- alpine is small because BusyBox stands in for almost every command and it has no bash. 13.1 MB against ubuntu's 163 MB
- `latest` moves. nginx went from 1.31.10 to 1.31.11 between Day 29 and today, and the image size changed with it
- Lifecycle: `create` makes a container without starting it, `pause` freezes it, `stop` asks it to quit (exit 0), `kill` ends it at once (exit 137). `docker run` is `create` plus `start`
- nginx's log files are links to stdout and stderr, and that's why `docker logs` works. `logs -f --tail 0` shows only new lines, live
- `docker inspect --format` picks out the IP, ports and mounts from the long JSON. The container IP works from inside WSL, `-p` is for the outside
- `docker system df` before cleaning shows what can go. `image prune -a` only removes images no container uses
