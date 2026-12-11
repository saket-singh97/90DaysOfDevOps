# Dockerfile: Build Your Own Images (Day 31)

Until now I only ran images somebody else built. Today I wrote the recipe myself. After Day 30 I know an image is a stack of layers, so today I could watch my own Dockerfile lines turn into those layers.

Setup: Ubuntu 22.04 on WSL2, Docker Engine 29.10.1 inside Ubuntu. Every task has its own folder here with its Dockerfile.

I pinned my base images (`ubuntu:26.04`, `alpine:3.23`) instead of using `latest`. On Day 30 `nginx:latest` turned into a different image overnight, and I want my Dockerfile to build the same thing tomorrow.

The repo sits on my Windows `S:` drive, which WSL sees under `/mnt/s`. The path has a space, so I keep it in a variable and always quote it:

```bash
D31="/mnt/s/Devops Training/90DaysOfDevOps/2026/day-31"
```

---

## Task 1: My first Dockerfile

[`my-first-image/Dockerfile`](my-first-image/Dockerfile):

```dockerfile
FROM ubuntu:26.04

# curl, plus the CA certificates it needs to talk https
RUN apt-get update \
    && apt-get install -y --no-install-recommends curl ca-certificates \
    && rm -rf /var/lib/apt/lists/*

CMD ["echo", "Hello from my custom image!"]
```

How I read it:

- `FROM` is the starting point, my image is ubuntu 26.04 plus whatever I add
- `RUN` happens once, while the image is built. Whatever it writes to disk becomes a new layer. I kept update, install and cleanup in one `RUN` on purpose: three separate `RUN`s would make three layers, and the package lists deleted in the third would still be stored in the first
- `--no-install-recommends` installs only curl and what it really needs. Without it apt pulls in extra suggested packages. That's also why I list `ca-certificates` myself: without it curl can't check https certificates
- `CMD` is the default command when a container starts, and only then

```bash
cd "$D31/my-first-image"
cat Dockerfile
docker build -t my-ubuntu:v1 .
```

![build](Screenshot/01-build.png)

- `Building 20.7s (6/6) FINISHED`. Almost all of it was my `RUN` line: `14.7s` for apt-get. The rest is pulling the base and saving the result
- `FROM docker.io/library/ubuntu:26.04@sha256:a8417def3fc3...`. Docker turned my tag into an exact digest. It's the same `a8417def3fc3` that `ubuntu:latest` had on Day 30, so today `latest` and `26.04` point at the same image. The difference: `26.04` will stay on 26.04, `latest` won't
- the base came in 2 layers again (407 B and 42.17 MB), like on Day 30
- my Dockerfile has two steps after `FROM`, so BuildKit counted `[1/2] FROM` and `[2/2] RUN`. `CMD` isn't a build step at all, it's only saved as a setting
- there's no `load build context` step here, only `transferring context: 2B` for the missing `.dockerignore`. This Dockerfile has no `COPY`, so Docker didn't need any of my files
- the last lines, `naming to docker.io/library/my-ubuntu:v1`: a name without a registry is short for a Docker Hub name

```bash
docker run --rm my-ubuntu:v1
docker run --rm my-ubuntu:v1 curl -s -o /dev/null -w "%{http_code}\n" https://github.com
docker images
docker image history my-ubuntu:v1
```

![run and history](Screenshot/01b-run-history.png)

- `docker run --rm my-ubuntu:v1` printed `Hello from my custom image!`, that's my `CMD`
- with `curl ...` after the image name, my `CMD` was replaced and curl ran instead. It got `200` from `https://github.com`, so curl and the certificates both work inside my image
- `docker images`: `my-ubuntu:v1`, 195 MB on disk, 51.6 MB content. The base `ubuntu:26.04` didn't show up as its own line, even though the build pulled it
- `docker image history my-ubuntu:v1`, top to bottom:
  - `CMD ["echo" "Hello from my custom image!"]`, `0B`, created about a minute ago. My line
  - `RUN /bin/sh -c apt-get update ...`, `26.2MB`. My line. curl and its certificates cost 26 MB
  - everything below is 2 weeks old, the ubuntu base: one `117MB` layer, a `12.3kB` layer and several `0B` settings rows. The comments say `umoci` and `rockcraft`, so Canonical builds its ubuntu image with different tools than the `debian.sh` I saw in nginx's history on Day 30

My `RUN` shows up as `/bin/sh -c apt-get update ...`. I wrote `RUN` in shell form (no square brackets), and Docker runs that through `/bin/sh -c`. The `&&` chain only works because a shell runs it.

---

## Task 2: Every instruction in one Dockerfile

A tiny website served by BusyBox's own web server. [`tiny-site/Dockerfile`](tiny-site/Dockerfile):

```dockerfile
FROM alpine:3.23

# busybox httpd lives in busybox-extras on alpine
RUN apk add --no-cache busybox-extras

# the web root, httpd serves the current folder
WORKDIR /srv/site

COPY index.html .

# runs at build time, so this timestamp is frozen into the image
RUN date -u > built-at.txt

EXPOSE 3000

# -f keeps httpd in the foreground, -v logs each request
CMD ["busybox-extras", "httpd", "-f", "-v", "-p", "3000"]
```

- `FROM alpine:3.23`: small base, no web server in it yet
- `RUN apk add --no-cache busybox-extras`: installs the package that has `httpd`. `--no-cache` means apk doesn't keep its package index in the image
- `WORKDIR /srv/site`: creates the folder and moves into it. Every later line, and the running container, starts from here. httpd serves the folder it starts in, so `WORKDIR` is my web root without any extra setting
- `COPY index.html .`: my page from the build folder into `/srv/site`. The `.` means "the current folder", which `WORKDIR` just set
- `RUN date -u > built-at.txt`: my test for "build time vs start time". This runs during `docker build`, so the time is saved inside the image and every container shows the same one
- `EXPOSE 3000`: a note for whoever uses the image. It doesn't open or publish anything
- `CMD [...]`: starts httpd when the container starts. `-f` keeps it in the foreground, the same idea as nginx's `daemon off;` from Day 30: if the main process goes to the background, the container ends

```bash
cd "$D31/tiny-site"
docker build -t tiny-site:v1 .
docker run -d --name tiny -p 3000:3000 tiny-site:v1
curl -s http://localhost:3000 | grep h1
curl -s http://localhost:3000/built-at.txt
docker exec tiny pwd
docker logs tiny

date -u
docker rm -f tiny
docker run -d --name tiny -p 3000:3000 tiny-site:v1
curl -s http://localhost:3000/built-at.txt
docker rm -f tiny
```

![tiny site](Screenshot/02-tiny-site.png)

- `Building 5.9s (10/10)`, and my 5 steps show as `[1/5]` to `[5/5]`. `apk add busybox-extras` took `1.4s`, compared to apt-get's 14.7 s in Task 1
- `transferring context: 312B`. This time there's a `COPY`, so Docker sent my folder: `index.html` and the Dockerfile, 312 bytes
- the alpine base was one `3.85MB` layer
- I skipped the first `curl` (the page with the `<h1>`) and went straight to `built-at.txt`. The log below has only one request because of that
- `curl .../built-at.txt`: `Fri Dec 11 16:22:31 UTC 2026`. httpd served a file that `RUN date` wrote during the build
- `docker exec tiny pwd`: `/srv/site`. The container starts in the `WORKDIR`, and that's the folder httpd serves
- `docker logs tiny`: `[::ffff:172.17.0.1]:48126: response:200`. That's `-v` at work: one line per request, from my side of the Docker network (Day 30's `172.17.0.1`, written as an IPv6 address)

The build time vs start time test:

- `date -u` said `16:23:00`, half a minute after the build
- I removed the container and started a new one from the same image
- `built-at.txt` still said `16:22:31`

The file was written once, when the image was built. Every container from this image gets that same file, no matter when it starts. A `RUN` line never runs again when a container starts, that's `CMD`'s job.

---

## Task 3: CMD vs ENTRYPOINT

Three small Dockerfiles in [`cmd-entrypoint/`](cmd-entrypoint/). `-f` picks which file to build:

| File | What's in it |
|---|---|
| `Dockerfile.cmd` | `CMD ["echo", "hello"]` |
| `Dockerfile.entrypoint` | `ENTRYPOINT ["echo"]` |
| `Dockerfile.ping` | `ENTRYPOINT ["ping", "-c", "2"]` and `CMD ["127.0.0.1"]` |

```bash
cd "$D31/cmd-entrypoint"
docker build -q -t cmd-demo -f Dockerfile.cmd .
docker build -q -t ep-demo -f Dockerfile.entrypoint .
docker build -q -t ping-demo -f Dockerfile.ping .

docker run --rm cmd-demo
docker run --rm cmd-demo date
docker run --rm cmd-demo world

docker run --rm ep-demo
docker run --rm ep-demo Day 31 done

docker run --rm ping-demo
docker run --rm ping-demo 172.17.0.1

docker run --rm --entrypoint cat ping-demo /etc/alpine-release
```

![cmd vs entrypoint](Screenshot/03-cmd-entrypoint.png)

`-q` printed only the new image's ID (`sha256:...`) for each build instead of the whole build log.

| Command | Output | Why |
|---|---|---|
| `docker run --rm cmd-demo` | `hello` | the `CMD` ran |
| `docker run --rm cmd-demo date` | `Fri Dec 11 16:24:23 UTC 2026` | `date` replaced the whole `CMD`, `echo hello` never ran |
| `docker run --rm cmd-demo world` | `exec: "world": executable file not found in $PATH` | the whole `CMD` was replaced by `world`, and Docker tried to run `world` as a program |
| `docker run --rm ep-demo` | an empty line | `echo` with nothing after it |
| `docker run --rm ep-demo Day 31 done` | `Day 31 done` | my words were added after `echo`, not put in its place |
| `docker run --rm ping-demo` | 2 pings to `127.0.0.1` | `ENTRYPOINT` + the default from `CMD` |
| `docker run --rm ping-demo 172.17.0.1` | 2 pings to `172.17.0.1` | my argument replaced only the `CMD` part, `ping -c 2` stayed |
| `docker run --rm --entrypoint cat ping-demo /etc/alpine-release` | `3.23.8` | `--entrypoint` swaps the fixed part too. `3.23` got me alpine `3.23.8` |

The `world` error was the clearest one. Anything after the image name **replaces** `CMD`, all of it. With `ENTRYPOINT`, what I type is **added to the end**.

`ping-demo` pinged `172.17.0.1`, the host side of the Docker network from Day 30, and got answers in about 0.1 ms.

### When I'd use which

- **`CMD` alone**: a default that users should be able to swap for anything. A base image or a debugging image, where `docker run img bash` or `docker run img date` makes sense
- **`ENTRYPOINT` alone**: the image *is* one program and every run needs its own input. The empty line from `ep-demo` shows the weak side: with no arguments it runs with nothing
- **`ENTRYPOINT` + `CMD`**: the image is a tool, and `CMD` holds its default arguments. That's `ping-demo`: it works with no arguments and still takes a new target. It's also what nginx does, Day 30's `inspect` showed `Entrypoint: [/docker-entrypoint.sh]` and `Cmd: [nginx -g daemon off;]`
- `--entrypoint` is for when I need to get around the fixed part, for example to look inside a tool image

---

## Task 4: My own page in nginx

[`website/index.html`](website/index.html) is a page I wrote. [`website/Dockerfile`](website/Dockerfile):

```dockerfile
FROM nginx:alpine

COPY index.html /usr/share/nginx/html/index.html
```

On Day 30 I found the default "Welcome to nginx!" page at `/usr/share/nginx/html/index.html` with `docker exec`. This `COPY` puts my file at that exact path, so nginx serves mine instead.

```bash
cd "$D31/website"
docker build -t my-website:v1 .
docker run -d --name site -p 8080:80 my-website:v1
curl -s http://localhost:8080 | grep h1
docker image history my-website:v1 | head -4
```

![website](Screenshot/04-website.png)

- `Building 5.7s (7/7)`. Most of the log is the `nginx:alpine` pull: 8 layers, the biggest `20.51MB`, all of them small next to the Debian `nginx` from Day 30
- `transferring context: 902B`: my `index.html` and the Dockerfile
- `[2/2] COPY index.html /usr/share/nginx/html/index.html`, `0.1s`
- `curl ... | grep h1` found two lines: my `<h1>Day 31: my own page, my own image</h1>`, and also the `h1 { color: ... }` line from the CSS in my page. `grep` only matches text, it doesn't know what HTML is
- `docker image history my-website:v1 | head -4`: on top is my `COPY index.html ...`, `24.6kB`, `51 seconds ago`. Right below it are nginx's own layers from `43 hours ago`. My image is nginx's layers plus one of mine. This `nginx:alpine` was built 43 hours ago, a different build from the `nginx:latest` I saw on Day 30

Then `http://localhost:8080` in my Windows browser:

![website in browser](Screenshot/04b-website-browser.png)

My page in the Windows browser, with the tab title from my `<title>`: "Day 31 - my first web image". On Day 29 the same `localhost:8080` showed "Welcome to nginx!". Same nginx, same port, my file.

---

## Task 5: .dockerignore

[`ignore-test/.dockerignore`](ignore-test/.dockerignore):

```text
node_modules
.git
*.md
.env
```

[`ignore-test/Dockerfile`](ignore-test/Dockerfile) copies the whole build folder to `/context` and lists what arrived:

```dockerfile
FROM alpine:3.23

# copy the whole build context, then show what actually arrived
COPY . /context

CMD ["find", "/context", "-maxdepth", "1"]
```

For the test I needed files worth ignoring: a `.env` with a fake password, a markdown file, a real `.git` folder, and a heavy `node_modules`. I made them in a copy in my home folder, so no `.env` ever gets near this repo:

```bash
cp -r "$D31/ignore-test" ~/day31-ignore && cd ~/day31-ignore
mkdir node_modules && head -c 20M /dev/urandom > node_modules/heavy.bin
echo "API_TOKEN=fake-123" > .env
echo "# todo" > TODO.md
git init -q
echo "keep me" > config.txt
ls -A

mv .dockerignore dockerignore.off
docker build --progress=plain -t ignore-test:off . 2>&1 | grep "transferring context"
mv dockerignore.off .dockerignore
docker build --progress=plain -t ignore-test:on . 2>&1 | grep "transferring context"

docker run --rm ignore-test:off
docker run --rm ignore-test:on
docker run --rm ignore-test:on cat /context/.env
```

![dockerignore](Screenshot/05-dockerignore.png)

This screenshot is my second run of the block, and that shows in two places:

- `mkdir: cannot create directory 'node_modules': File exists`. The folder and its 20 MB file were already there from my first run. Because of `&&`, `head` didn't run again, the old file stayed
- `~/day31-ignore` already existed, so `cp -r` didn't make a fresh copy. It put the folder **inside** it, as `~/day31-ignore/ignore-test`. That's how `cp -r` works when the target folder exists. That's why `ignore-test` shows up in `ls -A` and in both lists below

The results were still clear:

| | Without `.dockerignore` | With `.dockerignore` |
|---|---|---|
| `transferring context` | `21.00MB` | `244B` |
| image size (from `docker images` at the end) | 55.1 MB | 13 MB |
| `.env` in the image | yes | no |
| `.git` | yes | no |
| `node_modules` | yes | no |
| `TODO.md` | yes | no |
| `config.txt` | yes | yes |

- the `#3` line in each build is the `.dockerignore` itself being sent (`2B` when it was renamed away, `68B` when it was there). The other line is my whole build folder
- without the ignore file, Docker sent all 21 MB to the builder **before** the build even started. That happens on every build, even when nothing in `node_modules` changed
- with it, `cat /context/.env` failed with `No such file or directory`. The fake token never got into the image. If it had, anyone who pulls the image could read it, and deleting it in a later layer wouldn't help, the earlier layer still has it
- `.dockerignore` itself was copied in. It doesn't hide itself, and neither does the Dockerfile
- the nested `ignore-test` folder got copied too. It only held its own `.dockerignore` and `Dockerfile`, nothing on the ignore list

---

## Task 6: Build cache and layer order

[`layer-order/`](layer-order/) has the same image written two ways. `Dockerfile.good` runs the slow `apt-get` first and copies `greeting.txt` last. `Dockerfile.bad` copies `greeting.txt` before `apt-get`. Then I change one line in `greeting.txt` and build both again.

Again in a copy, so the repo file stays as it is:

```bash
cp -r "$D31/layer-order" ~/day31-order && cd ~/day31-order

time docker build -f Dockerfile.good -t order:good1 .
time docker build -f Dockerfile.bad -t order:bad1 .

echo "hello again, one line changed" > greeting.txt

time docker build -f Dockerfile.good -t order:good2 .
time docker build -f Dockerfile.bad -t order:bad2 .
docker run --rm order:good2
```

![layer order](Screenshot/06-layer-order.png)

The output of the first `good1` build scrolled off the top. The screenshot starts at the end of `bad1`: `real 0m18.197s`.

After changing one line in `greeting.txt`:

| | `good2` (apt first, COPY last) | `bad2` (COPY first, apt after) |
|---|---|---|
| `RUN apt-get ...` | `CACHED [2/4]` | ran again, `12.5s` |
| `WORKDIR /app` | `CACHED [3/4]` | `CACHED [2/4]` |
| `COPY greeting.txt .` | ran, `[4/4]` | ran, `[3/4]` |
| `Building` | `0.8s` | `14.6s` |
| `time` (`real`) | `1.134s` | `14.898s` |

Same files, same one-line change, 1 second against 15 seconds. `docker run --rm order:good2` printed `hello again, one line changed`, so the new file really is in the image.

Both builds still resolved `ubuntu:26.04` to the same `a8417def3fc3` digest, and `transferring context` was only `69B` and `33B`, `greeting.txt` and nothing else.

### Why the order of lines matters

Docker checks the cache line by line, from the top. For each step it asks: same instruction, same parent layer, and for `COPY` the same file content? If yes, it reuses the old layer. The moment one step is different, that step and **every step below it** run again, because each layer sits on top of the one before.

In `Dockerfile.bad` the `COPY greeting.txt` sits above `apt-get`. Changing the file breaks the cache at `COPY`, and that drags `apt-get` down with it: 12.5 s of downloading and installing the same packages again, for a file that has nothing to do with them.

In `Dockerfile.good` the slow, rarely changing part comes first and the file I edit all the time comes last. A change only breaks the very last step.

The rule I take from this: things that rarely change and take long (system packages, dependencies) go at the top, my own code goes at the bottom. In a CI pipeline that builds on every push, that's the difference between seconds and minutes per build.

---

## My images at the end

```bash
docker rm -f site
docker images
```

![my images](Screenshot/07-my-images.png)

12 images, all built by me today:

| Image | Disk usage | What it tells me |
|---|---|---|
| `cmd-demo`, `ep-demo`, `ping-demo` | 12.9 MB each | plain alpine. My Dockerfiles only changed settings, so no new layers, only a new config and a new ID |
| `tiny-site:v1` | 14.7 MB | alpine plus busybox-extras and two small files. A whole web server in under 2 MB extra |
| `ignore-test:on` / `off` | 13 MB / 55.1 MB | the `.dockerignore` difference from Task 5 |
| `my-website:v1` | 102 MB | nginx:alpine plus my 24.6 kB page |
| `my-ubuntu:v1` and all four `order:*` | 195 MB each | ubuntu plus curl. The same size five times, but they share most of their layers on disk |

The base images (`ubuntu:26.04`, `alpine:3.23`, `nginx:alpine`) were pulled during the builds, but none of them shows up as its own line. On Day 30, `docker pull` put them in the list. Here the builder pulled them and only my images got names.

`docker rm -f site` stopped and removed the website container, so nothing is running now.

---

## What I learned

- A Dockerfile is the recipe and `docker build` cooks it. Each step that writes files becomes a layer on top of the base, and `docker image history` shows my lines on top of someone else's
- `RUN` happens once, at build time. My `built-at.txt` kept `16:22:31` in every new container. `CMD` and `ENTRYPOINT` happen at start time
- Anything after the image name in `docker run` replaces `CMD` completely, `world` became the program and failed. With `ENTRYPOINT` it's added to the end. Both together make a tool with a default, like `ping-demo`
- `EXPOSE` is only a note. `-p` still does the publishing
- `WORKDIR` is where the next lines and the container work from. For tiny-site that made it the web root for free
- Only the build context (the `.`) gets sent to the builder, and `.dockerignore` decides what's in it: 21 MB down to 244 B, and the fake `.env` never reached the image
- Order the lines by how often they change. One changed line cost 1 second in the good order and 15 seconds in the bad one
- Pin base versions. `ubuntu:26.04` gives me 26.04 tomorrow too, `latest` moves on
