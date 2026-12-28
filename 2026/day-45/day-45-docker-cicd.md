# Day 45 – Docker Build & Push in GitHub Actions

On Day 36 I built my image and pushed it to Docker Hub by hand. Today I made GitHub do it for me. I push code, and a minute later a new image is on Docker Hub.

To prove the image really came from the pipeline, my small web page shows the commit it was built from.

**My practice repo:** [github-actions-practice](https://github.com/saket-singh97/github-actions-practice)

**My image on Docker Hub:** [saketsingh1810/hello-pipeline](https://hub.docker.com/r/saketsingh1810/hello-pipeline)

**Files I used today:**

| File | Goes to | What it does |
|---|---|---|
| [Dockerfile](app/Dockerfile) | `web/` | nginx serves my page and writes the commit id into it |
| [index.html](app/index.html) | `web/` | a page that says "built from commit `__COMMIT__`" |
| [docker-publish.yml](workflow/docker-publish.yml) | `.github/workflows/` | builds the image on every push, pushes it only from `main` |

---

## Task 1: Prepare

My app is one HTML page inside the `nginx:1.30-alpine` image. The Dockerfile has one trick:

```dockerfile
ARG COMMIT=local
RUN sed -i "s/__COMMIT__/$COMMIT/" /usr/share/nginx/html/index.html
```

- `ARG COMMIT=local` is a value I can pass at build time. If nobody passes it, it is `local`.
- `sed` swaps `__COMMIT__` in the page with that value.
- So a build on my laptop says `local`, and a build in the pipeline says the commit id.

Copy the files into the practice repo:

```bash
cd ~/github-actions-practice
D45="/mnt/s/Devops Training/90DaysOfDevOps/2026/day-45"
mkdir -p web && cp "$D45"/app/* web/
cp "$D45"/workflow/docker-publish.yml .github/workflows/
```

- `D45` is a short name for my Day 45 folder.
- `web/` holds the Dockerfile and the page. The workflow builds from this folder.

Build and run it on my laptop first:

```bash
docker build -t hello-pipeline web
docker run -d -p 8045:80 --name hp hello-pipeline
```

- `-p 8045:80` opens the page at http://localhost:8045.

![page built on my laptop](Screenshot/01-local-page.png)

- The page says `local`. I didn't pass `--build-arg`, so `ARG COMMIT=local` kept its default.
- The container runs inside WSL, but the page opens in my Windows browser at `localhost:8045`.

```bash
docker rm -f hp
gh secret list
```

- Stop the test container. Then check that `DOCKER_USERNAME` and `DOCKER_TOKEN` from Day 44 are still there.

---

## Task 2: Build the image in CI

The whole workflow:

```yaml
---
name: Docker publish

on:
  push:
  workflow_dispatch:

jobs:
  image:
    runs-on: ubuntu-latest
    env:
      IMAGE: saketsingh1810/hello-pipeline
    steps:
      - uses: actions/checkout@v7

      - name: Build the image with two tags
        run: |
          SHORT=${GITHUB_SHA::7}
          docker build --build-arg COMMIT=$SHORT \
            -t $IMAGE:latest -t $IMAGE:sha-$SHORT web
          docker images $IMAGE

      - name: Push to Docker Hub, only from main
        if: github.ref == 'refs/heads/main'
        env:
          DOCKER_USERNAME: ${{ secrets.DOCKER_USERNAME }}
          DOCKER_TOKEN: ${{ secrets.DOCKER_TOKEN }}
        run: |
          echo "$DOCKER_TOKEN" |
            docker login -u "$DOCKER_USERNAME" --password-stdin
          docker push --all-tags $IMAGE
          docker logout
```

- `on: push` with no branch list means a push to **any** branch starts it.
- `${GITHUB_SHA::7}` keeps the first 7 letters of the commit id. That is the short id I see in `git log --oneline`.
- One `docker build` gives the image **two tags**: `latest` and `sha-<short id>`.
- I used plain `docker` commands, the same ones I typed on Day 36. `docker/build-push-action` can do the same job with extra features like a build cache.

```bash
git add web .github/workflows/docker-publish.yml
git commit -m "Add Docker publish pipeline"
git push
```

![files pushed](Screenshot/02-files-pushed.png)

- Commit `891ed4c`: 3 files, 53 lines. Pushed `def7847..891ed4c` to `main`.
- This push started **Docker publish** run #1, plus Day 43's **Smart pipeline** and **If checks**, which run on every push.

### Run #1 failed first

The build passed, the login passed, and then the push failed. The end of the log:

```text
Login Succeeded
The push refers to repository [docker.io/***/hello-pipeline]
authentication required - access token has insufficient scopes
##[error]Process completed with exit code 1.
```

- `insufficient scopes` means my token was not allowed to do this. The Day 44 token could log in, but it could not push.
- So a working login only proves the token is real. It doesn't prove the token can push.
- My Docker Hub page for `hello-pipeline` showed **404**. Nothing was pushed, so the repo didn't exist yet.

The fix: on Docker Hub I made a new token that can push (**Read & Write**), saved it as `DOCKER_TOKEN` again, and ran only the failed job again:

```bash
gh secret set DOCKER_TOKEN
gh run rerun 52339152674 --failed
```

![new token and rerun](Screenshot/02b-new-token.png)

- The new token shows as a long row of `*`. The value never appears on screen.
- `--failed` runs only the jobs that failed, not the whole run.
- Attempt 2 of run #1 passed in 25 seconds and pushed both tags.

Open **Actions → Docker publish** and click the new run.

![run on main](Screenshot/03-run-main.png)

- **Docker publish** run #1, job `image` green in 19 seconds: build 8s, push 7s.
- The button says **Latest #3**. Run #1 ran 3 times: attempt 1 failed at the push, attempt 2 passed with the new token, and attempt 3 I ran again with **debug logging** turned on, to see how GitHub checks my `if`. That's why the open **Complete job** step is full of purple `##[debug]` lines.

![build log](Screenshot/04-build-log.png)

- This is attempt 3, with debug logging, so the log has extra `##[debug]` lines. Build step 8 seconds, push step 7 seconds. Runner: `Cloud: Azure`.
- The build named the image twice:

```text
naming to docker.io/***/hello-pipeline:latest done
naming to docker.io/***/hello-pipeline:sha-891ed4c done
```

- My username shows as `***`. It is saved as the `DOCKER_USERNAME` secret, and GitHub hides a secret's value **everywhere** in the log, even inside my image name, which isn't secret at all.
- The debug lines show GitHub checking my `if`:

```text
Evaluating condition for step: 'Push to Docker Hub, only from main'
Expanded: (true && ('refs/heads/main' == 'refs/heads/main'))
Result: true
```

- The `true &&` part is there because GitHub adds `success()` to every `if`: a step only runs if the steps before it passed.
- Both tags got the same digest, `sha256:6cc47ac668ca...`. One image, two names.

---

## Task 3: Push to Docker Hub

The push step logs in with my 2 secrets, pushes both tags, then logs out.

- `docker push --all-tags $IMAGE` sends every tag of that image in one command.
- `latest` moves to the newest build every time.
- `sha-<short id>` never moves. It always points at one commit, so I can go back to it.

Open https://hub.docker.com/r/saketsingh1810/hello-pipeline/tags

![tags on Docker Hub](Screenshot/05-hub-tags.png)

- Two tags: `sha-891ed4c` and `latest`. Both have digest `1db9072b9b5b`, 27.19 MB, `linux/amd64`, pushed by `saketsingh1810`.
- This digest is different from the one in screenshot 04. I took this screenshot after attempt 2 and before attempt 3.
- Attempt 3 built the **same commit** again and got a **new digest**, because an image also stores the time it was built. Both tags moved to the new image.
- So even a `sha-` tag can change if I run the same commit again. It still points at the same code, but it is no longer the exact same image.

---

## Task 4: Only push from main

This line on the push step is the gate:

```yaml
if: github.ref == 'refs/heads/main'
```

- `github.ref` is the branch that was pushed, written like `refs/heads/main`.
- On any other branch the build still runs, so I know the Dockerfile works. Only the push is skipped.

Test it on a new branch:

```bash
git switch -c try-feature
echo '<!-- feature test -->' >> web/index.html
git commit -am "Try a feature branch"
git push -u origin try-feature
```

- `git switch -c` makes a new branch and moves to it.
- The `echo` adds a comment to the page, just so there is something to commit.

![feature branch push](Screenshot/06-feature-push.png)

- **My mistake:** the first time I typed the `echo` with double quotes. Bash got `-bash: !-: event not found`. Inside double quotes, bash reads `!` as a shortcut to an old command. The `echo` never ran, so `git commit` said `nothing to commit, working tree clean`.
- So I pushed the same commit `891ed4c` to `try-feature`. That turned out to be a cleaner test: the same code, only the branch is different.
- Single quotes fix it, so the block above now uses `'<!-- feature test -->'`.

![push skipped on a feature branch](Screenshot/06b-feature-skipped.png)

- **Docker publish** run #2 on `try-feature`, job green in 8 seconds. The build passed in 4 seconds.
- **Push to Docker Hub, only from main** has a grey crossed circle and no arrow to open it: skipped. It has no log because it never ran.
- The runner still named the image `:latest` and `:sha-891ed4c`, but only on that machine. Nothing reached Docker Hub.

Clean up the test branch:

```bash
git switch main
git branch -D try-feature
git push origin --delete try-feature
```

- `Deleted branch try-feature (was 891ed4c)`, and `[deleted] try-feature` on GitHub.

---

## Task 5: Status badge

A badge is a small picture that shows if my workflow's last run on `main` passed.

```bash
echo >> README.md
echo '![Docker publish](https://github.com/saket-singh97/github-actions-practice/actions/workflows/docker-publish.yml/badge.svg)' >> README.md
git commit -am "Add Docker publish badge"
git push
```

- The first `echo` adds an empty line, so the badge starts on its own line.
- This push goes to `main`, so it also builds and pushes a new image.

Wait for the run to finish, then open the repo home page.

![badge pushed](Screenshot/07-badge-push.png)

- Commit `ad9c146`: 1 file, 2 lines. Pushed `891ed4c..ad9c146` to `main`.
- This started **Docker publish** run #3, which pushed `latest` and `sha-ad9c146` with digest `sha256:d8b963b11678...`.

![green badge](Screenshot/07b-badge.png)

- The badge under my README says **Docker publish passing**. It shows the last run on `main`, so it goes red if a push to `main` breaks the pipeline.
- Top of the file list: `ad9c146`, my badge commit, with a green tick. `1 Branch`: the test branch is gone.

---

## Task 6: Pull and run it

```bash
docker pull saketsingh1810/hello-pipeline:latest
docker run -d -p 8045:80 --name hp saketsingh1810/hello-pipeline
```

- This time the image comes from Docker Hub, not from my own build.

![pulled from Docker Hub](Screenshot/08-pull-run.png)

- `Status: Downloaded newer image for saketsingh1810/hello-pipeline:latest`.
- The digest is `sha256:d8b963b11678...`, the same as run #3. So `latest` is the image built from my badge commit.
- 3 layers came down: the layers run #3 pushed. The other 8 said `Already exists`, because they are the `nginx:1.30-alpine` layers I already had from my build in Task 1.

Open http://localhost:8045 again.

![page from the pipeline](Screenshot/09-page-from-hub.png)

- The page says `ad9c146`: my badge commit. In Task 1 the same page said `local`.
- Not `891ed4c`, because the badge push built a newer `latest`.

```bash
docker rm -f hp
```

### From git push to a running container

1. `git push` sends my commit to `main` on GitHub.
2. GitHub sees the push and starts every workflow with `on: push`. One of them is **Docker publish**.
3. A fresh runner (an Azure machine on my runs) checks out that commit.
4. `docker build` makes the image, writes the short commit id into the page and gives it 2 tags: `latest` and `sha-<short id>`.
5. The `if` checks the branch. On `main` the runner logs in with my 2 secrets, pushes both tags and logs out. On any other branch it stops after the build.
6. Docker Hub keeps the image. Anyone can pull it, no code needed.
7. On my laptop `docker pull` gets it and `docker run` starts it. The page shows which commit made it.

For my badge commit: pushed at 16:53:47 UTC, run #3 finished at 16:54:11. 24 seconds from `git push` to a new image on Docker Hub.

---

## What I learned

- **One build, two tags.** `latest` always moves to the newest build. `sha-<short id>` tells me which commit an image came from.
- **A login is not a push.** My Day 44 token logged in fine and still couldn't push. The token's access level matters.
- **Secrets are hidden everywhere.** My username is a secret, so GitHub shows `***` even inside my image name.
- **Build everywhere, push from main.** One `if: github.ref == 'refs/heads/main'` line keeps feature branches off Docker Hub, but every branch still gets its Dockerfile tested.
- **The same commit can give a new image.** Running a commit again made a new digest, and both tags moved to it.
- **The badge shows the last run on `main`**, so anyone who opens my repo sees if the pipeline works.
- **Quotes matter in bash.** `!` inside double quotes is a history shortcut. Use single quotes for text with `!`.
