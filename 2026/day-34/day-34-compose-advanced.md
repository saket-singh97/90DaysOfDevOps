# Docker Compose: Real-World Multi-Container Apps (Day 34)

On Day 33 I ran a blog with two ready-made images. Today my own app joins in: a small Python app that I build myself, plus Postgres and Redis. Then I make the startup order safe, test what happens when the database dies, and try to scale the app.

Setup: Ubuntu 22.04 on WSL2, Docker Engine 29.10.1 inside Ubuntu, Docker Compose v5.8.1.

Same as Day 33, I copy the folder to my WSL home and work there, so the real `.env` never lands in the repo:

```bash
D34="/mnt/s/Devops Training/90DaysOfDevOps/2026/day-34"
cp -r "$D34/visit-stack" ~/visit-stack
cd ~/visit-stack
cp .env.example .env
```

---

## Task 1: Three services, one file

My stack is in [`visit-stack/`](visit-stack/):

| service | what it is | image |
|---|---|---|
| `counter` | my Python (Flask) app | built from [`app/Dockerfile`](visit-stack/app/Dockerfile) |
| `postgres` | the database | `postgres:18-alpine` |
| `redis` | the cache, it keeps the visit count | `redis:8-alpine` |

The app ([`app/app.py`](visit-stack/app/app.py)) does one thing on every page hit:

1. adds 1 to `visits` in Redis
2. asks Postgres for the time
3. prints both, plus the name of the container that answered

The Dockerfile:

```dockerfile
FROM python:3.13-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app.py .
EXPOSE 8000
CMD ["flask", "--app", "app", "run", "--host", "0.0.0.0", "--port", "8000"]
```

```bash
docker compose up -d --build
docker compose ps
curl localhost:9034
curl localhost:9034
```

![stack up](Screenshot/01-stack-up.png)

- one command did everything: pulled `redis:8-alpine` and `postgres:18-alpine`, built my image in 15.1s, made the network `visit-stack_visit-net` and the volume `visit-stack_visit-db-data`, started all three
- the build: `pip install` took 4.7s, and the image got the name `visit-stack-counter` (project name + service name)
- the order in the output: redis `Started` at 0.7s, postgres `Healthy` at 6.0s, and only then `counter` `Started`
- `docker compose ps`: only my app has a port on my laptop, `0.0.0.0:9034->8000/tcp`. Postgres shows just `5432/tcp` and Redis `6379/tcp`, so they can only be reached from inside `visit-net`
- `curl` twice: `visit 1`, then `visit 2`. Redis counted, Postgres answered with its time (`05:06:34`), and the container name `86650276aea4` is the ID of `counter-1`

---

## Task 2: Wait for the database to be really ready

Plain `depends_on` only sets the start order. Postgres needs a few seconds after it starts before it takes connections, so my app could start too early.

The fix has two parts in [`docker-compose.yml`](visit-stack/docker-compose.yml):

```yaml
  postgres:
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U counter -d visits"]
      interval: 5s
      timeout: 3s
      retries: 5

  counter:
    depends_on:
      postgres:
        condition: service_healthy
      redis:
        condition: service_started
```

- the healthcheck runs `pg_isready` inside the postgres container every 5 seconds
- `condition: service_healthy` means: don't start `counter` until that check passes

```bash
docker compose down
docker compose up -d
docker compose ps
```

![wait for healthy](Screenshot/02-healthy-wait.png)

- `up -d`: redis `Started` at 0.5s, postgres `Healthy` at 5.8s, `counter` `Started` at 5.9s. My app waited about 5 seconds for the healthcheck to pass before it was started
- `docker compose ps` shows the same gap: postgres `Up 10 seconds (healthy)`, counter only `Up 5 seconds`
- the wait is about 5s because my healthcheck `interval` is 5s, and the first check runs 5 seconds after the container starts
- something I did not expect in `down`: postgres stopped in 0.3s and redis in 0.2s, but my `counter` took **10.3s**. My Flask app runs as process 1 in the container and has no handler for the stop signal (SIGTERM), so it ignored it. Docker waited its default 10 seconds and then killed it. Next time I'd try `init: true` or `stop_signal: SIGINT` on the service (not tested yet)

---

## Task 3: Restart policies

My postgres service has `restart: always`. I stop it in two different ways to see what Docker does.

```bash
PG=visit-stack-postgres-1
docker compose exec postgres kill 1
sleep 5
docker ps -a --filter name=$PG
docker inspect -f '{{.RestartCount}}' $PG
docker kill $PG
sleep 5
docker ps -a --filter name=$PG
```

![restart always](Screenshot/03-restart-always.png)

- `docker compose exec postgres kill 1` sends a stop signal to postgres from inside, so it shuts down by itself with exit code 0
- 5 seconds later: same container (`e4a4dbed173e`, created about a minute ago) but `Up 10 seconds (healthy)`. Docker started it again on its own
- `RestartCount` is `1`
- then `docker kill` from outside: `Exited (137)` and it **stayed down**, even with `restart: always`
- why: Docker treats `docker kill` (and `docker stop`) as "I stopped it on purpose", and the restart policy skips containers I stopped myself. 137 means it was killed with signal 9 (128 + 9)
- so the restart policy is for crashes and exits I did not ask for, not for my own stop commands

Now the same test with `restart: on-failure`:

```bash
sed -i 's/restart: always/restart: on-failure/' docker-compose.yml
docker compose up -d
docker compose exec postgres kill 1
sleep 5
docker ps -a --filter name=$PG
```

![restart on-failure](Screenshot/03b-on-failure.png)

- after the `sed`, `docker compose up -d` made a new postgres container: the ID changed from `e4a4dbed173e` to `afcb4e403175`. Compose saw the policy had changed and replaced the container. The output only says `Healthy`, the new ID is how I knew
- same `kill 1` as before, but now: `Exited (0)` and it stayed down
- `on-failure` only restarts when the exit code is not 0. Postgres shut down cleanly with 0, so Docker counted that as "finished fine" and left it alone
- with `always`, the exact same stop brought it back. That is the whole difference between the two

Then I put `always` back:

```bash
sed -i 's/restart: on-failure/restart: always/' docker-compose.yml
docker compose up -d
```

### Which policy when

| policy | restarts when | I'd use it for |
|---|---|---|
| `no` (default) | never | one-time jobs, tests |
| `always` | any exit, and when Docker starts again (not after my own `docker stop`/`kill`) | databases, web servers, anything that must stay up |
| `on-failure` | only when the exit code is not 0 | jobs that should retry on a crash but stop when they finish fine |
| `unless-stopped` | like `always`, but if I stopped it myself it stays stopped even after Docker restarts | long-running services I sometimes stop by hand |

---

## Task 4: Change the code, rebuild with one command

`build: ./app` in the compose file means Compose builds my image from the Dockerfile instead of pulling one.

I change the message in `app.py` from version 1 to version 2:

```bash
sed -i 's/version 1/version 2/' app/app.py
docker compose up -d --build
curl localhost:9034
```

![rebuild](Screenshot/04-rebuild.png)

- build took 1.9s this time (15.1s the first time)
- `CACHED` on steps 2, 3 and 4, so `pip install` did not run again. Only `[5/5] COPY app.py` ran, because that is the only file I changed. This is why the Dockerfile copies `requirements.txt` and runs `pip install` before it copies `app.py`
- Compose rebuilt the image and replaced only `counter` (`Started`). Postgres stayed `Healthy` and redis stayed `Running`
- `curl`: `Hello from Day 34, version 2`, from a new container `e3c54a319e8d`
- it said `visit 1` and not `visit 3`. My Redis has no volume, so the count lives only in memory. The `docker compose down` in Task 2 deleted the Redis container and the count with it. Postgres keeps its data in `visit-db-data`, Redis keeps nothing

---

## Task 5: Networks, volumes, labels

All three are written out in the compose file instead of left to defaults:

```yaml
networks:
  visit-net:

volumes:
  visit-db-data:
```

- every service has `networks: [visit-net]`
- postgres keeps its data in the named volume `visit-db-data`
- every service has labels: `stack: visit` and a `role`

```bash
docker network ls --filter name=visit
docker volume ls --filter name=visit
docker ps --filter label=stack=visit --format '{{.Names}}  {{.Label "role"}}'
```

![networks volumes labels](Screenshot/05-networks-labels.png)

- network: `visit-stack_visit-net`, driver `bridge`. Compose adds the project name in front of the name I wrote
- volume: `visit-stack_visit-db-data`, same naming
- the label filter found all three containers, and `{{.Label "role"}}` printed my own labels: `counter-1 app`, `postgres-1 database`, `redis-1 cache`
- labels are just tags I choose. They are useful to find or filter containers, for example `docker ps --filter label=role=database`

---

## Task 6 (bonus): Scale the app

```bash
docker compose up -d --scale counter=3
docker compose ps -a
```

![scale](Screenshot/06-scale.png)

- `counter-1` kept `Running`, but `counter-2` failed: `failed to set up container networking ... port is already allocated`
- `counter-3`: `not started: interrupted by the failure of Container visit-stack-counter-2`
- `docker compose ps -a`: `counter-2` and `counter-3` were made but stayed `Created`, with no port
- why it breaks: my compose file says `"9034:8000"`. Port 9034 on my laptop can belong to only one container. `counter-1` already has it, so the 2nd and 3rd copy can't get it
- to scale, I'd remove the fixed host port (only `"8000"`, so Docker picks a free port for each copy) or give a range like `"9034-9036:8000"`. In real setups a load balancer (like nginx) sits in front and talks to the copies on the network

---

## Cleanup

```bash
docker compose down -v
docker image rm visit-stack-counter
cd ~ && rm -rf ~/visit-stack
docker ps -a
docker volume ls
```

![cleanup](Screenshot/07-cleanup.png)

- `down -v` removed 7 things: 5 containers (including the stuck `counter-2` and `counter-3`), the volume `visit-stack_visit-db-data` and the network
- `docker image rm visit-stack-counter`: `Untagged`, then `Deleted sha256:c943500a...`, the same ID the rebuild in Task 4 made
- `docker ps -a` is empty
- `docker volume ls` still shows one volume, `51e9a159...`. That is not from today: it's the anonymous WordPress volume left from Day 33. `docker volume prune -f` removes it

---

## What I learned

- `depends_on` alone only sets the order. With a healthcheck and `condition: service_healthy`, my app really waited (5.8s) until Postgres was ready
- `restart: always` brought Postgres back after it stopped by itself, but not after my own `docker kill`. Docker respects a stop I asked for
- `on-failure` looks at the exit code: a clean exit 0 stays down, only a crash gets restarted
- `docker compose up -d --build` rebuilds and replaces only the service that changed, and the layer cache made it 1.9s instead of 15.1s
- data lives where a volume is. Postgres kept its data, Redis lost the visit count on `down` because it had no volume
- a fixed host port like `9034:8000` can't be scaled to 3 copies, only one container can own the port
- my Flask app took 10.3s to stop because it ignored the stop signal. Something to fix in the next app
