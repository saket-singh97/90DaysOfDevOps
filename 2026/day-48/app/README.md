# github-actions-capstone

A tiny Flask app with a full CI/CD pipeline in GitHub Actions.
Day 48 of my 90 Days of DevOps.

![PR pipeline](https://github.com/saket-singh97/github-actions-capstone/actions/workflows/pr-pipeline.yml/badge.svg)
![Main pipeline](https://github.com/saket-singh97/github-actions-capstone/actions/workflows/main-pipeline.yml/badge.svg)
![Health check](https://github.com/saket-singh97/github-actions-capstone/actions/workflows/health-check.yml/badge.svg)

## The app

- `/` says hello and shows the commit the image was built from
- `/health` returns `{"status": "ok"}`

## The pipeline

```
PR to main      ->  build & test  ->  PR checks pass   (no Docker push)
push to main    ->  build & test  ->  Docker build & push  ->  deploy (needs my approval)
every 12 hours  ->  pull the image  ->  run it  ->  check /health
```

## Run it

```bash
docker run -d -p 8000:8000 saketsingh1810/capstone-app:latest
curl localhost:8000/health
```
