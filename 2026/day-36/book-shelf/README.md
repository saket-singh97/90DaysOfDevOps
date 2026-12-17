# Book Shelf

A small web page where you type a book title and it gets saved to a list. The list lives in MongoDB, so it is still there after the containers restart.

- `app/`: the Node.js (Express) app and its Dockerfile
- `docker-compose.yml`: the app plus a MongoDB database

## Run it

You need Docker with Compose.

```bash
cp .env.example .env      # then put your own values in .env
docker compose up -d
```

Open http://localhost:8036 and add a book.

Stop it with `docker compose down`. Your books stay in the `shelf-data` volume. `docker compose down -v` deletes them.

## Environment variables (.env)

| name | what it is |
|---|---|
| `DOCKERHUB_USER` | the Docker Hub account the image is pushed to |
| `MONGO_USER` | MongoDB username, created on the first start |
| `MONGO_PASSWORD` | MongoDB password. Use letters and numbers only, it goes inside a URL |

## Image

`saketsingh1810/book-shelf:1.0` on Docker Hub: https://hub.docker.com/r/saketsingh1810/book-shelf
