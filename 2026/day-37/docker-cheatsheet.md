# My Docker Cheat Sheet

Every example here is something I ran myself in Days 29 to 37. The last column says which day, so I can go back and see the real output. A `-` means I haven't run it yet.

`$DH` is my Docker Hub username (`DH=saketsingh1810`).

---

## Containers

| Command | What it does | Day |
|---|---|---|
| `docker run -it --name my-ubuntu ubuntu bash` | start a container and get a shell inside it | 29 |
| `docker run -d --name web -p 8080:80 nginx` | run in the background, my port 8080 goes to port 80 inside | 29, 30 |
| `docker run --rm alpine ls /usr/bin` | run one command, delete the container when it ends | 30 |
| `docker ps` / `docker ps -a` | running containers / all of them, stopped ones too | 29 |
| `docker stop web` / `docker start web` | stop it nicely / start it again | 30 |
| `docker restart web` | stop and start in one go | 30 |
| `docker kill web` | stop it right now, no clean shutdown | 30, 34 |
| `docker pause web` / `docker unpause web` | freeze it / unfreeze it | 30 |
| `docker rm -f web` | delete a container, `-f` even if it's running | 31 |
| `docker exec -it web bash` | open a shell in a running container (`sh` on alpine) | 29 |
| `docker exec web nginx -t` | run one command inside a running container | 30 |
| `docker logs --tail 3 web` | last 3 lines of its output | 29 |
| `docker logs -f web` | keep showing new lines, Ctrl+C to leave | 30 |
| `docker port web` | which of my ports goes to which port inside | 30 |
| `docker inspect web` | every detail about the container, as JSON | 30 |
| `docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' web` | only its IP address | 30, 32 |
| `docker ps --filter label=stack=visit` | only containers with this label | 34 |

## Images

| Command | What it does | Day |
|---|---|---|
| `docker pull alpine:3.25` | download an image | 35 |
| `docker images` / `docker images pocket-app` | list all images / only one name | 29, 35 |
| `docker build -t my-website:v1 .` | build from the `Dockerfile` in this folder | 31 |
| `docker build -f Dockerfile.multi -t pocket-app:multi .` | build from a Dockerfile with another name | 35 |
| `docker image history my-ubuntu:v1` | each layer and how big it is | 30, 31 |
| `docker image inspect nginx` | details of an image (OS, env, volumes) | 30, 32 |
| `docker tag pocket-app:multi $DH/pocket-app:1.0` | give the image a second name, nothing is copied | 35 |
| `docker login -u $DH` | log in to Docker Hub, paste an access token, not the password | 35 |
| `docker push $DH/pocket-app:1.0` | upload to Docker Hub | 35 |
| `docker logout` | log out when done | 35 |
| `docker rmi alpine:3.25` | delete an image | 30, 35 |

## Volumes

| Command | What it does | Day |
|---|---|---|
| `docker volume create tracker-data` | make a named volume | 32 |
| `docker volume ls` | list volumes | 32 |
| `docker volume inspect tracker-data` | where it lives on my machine | 32 |
| `docker run -v tracker-data:/var/lib/postgresql postgres:18-alpine` | named volume: data stays after the container is gone | 32 |
| `docker run -v "$HOME/day32-live:/usr/share/nginx/html:ro" nginx:alpine` | bind mount: my own folder inside the container, `:ro` = read only | 32 |
| `docker run --user $(id -u):$(id -g) -v "$HOME/day37-share:/share" alpine:3.25 ...` | files the container makes belong to me, not root | 37 |
| `docker volume rm tracker-data` | delete one volume | 32 |
| `docker rm -f -v throwaway-db` | delete a container and its unnamed volume | 32 |

## Networks

| Command | What it does | Day |
|---|---|---|
| `docker network ls` | list networks | 32 |
| `docker network create my-app-net` | make my own network | 32 |
| `docker run -d --name api --network my-app-net nginx:alpine` | start a container on that network | 32 |
| `docker network connect my-app-net ping-left` | add a running container to a network | 32 |
| `docker network inspect my-app-net` | which containers are on it and their IPs | 32 |
| `docker network rm my-app-net` | delete the network | 32 |

On my own network, containers find each other by name (`ping api`). On the default `bridge`, they only have IPs.

## Docker Compose

| Command | What it does | Day |
|---|---|---|
| `docker compose up -d` | start everything in the file, in the background | 33 |
| `docker compose up -d --build` | build my images again first, then start | 33, 34 |
| `docker compose build` | only build the images, don't start anything | - |
| `docker compose ps` / `ps -a` | containers of this project | 33 |
| `docker compose logs --tail 5 blogdb` | last lines from one service | 33 |
| `docker compose exec blog printenv WORDPRESS_DB_HOST` | run a command in a service | 33 |
| `docker compose config` | check the file and see the values it got from `.env` | 33 |
| `docker compose stop` / `start` | stop / start, containers are kept | 33 |
| `docker compose down` | remove containers and network, volumes are kept | 33 |
| `docker compose down -v` | same, and delete the volumes too, so the data is gone | 34, 36 |
| `docker compose up -d --scale counter=3` | run 3 copies of one service (no fixed host port) | 34 |
| `docker compose push shelf` | push the image named in `image:` | 36 |
| `docker compose pull` | download all images from the file | 36 |
| `docker compose up -d --no-build` | start only from downloaded images, never build | 36 |

## Cleanup

| Command | What it does | Day |
|---|---|---|
| `docker system df` | how much space images, containers, volumes and build cache use | 30, 37 |
| `docker rm -f $(docker ps -aq)` | delete every container | 29 |
| `docker rmi $(docker images -q)` | delete every image | 29 |
| `docker image prune -a` | delete all images no container uses | 30 |
| `docker volume prune -f` | delete volumes no container uses (careful, data goes) | 32, 36 |
| `docker builder prune -f` | delete the build cache | 37 |
| `docker system prune` | delete stopped containers, unused networks, dangling images and build cache in one go | - |

## Dockerfile

| Line | What it does | Day |
|---|---|---|
| `FROM node:24-alpine` | the image I start from | 31, 36 |
| `FROM scratch` | start from an empty image | 35 |
| `WORKDIR /app` | go into this folder, make it if it's missing | 31, 36 |
| `COPY package.json ./` | copy files from my folder into the image | 31, 36 |
| `ADD note.tar.gz /by-add/` | like COPY, but a `.tar.gz` gets unpacked into files | 37 |
| `RUN npm ci --omit=dev` | run a command while building, the result is saved in the image | 31, 36 |
| `EXPOSE 3000` | a note that the app uses port 3000, it doesn't open anything | 31 |
| `USER node` | run the app as this user, not root | 35, 36 |
| `CMD ["node", "server.js"]` | default command, anything after the image name replaces it | 31 |
| `ENTRYPOINT ["echo", "hi"]` | fixed command, what I type after the image name is added to the end | 31, 37 |
| `FROM golang:1.27 AS builder` | name a stage | 35 |
| `COPY --from=builder /src/pocket-app /pocket-app` | take one file from an earlier stage | 35 |

---

## Things that tricked me

- Without `-d`, Ctrl+C in an attached container stopped nginx, not just my terminal (Day 29)
- Anything after the image name replaces `CMD` completely. `docker run cmd-demo world` tried to run a program called `world` (Day 31)
- `docker kill` and `docker stop` don't make `restart: always` start the container again. It's for crashes, not for my own stop (Day 34)
- My Flask app took 10.3s to stop, because as process 1 it ignored the stop signal (Day 34)
- A fixed host port like `9034:8000` blocks `--scale`, two containers can't have the same port (Day 34)
- `down -v` deletes the volumes, so the data is gone. Plain `down` keeps them (Day 34)
- `docker tag` doesn't copy anything. `latest` moves to whatever I pushed last, `1.0` stays (Day 35)
- `mongo` and `wordpress` made extra volumes with random names that stayed after `down` (Days 33, 36)
- The repo's main `.gitignore` hides `.env.*`, so `.env.example` needed `!.env.example` in my day folder (Day 33)
- `docker images` was empty, but the build cache still used 278.9MB. `docker system df` showed it (Day 37)
- A container running as root makes root-owned files in my bind-mounted folder. `--user "$(id -u):$(id -g)"` fixes it (Day 37)
