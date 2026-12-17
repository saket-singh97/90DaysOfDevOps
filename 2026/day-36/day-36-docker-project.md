# Docker Project: Dockerize a Full App (Day 36)

Today I put everything from the last few days together in one project: my own app, a Dockerfile, a database in Compose, and the image on Docker Hub. Then I delete it all and run it again from Docker Hub only.

Setup: Ubuntu 22.04 on WSL2, Docker Engine 29.10.1 inside Ubuntu.

---

## The app I picked

[`book-shelf/`](book-shelf/) is a small web page: I type a book title, it gets saved, and the page shows my list. It's Node.js (Express) with MongoDB.

Why this one:

- on Day 34 I used Python with Postgres, so this time I wanted to try Node.js and MongoDB
- it's small enough to read in one go ([`server.js`](book-shelf/app/server.js) is about 40 lines), but it has a real database, so I can test that my data survives

Files:

| file | what it is |
|---|---|
| [`app/server.js`](book-shelf/app/server.js) | the app |
| [`app/package.json`](book-shelf/app/package.json) + `package-lock.json` | the 2 packages it needs (express, mongodb), with exact versions |
| [`app/Dockerfile`](book-shelf/app/Dockerfile) | how the image is built |
| [`app/.dockerignore`](book-shelf/app/.dockerignore) | files that never go into the image |
| [`docker-compose.yml`](book-shelf/docker-compose.yml) | app + database |
| [`.env.example`](book-shelf/.env.example) | the settings, without real values |
| [`README.md`](book-shelf/README.md) | how to run it |

I copy the project to my WSL home and work there, so my real `.env` never lands in the repo:

```bash
D36="/mnt/s/Devops Training/90DaysOfDevOps/2026/day-36"
cp -r "$D36/book-shelf" ~/book-shelf
cd ~/book-shelf
cp .env.example .env
sed -i 's/your-dockerhub-username/saketsingh1810/' .env
sed -i 's/change-me/shelfpass36/' .env
```

---

## Task 2: The Dockerfile

```dockerfile
# stage 1: install only the packages the app needs to run
FROM node:24-alpine AS deps
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev

# stage 2: the app itself, on the same small base
FROM node:24-alpine
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY package.json server.js ./
# the node image already has a normal user called "node"
USER node
EXPOSE 3000
CMD ["node", "server.js"]
```

Line by line:

- `FROM node:24-alpine AS deps`: stage 1, Node 24 on Alpine (small). I call this stage `deps`
- `WORKDIR /app`: work inside `/app`
- `COPY package.json package-lock.json ./`: copy only the package list first. If I change only my code, Docker can reuse the next step from cache
- `RUN npm ci --omit=dev`: install the exact versions from the lock file, without dev tools
- `FROM node:24-alpine`: stage 2 starts fresh. npm's download cache from stage 1 stays behind
- `COPY --from=deps ...node_modules`: take the installed packages from stage 1
- `COPY package.json server.js ./`: then my code
- `USER node`: run as the `node` user, not root
- `EXPOSE 3000`: the app listens on port 3000 (this line is only a note, `ports:` in Compose does the real work)
- `CMD ["node", "server.js"]`: start the app

`.dockerignore` keeps `node_modules`, logs and `.env` out of the image.

```bash
cd ~/book-shelf/app
docker build -t book-shelf:test .
docker images book-shelf
docker run --rm book-shelf:test whoami
cd ~/book-shelf
```

![build test](Screenshot/01-build-test.png)

- first build: 10.9 seconds. Most of it was downloading `node:24-alpine`. `npm ci` took 2.3 seconds
- `whoami` printed **`node`**, so the app doesn't run as root
- my mistake: I ran `docker build` a second time instead of `docker images book-shelf`, so the size isn't in this screenshot. I got the size later in Task 4
- the second build wasn't wasted though: 0.7 seconds, every step `CACHED`

---

## Task 3: Docker Compose

[`docker-compose.yml`](book-shelf/docker-compose.yml):

```yaml
name: book-shelf

services:
  shelf:
    build: ./app
    image: ${DOCKERHUB_USER}/book-shelf:1.0
    init: true
    ports:
      - "8036:3000"
    environment:
      MONGO_URL: mongodb://${MONGO_USER}:${MONGO_PASSWORD}@shelf-db:27017
    depends_on:
      shelf-db:
        condition: service_healthy
    networks:
      - shelf-net

  shelf-db:
    image: mongo:8.0
    environment:
      MONGO_INITDB_ROOT_USERNAME: ${MONGO_USER}
      MONGO_INITDB_ROOT_PASSWORD: ${MONGO_PASSWORD}
    volumes:
      - shelf-data:/data/db
    healthcheck:
      test: ["CMD", "mongosh", "--quiet", "--eval", "db.adminCommand('ping')"]
      interval: 5s
      timeout: 5s
      retries: 10
    networks:
      - shelf-net

networks:
  shelf-net:

volumes:
  shelf-data:
```

| README asks for | where it is |
|---|---|
| app built from Dockerfile | `build: ./app` |
| database | `shelf-db`, `mongo:8.0` |
| volume for the data | `shelf-data:/data/db` |
| custom network | `shelf-net` |
| settings from `.env` | `${MONGO_USER}`, `${MONGO_PASSWORD}`, `${DOCKERHUB_USER}` |
| healthcheck on the database | `mongosh` ping every 5s |

Two things I added because of earlier days:

- `build:` and `image:` together: Compose builds my Dockerfile and gives the image my Docker Hub name, so I can push it straight away
- `init: true`: on Day 34 my Flask app took 10 seconds to stop because it ignored the stop signal. `init: true` adds a tiny helper process that passes the signal to my app

```bash
docker compose up -d --build
docker compose ps
```

![compose up](Screenshot/02-compose-up.png)

- Compose downloaded `mongo:8.0` (322.8MB)
- my app image built in 1.4 seconds, all from cache, and got the name `saketsingh1810/book-shelf:1.0` from the `image:` line
- it made the network `book-shelf_shelf-net` and the volume `book-shelf_shelf-data`
- order: `shelf-db` became `Healthy` first, then `shelf` `Started`
- `docker compose ps`: the database was up 28 seconds, my app 16 seconds. My app waited about 12 seconds for MongoDB's first start
- only my app has a port on my laptop (`8036->3000`). MongoDB shows just `27017/tcp`, so only my app can reach it

Adding books from the terminal:

```bash
curl -s -d "title=Atomic Habits" localhost:8036/add
curl -s -d "title=The Phoenix Project" localhost:8036/add
curl -s localhost:8036
```

![add books](Screenshot/03-add-books.png)

- each add printed `Found. Redirecting to /`. That's the app sending the browser back to the list. Since it has no new line, my next prompt came on the same line
- the page shows both books, newest on top: `The Phoenix Project`, then `Atomic Habits`
- `2 books, served by container 04ac222d18b2`

![browser](Screenshot/03b-browser.png)

- `http://localhost:8036` in my browser. I typed `atomic` in the box and clicked Add
- now 3 books, same container `04ac222d18b2`

### Do the books survive down and up?

```bash
docker compose down
docker compose up -d
curl -s localhost:8036 | grep books
```

![persist](Screenshot/04-persist.png)

- `down` removed both containers and the network, but not the volume
- `up -d`: database `Healthy` first, then the app
- `3 books, served by container b825d22bac6e`: a new container, but all 3 books are still there, because they live in the `shelf-data` volume
- I wanted to see if `init: true` made my app stop fast, but this time Compose didn't show the stop times in my window, so I can't say from this screenshot

---

## Task 4: Ship it

```bash
docker login -u saketsingh1810
docker compose push shelf
docker images saketsingh1810/book-shelf
```

![push](Screenshot/05-push.png)

- `Login Succeeded`, with the same warning as Day 35: the login is saved in `~/.docker/config.json` without encryption
- `docker compose push shelf`: `saketsingh1810/book-shelf:1.0 Pushed`. Compose knew the name from the `image:` line, I didn't need `docker tag`
- size: DISK USAGE **259MB**, CONTENT SIZE (download) **64.9MB**

![docker hub](Screenshot/05b-hub.png)

- repo `saketsingh1810/book-shelf`, public, 1 tag: `1.0`, size **61.9 MB**
- this time I added a description: "Book list app, Node.js + MongoDB, Day 36". I put it in the Repository overview box. The short description at the top still says `Add a description`

The project [`README.md`](book-shelf/README.md) says what the app does, how to run it and what goes in `.env`.

---

## Task 5: Test the whole flow from zero

First, delete everything on my machine: containers, the volume, and all the images:

```bash
docker compose down -v
docker rmi saketsingh1810/book-shelf:1.0 book-shelf:test mongo:8.0
docker images
```

![clean](Screenshot/06-clean.png)

- `down -v` removed the containers, the network and the `shelf-data` volume, so the books are gone too
- `docker rmi` deleted my app image, the test image and `mongo:8.0`
- `docker images` shows nothing at all. My machine had no copy of anything for this project

Then get it back only from Docker Hub, with no build:

```bash
docker compose pull
docker compose up -d --no-build
curl -s -d "title=Fresh Start" localhost:8036/add
curl -s localhost:8036
```

![fresh pull](Screenshot/06b-fresh-pull.png)

- `docker compose pull` downloaded `mongo:8.0` and **`saketsingh1810/book-shelf:1.0`** from Docker Hub
- `up -d --no-build`: `--no-build` makes sure Compose uses the downloaded image and doesn't build it again from my Dockerfile
- new network, new empty volume, database `Healthy`, app `Started`
- added `Fresh Start`: `1 books, served by container 7f7177f6a7c8`
- it works from zero, with only the compose file, `.env` and Docker Hub
- small thing I noticed: my page says "1 books". My code always adds an "s". Not a Docker problem, but I'll fix it in the next version

---

## Cleanup

```bash
docker compose down -v
docker rmi saketsingh1810/book-shelf:1.0 mongo:8.0
docker volume prune -f
docker logout
cd ~ && rm -rf ~/book-shelf
```

![cleanup](Screenshot/07-cleanup.png)

- `down -v` and `docker rmi`: containers, network, volume and both images gone
- `docker volume prune -f` found one more volume with a random name. The `mongo` image makes an extra unnamed volume for its config. The plain `docker compose down` in Task 3 doesn't remove it, so one was left over from then. `down -v` removes it, but only for the containers that exist at that moment
- `docker logout`: token removed from my laptop
- the image is still on Docker Hub

---

## Challenges and how I fixed them

| what happened | what I did |
|---|---|
| I ran `docker build` twice and forgot `docker images`, so I had no size in Task 2 | got the size in Task 4 with `docker images saketsingh1810/book-shelf` |
| MongoDB needs a username and password, and the app needs the same ones | put them once in `.env` and used `${MONGO_USER}` / `${MONGO_PASSWORD}` in both services |
| the password goes inside the `MONGO_URL` link, so symbols like `@` or `/` would break it | used letters and numbers only, and wrote that in the project README |
| my app could start before MongoDB was ready | healthcheck with `mongosh` ping + `condition: service_healthy`. My app waited about 12 seconds on the first start |
| on Day 34 my app took 10 seconds to stop | added `init: true`. I couldn't see the stop time in today's screenshot, so I still need to check it |
| a random-name volume was left after `down` | `docker volume prune -f` (it comes from the `mongo` image) |
| the page says "1 books" | not fixed yet, next version |

---

## Final image size

| | size |
|---|---|
| on my disk | **259MB** |
| download size | **64.9MB** |
| on Docker Hub | 61.9 MB |

Most of this should be Node itself, from the `node:24-alpine` base. My code and the 2 packages are small. I didn't measure the base image on its own this time.

## Docker Hub link

[hub.docker.com/r/saketsingh1810/book-shelf](https://hub.docker.com/r/saketsingh1810/book-shelf)

---

## What I learned

- a full project is just the last few days put together: Dockerfile (Day 31, 35), Compose (Day 33, 34), volumes (Day 32), Docker Hub (Day 35)
- with `build:` and `image:` together, `docker compose push` can push my image. No `docker tag` needed
- `docker compose pull` + `up --no-build` is how I tested that the image on Docker Hub really works, not my local build
- deleting everything and running it again from Docker Hub is the real test. Mine worked on the first try
- the `node` image already has a normal user, so `USER node` was all I needed
- MongoDB's healthcheck works without a password because `ping` doesn't need one
- official images can make extra volumes I didn't ask for (`mongo` here, `wordpress` on Day 33). `docker volume prune` cleans them up
