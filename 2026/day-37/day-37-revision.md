# Day 37 – Docker Revision & Cheat Sheet

No new tool today. I went back over Days 29 to 36, checked what I can really do, answered 8 questions from memory, and redid the parts I'm not sure about.

My cheat sheet is in [docker-cheatsheet.md](docker-cheatsheet.md). Every command in it is one I ran myself, with the day next to it.

Setup: WSL2 Ubuntu 22.04, Docker Engine inside Ubuntu (not Docker Desktop).

```bash
docker --version
docker compose version
docker system df
```

![start](Screenshot/01-start.png)

- `Docker version 29.10.1` and `Docker Compose version v5.8.1`, same as the last few days
- Images 0, containers 0, volumes 0. My Day 36 cleanup worked for those
- but **Build Cache: 12, 278.9MB**, all of it reclaimable. `docker images` was empty on Day 36, and Docker was still using 278.9MB. That's the leftover from building book-shelf. I clear it at the end today

---

## Self-check

I marked each one as **can do**, **shaky** or **haven't done**, based on what I actually did, not what I've read.

| # | Skill | Mark | Where I did it |
|---|---|---|---|
| 1 | Run a container from Docker Hub (interactive + detached) | can do | Day 29: `ubuntu bash` with `-it`, nginx with `-d` |
| 2 | List, stop, remove containers and images | can do | Days 29, 30 |
| 3 | Explain image layers and how caching works | can do | Day 31 `layer-order`, Day 34 `CACHED` steps |
| 4 | Write a Dockerfile from scratch (FROM, RUN, COPY, WORKDIR, CMD) | can do | Day 31, Day 36 |
| 5 | Explain CMD vs ENTRYPOINT | **shaky** | Day 31. `docker run cmd-demo world` still surprised me |
| 6 | Build and tag a custom image | can do | Days 31, 35 |
| 7 | Create and use named volumes | can do | Day 32 `tracker-data`, Day 36 `shelf-data` |
| 8 | Use bind mounts | **shaky** | Day 32, only once. I never checked who owns the files the container makes |
| 9 | Create custom networks and connect containers | can do | Day 32 `my-app-net`, `network connect` |
| 10 | Write a docker-compose.yml for a multi-container app | can do | Days 33, 34, 36 |
| 11 | Use environment variables and .env files in Compose | can do | Days 33, 34, 36 |
| 12 | Write a multi-stage Dockerfile | can do | Day 35 `pocket-app`, Day 36 |
| 13 | Push an image to Docker Hub | can do | Day 35 `pocket-app`, Day 36 `book-shelf` |
| 14 | Use healthchecks and depends_on | can do | Day 34 postgres, Day 36 mongo |

So I'll redo **#5 CMD vs ENTRYPOINT** and **#8 bind mounts** today, with new examples.

---

## Quick-fire questions

I answered from memory first, then checked each one against my own notes or a test today.

**1. Image vs container?**
An image is the saved, read-only package: the app plus everything it needs. A container is a running copy of an image, with its own small layer on top where it can write.
One image can make many containers. Day 34: `--scale counter=3` made 3 containers from one image.

**2. What happens to data inside a container when you remove it?**
It goes away with the container. Only data in a volume or a bind mount stays.
Day 32: I made a table in `throwaway-db`, removed the container, started a new one, and got `relation "progress" does not exist`. Day 36: my 3 books stayed because they were in the `shelf-data` volume.

**3. How do two containers on the same custom network talk?**
By name. On my own network Docker answers "what's the IP of `api`?" for me.
Day 32: `ping api` worked on `my-app-net`. On the default `bridge`, `ping ping-right` gave `bad address`.

**4. `docker compose down -v` vs `docker compose down`?**
Both remove the containers and the network. Plain `down` keeps the volumes. `-v` deletes them too, so the data is gone.
Day 34: `down -v` also removed `visit-stack_visit-db-data`. Day 36: plain `down`, and the books were still there after `up`.

**5. Why are multi-stage builds useful?**
The tools I need to build the app stay in the first stage. The final image only gets the finished app, so it's much smaller.
Day 35: 1.37GB with one stage, 3.79MB with `FROM scratch`.

**6. COPY vs ADD?**
Both copy files from my folder into the image. `ADD` also unpacks a `.tar.gz` file, and it can download from a URL. I use `COPY` unless I need that.
I had never used `ADD`, so I tested it today (below). `ADD` unpacked my `.tar.gz`, `COPY` kept it packed.

**7. What does `-p 8080:80` mean?**
Port 8080 on my machine goes to port 80 inside the container. Left side is mine, right side is the container.
Day 29: nginx on `8080:80`. Day 36: `8036:3000`, so I open `localhost:8036` and the app listens on 3000.

**8. How do you check how much disk space Docker is using?**
`docker system df`. It shows images, containers, volumes and build cache, and how much of each I can free.
Used it on Day 30, and again today. It showed 278.9MB of build cache even with 0 images.

---

## Redo 1: CMD vs ENTRYPOINT

Two tiny images in [`redo-entrypoint/`](redo-entrypoint/), both on `alpine:3.25`:

| File | What's in it |
|---|---|
| `Dockerfile.cmd` | `CMD ["echo", "hi from CMD"]` |
| `Dockerfile.both` | `ENTRYPOINT ["echo", "hi"]` and `CMD ["there"]` |

```bash
D37="/mnt/s/Devops Training/90DaysOfDevOps/2026/day-37"
cd "$D37/redo-entrypoint"
docker build -q -t say:cmd -f Dockerfile.cmd .
docker build -q -t say:both -f Dockerfile.both .
```

```bash
docker run --rm say:cmd
docker run --rm say:cmd uname
docker run --rm say:both
docker run --rm say:both Saket
docker image inspect say:both --format 'ENTRYPOINT={{.Config.Entrypoint}} CMD={{.Config.Cmd}}'
```

![cmd vs entrypoint](Screenshot/02-entrypoint.png)

| Command | Output | Why |
|---|---|---|
| `docker run --rm say:cmd` | `hi from CMD` | nothing after the image name, so the `CMD` runs |
| `docker run --rm say:cmd uname` | `Linux` | `uname` replaced the whole `CMD`. `echo` didn't run at all |
| `docker run --rm say:both` | `hi there` | `ENTRYPOINT` `echo hi` + the default `there` from `CMD` |
| `docker run --rm say:both Saket` | `hi Saket` | `Saket` replaced only the `CMD` part. `echo hi` stayed |
| `docker image inspect say:both` | `ENTRYPOINT=[echo hi] CMD=[there]` | the image keeps both, separately |

- `-q` on the build prints only the new image's ID (`sha256:30547f...` and `sha256:761dff...`) instead of all the build steps
- the easy way to remember it now: what I type after the image name **always replaces `CMD`**. If there's an `ENTRYPOINT`, it stays in front. If there isn't, my words become the whole command
- that's why `docker run cmd-demo world` failed on Day 31: there was no `ENTRYPOINT`, so `world` became the command

---

## Redo 2: Bind mounts, and who owns the files

A bind mount puts my own folder inside the container. Today I wanted to see who owns a file when the container writes it, and what `:ro` really blocks.

```bash
mkdir -p ~/day37-share
docker run --rm -v "$HOME/day37-share:/share" alpine:3.25 sh -c 'echo made by root > /share/a.txt'
docker run --rm --user "$(id -u):$(id -g)" -v "$HOME/day37-share:/share" alpine:3.25 sh -c 'echo made by me > /share/b.txt'
ls -l ~/day37-share
docker run --rm -v "$HOME/day37-share:/share:ro" alpine:3.25 sh -c 'echo test > /share/c.txt'
```

- `--user "$(id -u):$(id -g)"`: run the container as my own Ubuntu user instead of root
- `:ro` at the end: the container can read the folder but not write to it

![bind mount owner](Screenshot/03-bind-owner.png)

- `Unable to find image 'alpine:3.25' locally`, then it downloaded it. But my build a minute before had already used `alpine:3.25`. The build keeps its base image in the build cache, not in my image list, so `docker run` had to download it again. I saw the same thing on Day 31 with `ubuntu:26.04`
- `ls -l` on my Ubuntu side:
  - `a.txt` belongs to **`root root`**. The container ran as root, and root inside the container is root on my machine too
  - `b.txt` belongs to **`rax-linux rax-linux`**, that's me, because of `--user "$(id -u):$(id -g)"`
- with `:ro`: `sh: line 0: can't create /share/c.txt: Read-only file system`. The container could see the folder but not write to it
- why this matters: if a container writes files as root into my folder, I may not be able to edit them later without `sudo`. `--user` fixes that
- I could still delete `a.txt` in cleanup without `sudo`, because the folder itself is mine

---

## Test: COPY vs ADD

I had never used `ADD`. The [`copy-vs-add/Dockerfile`](copy-vs-add/Dockerfile) puts the same `.tar.gz` file into the image twice, once with `COPY` and once with `ADD`. I build it from a copy in my home folder, so the tar file doesn't end up in my repo.

```bash
rm -rf ~/day37-add && cp -r "$D37/copy-vs-add" ~/day37-add && cd ~/day37-add
echo "I was inside a tar file" > note.txt
tar -czf note.tar.gz note.txt && rm note.txt
docker build -q -t add-test .
docker run --rm add-test
```

![copy vs add](Screenshot/04-copy-add.png)

- `/by-copy:` has `note.tar.gz`. `COPY` put the file in exactly as it was, still packed
- `/by-add:` has `note.txt`. `ADD` saw a `.tar.gz` and unpacked it
- `cat /by-add/note.txt` printed `I was inside a tar file`, so the file came out of the tar fine
- this is why `COPY` is the normal choice. With `ADD` the result depends on what kind of file it gets, and that's easy to miss when reading a Dockerfile

---

## Cleanup

```bash
docker system df
docker rmi say:cmd say:both add-test alpine:3.25
docker builder prune -f
rm -rf ~/day37-share ~/day37-add
docker system df
```

![cleanup](Screenshot/05-cleanup.png)

Before cleanup:
- Images: **4**, 13.14MB in total. That's `say:cmd`, `say:both`, `add-test` and `alpine:3.25`. Only 13MB for 4 images, because the 3 images I built all use the same alpine layer
- RECLAIMABLE for images said only `133.3kB (1%)`, even with no containers running. I'm not sure why. My guess is that Docker counts only each image's own part, and the alpine layer is shared by all 4. After `docker rmi` it went to 0B anyway
- Build Cache: 19 entries, 278.9MB

Cleanup:
- `docker rmi` printed `Untagged` and `Deleted` for all 4 images
- `docker builder prune -f` listed every cache entry. Some were from `37 hours ago` (my Day 36 build), the rest from today. The biggest was `224.3MB`. `Total: 278.9MB`

After:
- all 4 rows are `0` and `0B`. Images, containers, volumes and build cache are all empty now

---

## What I learned

- Revision showed me which things I only did once. Doing them again with a new example taught me more than reading my old notes would have
- What I type after the image name always replaces `CMD`. `ENTRYPOINT` stays in front. That one line explains all the outputs from Day 31 and today
- A container running as root makes files owned by root in my bind-mounted folder. `--user "$(id -u):$(id -g)"` makes them mine. `:ro` stops all writes
- `ADD` unpacks `.tar.gz` files, `COPY` doesn't. I'll keep using `COPY`
- `docker images` being empty doesn't mean Docker is using no space. The build cache had 278.9MB. `docker system df` shows everything, and `docker builder prune` clears the cache
- Base images used in a build stay in the build cache, so `docker run` may still download them
- After today I'd mark **#5 CMD vs ENTRYPOINT** and **#8 bind mounts** as **can do**
