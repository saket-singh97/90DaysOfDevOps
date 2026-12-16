# Multi-Stage Builds & Docker Hub (Day 35)

Till now my images had everything I used to build the app inside them. Today I build the app in one image and run it from another, much smaller one. Then I put my first image on Docker Hub.

Setup: Ubuntu 22.04 on WSL2, Docker Engine 29.10.1 inside Ubuntu.

My app is a small Go program in [`pocket-app/`](pocket-app/). It prints 3 lines: its version, the Go version, and the user id it runs as. Go turns the code into one file (a binary). That file runs on its own, it doesn't need Go installed.

```bash
D35="/mnt/s/Devops Training/90DaysOfDevOps/2026/day-35"
cp -r "$D35/pocket-app" ~/pocket-app
cd ~/pocket-app
```

---

## Task 1: One stage, big image

[`Dockerfile.single`](pocket-app/Dockerfile.single):

```dockerfile
FROM golang:1.27
WORKDIR /src
COPY main.go .
RUN go build -o pocket-app main.go
CMD ["./pocket-app"]
```

```bash
docker build -f Dockerfile.single -t pocket-app:single .
docker run --rm pocket-app:single
docker images pocket-app
```

![single stage size](Screenshot/01-single-size.png)

- the build took 24 seconds. Most of that was downloading the `golang:1.27` image. The `go build` part took only 4.2 seconds
- the app works: `pocket-app version 1.0`, `built with go1.27.5 for linux/amd64`, `running as user id 0`. User id 0 means root
- Docker 29 shows two sizes in `docker images`:
  - DISK USAGE **1.37GB**: space it takes on my disk
  - CONTENT SIZE **333MB**: how much gets downloaded when someone pulls it
- 1.37GB for a program that prints 3 lines. Most of it is Go itself and the Linux files under it. My app doesn't need any of that to run

---

## Task 2: Multi-stage, tiny image

[`Dockerfile.multi`](pocket-app/Dockerfile.multi):

```dockerfile
# stage 1: build the program
FROM golang:1.27 AS builder
WORKDIR /src
COPY main.go .
RUN CGO_ENABLED=0 go build -o pocket-app main.go

# stage 2: only the program, nothing else
FROM scratch
COPY --from=builder /src/pocket-app /pocket-app
CMD ["/pocket-app"]
```

- stage 1 is the same as Task 1. I just gave it a name: `builder`
- stage 2 starts from `scratch`. That's an empty image, no files at all
- `COPY --from=builder` copies only the finished program from stage 1
- `CGO_ENABLED=0` tells Go to put everything the program needs inside that one file, so it can run in an empty image

```bash
docker build -f Dockerfile.multi -t pocket-app:multi .
docker run --rm pocket-app:multi
docker images pocket-app
```

![multi stage size](Screenshot/02-multi-size.png)

- build took 6.1 seconds. The first steps came from cache (`CACHED`), because they were the same as Task 1
- the output is the same as before: version 1.0, go1.27.5, user id 0
- sizes:

| image | disk usage | download size |
|---|---|---|
| `pocket-app:single` | 1.37GB | 333MB |
| `pocket-app:multi` | **3.79MB** | **1.44MB** |

- about **360 times smaller**, and it's the same program

**Why so much smaller?** The final image starts empty and I copy only my program into it. Go, the Linux files and my code stay in stage 1. Docker uses stage 1 to build, then leaves it out of the final image.

---

## Task 3: Push to Docker Hub

For the password I used an access token from Docker Hub (Account settings, Personal access tokens), not my real password.

```bash
DH=saketsingh1810
docker login -u $DH
docker tag pocket-app:multi $DH/pocket-app:1.0
docker tag pocket-app:multi $DH/pocket-app:latest
docker push $DH/pocket-app:1.0
docker push $DH/pocket-app:latest
```

![push](Screenshot/03-push.png)

- my first try still had the example name in `DH`, so I stopped, set my real username and checked it with `echo $DH`
- `Login Succeeded`. Docker also showed a warning: my login is saved in `~/.docker/config.json` without encryption. One more reason to use a token (I can delete it any time) and to log out at the end
- `docker tag` doesn't make a copy. It just gives the same image another name. Now it has 3 names: `pocket-app:multi`, `saketsingh1810/pocket-app:1.0` and `:latest`
- push of `1.0`: 3 parts uploaded (`Pushed`)
- push of `latest`: all 3 parts `Already exists`. It's the same image, so nothing was uploaded again. Both pushes show the same image ID (`sha256:3fea3d9b...`)

Then I deleted my local copies and ran it again, so Docker had to download it from Docker Hub:

```bash
docker rmi pocket-app:multi $DH/pocket-app:1.0 $DH/pocket-app:latest
docker run --rm $DH/pocket-app:1.0
```

![pull back](Screenshot/03b-pull-back.png)

- `docker rmi` removed the 3 names, then deleted the image
- `docker run` said `Unable to find image 'saketsingh1810/pocket-app:1.0' locally`, downloaded it from Docker Hub and ran it
- same output as before: version 1.0. What I uploaded is what came back

---

## Task 4: My Docker Hub repository

![docker hub repo](Screenshot/04-hub-repo.png)

- repo `saketsingh1810/pocket-app`, public, size **1.4 MB**
- Tags tab: `latest` and `1.0`. Both have the same ID (`03a12e0b8b4b`), so it's one image with two tags
- I took this screenshot before pushing `1.1`, so only two tags show here
- I forgot to add the description. The page still says `Add a description`

### Version tag vs latest

I changed the version to 1.1, built it and pushed it as `1.1` and `latest`:

```bash
sed -i 's/version = "1.0"/version = "1.1"/' main.go
docker build -f Dockerfile.multi -t $DH/pocket-app:1.1 -t $DH/pocket-app:latest .
docker push $DH/pocket-app:1.1
docker push $DH/pocket-app:latest
docker run --rm $DH/pocket-app:1.0
docker run --rm $DH/pocket-app:latest
```

![tags](Screenshot/04b-tags.png)

- two `-t` in one build gave the new image both names: `1.1` and `latest`
- push of `1.1`: 2 parts uploaded, 1 was already there
- push of `latest`: nothing uploaded, same image as `1.1`
- `docker run :1.0` still prints **version 1.0**
- `docker run :latest` now prints **version 1.1**

So `latest` is not a special version. It's just a name that moves to whatever I pushed last. `1.0` will always be the same image. If I want to be sure what I'm running, I should use a version tag like `1.0`, not `latest`.

---

## Task 5: Best practices

[`Dockerfile.best`](pocket-app/Dockerfile.best):

```dockerfile
# stage 1: build on the small Go image
FROM golang:1.27-alpine AS builder
WORKDIR /src
COPY main.go .
RUN CGO_ENABLED=0 go build -o pocket-app main.go

# stage 2: small base, my own user, no root
FROM alpine:3.25
RUN addgroup -S pocket && adduser -S pocket -G pocket
COPY --from=builder /src/pocket-app /usr/local/bin/pocket-app
USER pocket
CMD ["pocket-app"]
```

| practice | how I did it |
|---|---|
| small base image | `alpine:3.25` instead of Ubuntu |
| don't run as root | `adduser` + `USER pocket` |
| fewer layers | `addgroup` and `adduser` in one `RUN`, joined with `&&` |
| fixed tags | `golang:1.27-alpine` and `alpine:3.25`, not `latest` |

First, how big are the base images on their own:

```bash
docker pull alpine:3.25
docker pull ubuntu:26.04
docker images alpine
docker images ubuntu
```

![alpine vs ubuntu](Screenshot/05-alpine-ubuntu.png)

| base image | disk usage | download size |
|---|---|---|
| `alpine:3.25` | **13.1MB** | 3.97MB |
| `ubuntu:26.04` | 163MB | 45.9MB |

- Ubuntu is about 12 times bigger, and that's before adding anything
- Alpine is small but still has a shell and a package manager, so it's a good default base

Then my best-practice image:

```bash
docker build -f Dockerfile.best -t pocket-app:best .
docker run --rm pocket-app:best
docker images pocket-app
```

![best practices](Screenshot/05b-best.png)

- build took 11.1 seconds, mostly downloading `golang:1.27-alpine`
- `addgroup` and `adduser` ran as one step, 0.3 seconds
- the output says **`running as user id 100`**, not 0. So the `USER pocket` line works and my app is not root anymore
- it says version 1.1 because I had already changed `main.go` in Task 4
- sizes:

| image | disk usage | download size |
|---|---|---|
| `pocket-app:single` (before) | 1.37GB | 333MB |
| `pocket-app:best` (after) | **16.8MB** | **5.31MB** |
| `pocket-app:multi` (Task 2) | 3.79MB | 1.44MB |

- `best` is about 13MB bigger than `multi`. That 13MB is Alpine. But now I have a shell to look inside the container and a normal user. `scratch` is the smallest, but there's nothing inside it if something goes wrong

---

## Cleanup

```bash
docker rmi pocket-app:single pocket-app:best
docker rmi $DH/pocket-app:1.0 $DH/pocket-app:1.1 $DH/pocket-app:latest
docker rmi alpine:3.25 ubuntu:26.04
docker logout
cd ~ && rm -rf ~/pocket-app
```

![cleanup](Screenshot/06-cleanup.png)

- all my local images deleted: `single`, `best`, `1.0`, `1.1`, `latest` (the last two were one image), `alpine` and `ubuntu`
- `docker logout`: `Removing login credentials`, so the saved token is gone from my laptop
- the images are still on Docker Hub
- the Go images used for building don't show in `docker images`. They stay in Docker's build cache (about 2.1GB for me). `docker builder prune` clears it

---

## My Docker Hub repo

[hub.docker.com/r/saketsingh1810/pocket-app](https://hub.docker.com/r/saketsingh1810/pocket-app)

Tags: `1.0`, `1.1`, `latest` (same as `1.1`)

---

## What I learned

- multi-stage: build in a big image, run from a small one. Only what I copy with `COPY --from=builder` goes into the final image
- my app went from 1.37GB to 3.79MB. Same program, same output
- `scratch` is empty: smallest image, but no shell and no users. `alpine` adds about 13MB and gives me both
- `docker tag` gives an image another name, it doesn't copy it. Pushing the same image with a second tag uploads nothing new
- `latest` moves to the last thing I pushed. `1.0` never changes, so that's the one to use when I need to know exactly what's running
- one `USER` line changed my app from user id 0 (root) to user id 100
- `docker login` saves the token on my laptop without encryption. So I use a token, not my password, and run `docker logout` when I'm done
