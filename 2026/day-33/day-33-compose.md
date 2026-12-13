# Docker Compose Basics (Day 33)

On Day 32 I made the network, the volume and every container by hand, one long `docker run` at a time. Docker Compose puts all of that in one YAML file, and one command starts it.

Setup: Ubuntu 22.04 on WSL2, Docker Engine 29.10.1 inside Ubuntu.

My compose files are in this folder. I copy the folder to my WSL home and work there, so the `.env` with passwords never lands in the repo:

```bash
D33="/mnt/s/Devops Training/90DaysOfDevOps/2026/day-33"
cp -r "$D33" ~/day33
```

---

## Task 1: Is Compose there?

```bash
docker compose version
```

![compose version](Screenshot/01-compose-version.png)

- `Docker Compose version v5.8.1`. It came with my Docker Engine install, nothing extra to install
- it's `docker compose` with a space: Compose is a plugin of the `docker` command now. The old separate tool was `docker-compose` with a dash

---

## Task 2: My first compose file

[`compose-basics/docker-compose.yml`](compose-basics/docker-compose.yml):

```yaml
services:
  site:
    image: nginx:alpine
    ports:
      - "8033:80"
```

- `services:` is the list of containers. I have one, and I named it `site`
- `image` and `ports` are the same things I gave `docker run` before: `nginx:alpine` and `-p 8033:80`

```bash
cd ~/day33/compose-basics
docker compose up -d
docker compose ps
curl -s localhost:8033 | grep title
```

![compose basics](Screenshot/02-compose-basics.png)

- `docker compose up -d` did three things on its own: pulled `nginx:alpine`, created the network `compose-basics_default`, started the container `compose-basics-site-1`
- the names come from the folder (`compose-basics`), the service (`site`) and a number (`1`)
- `docker compose ps`: `site` is up, port `0.0.0.0:8033->80/tcp`
- `curl`: `<title>Welcome to nginx!</title>`

![nginx in browser](Screenshot/02b-nginx-browser.png)

`http://localhost:8033` in my browser: the nginx welcome page.

```bash
docker compose down
docker compose ps
```

I ran `down` before moving on, but forgot to take the screenshot. The network `compose-basics_default` is gone from `docker network ls` now, so `down` removed it together with the container.

---

## Task 3: WordPress + MySQL

[`my-blog/docker-compose.yml`](my-blog/docker-compose.yml):

```yaml
name: my-blog

services:
  blogdb:
    image: mysql:8.4
    environment:
      MYSQL_DATABASE: blog
      MYSQL_USER: blogger
      MYSQL_PASSWORD: ${DB_PASSWORD}
      MYSQL_ROOT_PASSWORD: ${DB_ROOT_PASSWORD}
    volumes:
      - blog-db-data:/var/lib/mysql

  blog:
    image: wordpress:7.0-apache
    depends_on:
      - blogdb
    ports:
      - "${BLOG_PORT}:80"
    environment:
      WORDPRESS_DB_HOST: blogdb
      WORDPRESS_DB_NAME: blog
      WORDPRESS_DB_USER: blogger
      WORDPRESS_DB_PASSWORD: ${DB_PASSWORD}

volumes:
  blog-db-data:
```

- two services: `blogdb` (MySQL) and `blog` (WordPress)
- I wrote no network. Compose makes one for the project and puts both services on it, like my `tracker-net` on Day 32
- `WORDPRESS_DB_HOST: blogdb`: WordPress finds MySQL by its service name, no IP
- `blog-db-data` is a named volume for MySQL's data folder, like `tracker-data` on Day 32
- `depends_on`: start `blogdb` first. It only waits for the container to start, not for MySQL to be ready
- `${DB_PASSWORD}` and `${BLOG_PORT}` come from a `.env` file next to the compose file, that's Task 5

```bash
cd ~/day33/my-blog
cp .env.example .env
docker compose up -d
docker compose ps
```

![blog up](Screenshot/03-blog-up.png)

- one command made the network `my-blog_default`, the volume `my-blog_blog-db-data` and both containers. Pulling the two images took about 30 seconds each
- all names start with `my-blog`, from the `name:` line at the top of the file
- `docker compose ps`:
  - `my-blog-blog-1`: `0.0.0.0:8088->80/tcp`, so I can open it in my browser
  - `my-blog-blogdb-1`: `3306/tcp, 33060/tcp`, no `0.0.0.0` part. MySQL isn't published to my laptop. Only WordPress, on the same network, can reach it

Then `http://localhost:8088` in my browser:

![blog setup](Screenshot/03b-blog-setup.png)

WordPress opened its installer (`/wp-admin/install.php`), starting with the language. That page means WordPress could already talk to MySQL by the name `blogdb`.

![blog site](Screenshot/03c-blog-site.png)

After the setup: my site "Testing DevOps Site" with the first post, "Hello world!". The post is dated December 13, 2026: it was after midnight in India, and WordPress uses UTC unless I change it.

### Is the blog still there after down and up?

```bash
docker compose down
docker volume ls
docker compose up -d
```

![down and up](Screenshot/04-blog-down-up.png)

- `down` removed both containers and the network. Not the volume
- `docker volume ls` showed `my-blog_blog-db-data` and one more volume with a long random name. That's the Day 32 surprise again: the WordPress image asks for a volume for `/var/www/html` by itself, and this one was left behind by the removed WordPress container
- `up -d` made a new network and two new containers. It didn't say "Volume Created" this time, the old one was still there

![blog after down and up](Screenshot/04b-blog-after.png)

Same site, same title, same "Hello world!" post. No installer. Brand new containers, but the database came from the old volume, so WordPress knew it was already set up. I wasn't logged in anymore (no admin bar at the top), but nothing was lost.

---

## Task 4: Compose commands

```bash
cd ~/day33/my-blog
docker compose ps
docker compose logs --tail 5
docker compose logs --tail 5 blogdb
docker compose stop
docker compose ps -a
docker compose start
```

![compose commands](Screenshot/05-compose-commands.png)

- `logs --tail 5`: the last 5 lines of each service, mixed together, every line starting with `blog-1 |` or `blogdb-1 |`
  - `blogdb`: `ready for connections. Version: '8.4.13'`, port 3306
  - `blog`: Apache access lines from my browser, like `"GET / HTTP/1.1" 200`. They come from `172.18.0.1`, the host side of the `my-blog_default` network
- `logs --tail 5 blogdb`: only the MySQL lines
- `stop`: both containers `Stopped`, `blog` first
- `ps -a`: both still there, `Exited (0)`. Plain `ps` would show nothing for stopped containers
- `start`: the same two containers again, `blogdb` first, then `blog`. That's `depends_on`: start the database first, stop it last

### Rebuild after a change

[`compose-rebuild/`](compose-rebuild/) builds its own image instead of pulling one: `build: .` in the compose file, and a 2-line Dockerfile that copies `index.html` into nginx.

```bash
cd ~/day33/compose-rebuild
docker compose up -d --build
curl -s localhost:8034
sed -i 's/first build/second build/' index.html
docker compose up -d --build
curl -s localhost:8034
```

![rebuild](Screenshot/06-rebuild.png)

- first `up -d --build`: `Building 2.1s`, the same BuildKit steps as Day 31's `docker build`. The image got the name `compose-rebuild-page` (folder + service)
- `curl`: `<h1>Built by compose: first build</h1>`
- after `sed`, the second build took `1.5s`: `CACHED [1/2] FROM ...nginx:alpine`, and only `[2/2] COPY index.html` ran again. `up` then replaced the container with one from the new image
- `curl`: `<h1>Built by compose: second build</h1>`

| Command | What it does |
|---|---|
| `docker compose up -d` | starts everything in the background, and makes the network and volumes first if they're missing |
| `docker compose ps` | this project's running containers. `-a` shows the stopped ones too |
| `docker compose logs` | logs of all services together, each line marked with its service |
| `docker compose logs blogdb` | logs of one service |
| `docker compose stop` | stops the containers but keeps them |
| `docker compose start` | starts those same stopped containers again |
| `docker compose down` | removes the containers and the network, keeps the named volumes |
| `docker compose down -v` | also removes the volumes, so the data is gone |
| `docker compose up -d --build` | builds the image again, then swaps the container for a new one |

---

## Task 5: Environment variables

Two kinds in [`my-blog/docker-compose.yml`](my-blog/docker-compose.yml):

- written straight in the file: `MYSQL_DATABASE: blog`, `WORDPRESS_DB_HOST: blogdb`
- read from `.env`: `${DB_PASSWORD}`, `${DB_ROOT_PASSWORD}`, `${BLOG_PORT}`

The repo only has [`.env.example`](my-blog/.env.example). The real `.env` is made with `cp` in my home copy, and [`.gitignore`](.gitignore) keeps `.env` out of git anyway.

```bash
cd ~/day33/my-blog
cat .env
docker compose config | grep -E "published|PASSWORD"
docker compose exec blog printenv WORDPRESS_DB_HOST WORDPRESS_DB_USER
```

![env](Screenshot/07-env.png)

- `.env` has `BLOG_PORT=8088`, `DB_PASSWORD=practice-pass` and `DB_ROOT_PASSWORD=practice-root-pass`, practice values only
- `docker compose config` prints the compose file with every `${...}` filled in: `published: "8088"`, `WORDPRESS_DB_PASSWORD: practice-pass`, `MYSQL_PASSWORD: practice-pass`, `MYSQL_ROOT_PASSWORD: practice-root-pass`. Good for checking, but it prints the passwords in plain text, so I wouldn't paste its output anywhere with real ones
- `printenv` inside the running `blog` container: `blogdb` and `blogger`. The values written in the file really reached the container

---

## Cleanup

```bash
cd ~/day33/my-blog && docker compose down -v
cd ~/day33/compose-rebuild && docker compose down --rmi local
docker image rm nginx:alpine wordpress:7.0-apache mysql:8.4
rm -rf ~/day33
docker ps -a; docker volume ls; docker images
```

`down -v` also deletes the `blog-db-data` volume, so this is where the blog really goes away.

![cleanup](Screenshot/08-cleanup.png)

- `down -v`: both containers, the network and `my-blog_blog-db-data` removed
- `down --rmi local`: also removed the image it had built, `compose-rebuild-page:latest`
- the three pulled images deleted. My `rm -rf ~/day33` got typed while `image rm` was still running, so I ran it again after
- I ran `rm -rf ~/day33` from inside `~/day33/compose-rebuild`, so my shell was sitting in a folder that no longer existed. My `cd ..\` was a Windows habit, the `\` made bash wait for more input, so I pressed Ctrl+C and did `cd /`
- at the end: no containers, no images, and one volume left: `51e9a159...`, the random WordPress volume from the first `down` in Task 3. `down -v` only removes volumes of the containers it's removing now, and that container was already gone. `docker volume prune -f` cleans it up

---

## What I learned

- One YAML file replaced everything I typed by hand on Day 32: network, volume, containers, ports and environment
- Compose makes a network for each project, and services find each other by service name. WordPress reached MySQL as `blogdb`
- `down` keeps named volumes, so the blog survived new containers. `down -v` is the one that deletes data
- Images can ask for their own volumes. WordPress left a random-name volume behind, just like Postgres did on Day 32
- `stop` keeps the containers, `down` removes them
- `depends_on` sets the start order, nothing more
- `--build` rebuilds the image, and the build cache still works, only the changed `COPY` ran again
- `.env` fills the `${...}` in the compose file. `.env.example` goes to git, `.env` doesn't
- `docker compose config` shows the final file, passwords included, so it's handy but not something to share
