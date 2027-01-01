# Day 48 – GitHub Actions Project: End-to-End CI/CD Pipeline

Today I put Day 40 to Day 47 together in one new repo: a small app, its tests, its Docker image and a full pipeline.

**Project repo:** [github-actions-capstone](https://github.com/saket-singh97/github-actions-capstone)
**Docker Hub:** [saketsingh1810/capstone-app](https://hub.docker.com/r/saketsingh1810/capstone-app)

## The plan

```
PR to main      ->  build & test  ->  PR checks pass   (no Docker push)
push to main    ->  build & test  ->  Docker build & push  ->  deploy (needs my approval)
every 12 hours  ->  pull the image  ->  run it  ->  check /health
```

| Day | What I used again today |
|---|---|
| 40-41 | `push`, `pull_request`, `schedule`, `workflow_dispatch` triggers |
| 43 | `needs:` and `if:` between jobs |
| 44 | secrets, pip cache, real tests |
| 45 | Docker build and push, `latest` + `sha-` tags, commit stamped in the image |
| 46 | reusable workflows with inputs, secrets and outputs |
| 47 | PR events, cron |

**Files:**

| File | Goes to | What it is |
|---|---|---|
| [app.py](app/app.py) | repo root | Flask app: `/` and `/health` |
| [test_app.py](app/test_app.py) | repo root | 2 tests, one for each page |
| [requirements.txt](app/requirements.txt) | repo root | `flask` and `gunicorn` |
| [Dockerfile](app/Dockerfile) | repo root | builds the image, stamps the commit in it |
| [.dockerignore](app/.dockerignore) | repo root | keeps `.git`, tests and the README out of the image |
| [README.md](app/README.md) | repo root | what the project is, plus 3 badges |
| [reusable-build-test.yml](workflow/reusable-build-test.yml) | `.github/workflows/` | reusable: install, test, send back the result |
| [reusable-docker.yml](workflow/reusable-docker.yml) | `.github/workflows/` | reusable: build, push, send back the image path |
| [pr-pipeline.yml](workflow/pr-pipeline.yml) | `.github/workflows/` | on a PR: test only |
| [main-pipeline.yml](workflow/main-pipeline.yml) | `.github/workflows/` | on `main`: test, image, deploy |
| [health-check.yml](workflow/health-check.yml) | `.github/workflows/` | every 12 hours: is the image healthy? |

---

## Task 1: The project repo

### The app

```python
COMMIT = os.environ.get("COMMIT", "local")

@app.get("/")
def home():
    return jsonify(message="Hello from my capstone pipeline", commit=COMMIT)

@app.get("/health")
def health():
    return jsonify(status="ok")
```

- `/health` is the page a pipeline (or a load balancer) can ask: "are you alive?"
- `/` shows which commit the image was built from, like my Day 45 page. So I can always tell which code is running.

```dockerfile
FROM python:3.13-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app.py .
ARG COMMIT=local
ENV COMMIT=$COMMIT
CMD ["gunicorn", "-b", "0.0.0.0:8000", "app:app"]
```

- `requirements.txt` is copied first. If only `app.py` changes, Docker reuses the layer with the packages.
- `gunicorn` runs the app. Flask's own server is only meant for testing on a laptop.
- `ARG` gets the commit at build time, `ENV` keeps it for when the app runs.

### Make the repo

```bash
cd ~
gh repo create github-actions-capstone --public --clone
cd github-actions-capstone
```

- This makes an empty public repo on GitHub and clones it to my laptop.

### Secret and variable

```bash
gh secret set DOCKER_TOKEN
gh variable set DOCKER_USERNAME --body saketsingh1810
```

- `gh secret set` asks me to paste the token. It never shows up on screen.
- The token is a Docker Hub token with **Read & Write**. On Day 45 I learned a read-only token can log in but can't push.
- My Docker username is not a secret. It's on my public Docker Hub page. So it's a **variable**, read with `${{ vars.DOCKER_USERNAME }}`.
- On Day 45 my username was a secret, and GitHub hid it as `***` everywhere, even in image names. GitHub also won't send a job output that has a secret in it. My `image_url` output has the username, so a secret would have blocked it.

### The `production` environment

In the browser: **Settings → Environments → New environment**, name it `production`, **Configure environment**. Tick **Required reviewers**, add myself, **Save protection rules**.

![production environment](Screenshot/01-environment.png)

- `Required reviewers` is ticked and `saket-singh97` is the reviewer.
- I left **Prevent self-review** unticked. If it's ticked, the person who pushed can't approve. I'm the only person in this repo, so I'd never be able to deploy.
- I made the environment **before** the first push. If a workflow names an environment that doesn't exist yet, GitHub makes it on its own with no rules, and the deploy would run without waiting.

### Copy and push

```bash
D48="/mnt/s/Devops Training/90DaysOfDevOps/2026/day-48"
cp -r "$D48"/app/. .
mkdir -p .github/workflows
cp "$D48"/workflow/*.yml .github/workflows/
```

- `app/.` with the dot copies the hidden `.dockerignore` too.

```bash
git add .
git commit -m "Add capstone app and pipeline"
git branch -M main
git push -u origin main
```

- `git branch -M main` makes sure my branch is called `main`. The pipeline only runs on `main`.

![setup in the terminal](Screenshot/02a-setup-terminal.png)

- Repo, secret, variable, copy and push all in one go. The first commit is `0c75627` with 11 files.
- I hid what `gh secret set` showed while I pasted. It prints one `*` for each character, and even the length of a secret is better kept private.

![files pushed](Screenshot/02b-files-pushed.png)

- All the files are on `main`, with the workflows inside `.github/workflows`.
- The badges say `no status` here because no run had finished yet.
- This push also started **Main pipeline #1**. test (8s) and docker (28s) passed, then deploy stopped and waited for me.

---

## Task 2: Reusable workflow, build and test

```yaml
on:
  workflow_call:
    inputs:
      python_version:
        type: string
        default: "3.13"
      run_tests:
        type: boolean
        default: true
    outputs:
      test_result:
        value: ${{ jobs.build-test.outputs.test_result }}
      short_sha:
        value: ${{ jobs.build-test.outputs.short_sha }}
```

```yaml
      - name: Run the tests
        id: tests
        if: inputs.run_tests
        run: |
          if python -m unittest -v; then
            echo "test_result=passed" >> "$GITHUB_OUTPUT"
          else
            echo "test_result=failed" >> "$GITHUB_OUTPUT"
            exit 1
          fi
```

- It checks out the code, sets up Python with the pip cache (Day 44), installs the packages and runs the tests.
- `test_result` is `passed` or `failed`. If the tests are turned off, the job output falls back to `skipped`.
- `short_sha` is the first 7 characters of the commit id. I added it because `${{ }}` can't cut a string, and the Docker job needs it for the `sha-` tag.
- It only builds and tests. It never deploys.

---

## Task 3: Reusable workflow, Docker build and push

```yaml
      - name: Log in to Docker Hub
        run: echo "$TOKEN" | docker login -u "${IMAGE%%/*}" --password-stdin

      - name: Build with 2 tags
        run: |
          docker build --build-arg COMMIT="${TAG#sha-}" \
            -t "$IMAGE:$TAG" -t "$IMAGE:latest" .

      - name: Push
        id: push
        run: |
          docker push --all-tags "$IMAGE"
          echo "image_url=docker.io/$IMAGE:$TAG" >> "$GITHUB_OUTPUT"
```

- Inputs: `image_name` and `tag`. Secret: `docker_token`.
- `${IMAGE%%/*}` cuts everything from the first `/`. From `saketsingh1810/capstone-app` it leaves `saketsingh1810`, the user name. So I don't need a separate username secret.
- `${TAG#sha-}` takes `sha-` off the front, so the image stores just the commit id.
- It always pushes 2 tags: the one I asked for, and `latest`.
- `image_url` goes back to the caller, so the deploy job knows what to deploy.

---

## Task 4: PR pipeline

```yaml
on:
  pull_request:
    branches: [main]
    types: [opened, synchronize]

jobs:
  build-test:
    uses: ./.github/workflows/reusable-build-test.yml
    with:
      run_tests: true

  pr-comment:
    needs: build-test
```

- No Docker job here on purpose. A PR is not approved code yet, so nothing from it should reach Docker Hub.

Make a change on a branch and open a PR:

```bash
git switch -c feature/new-message
sed -i 's/capstone pipeline"/capstone pipeline, v2"/' app.py
git commit -am "Change the hello message"
git push -u origin feature/new-message
```

- `sed -i` changes the hello message right inside `app.py`.

```bash
gh pr create --title "Change the hello message" --body "New text on the home page."
```

Open the PR link, wait a minute, then click **Details** next to **PR pipeline / pr-comment**. Click **Summary** on the left.

![PR pipeline](Screenshot/03-pr-pipeline.png)

- PR #1 from `feature/new-message` started **PR pipeline #1**. It passed in 25s.
- Only 2 jobs: `build-test / build-test` (10s) and `pr-comment` (4s). **No docker job**, so nothing from the PR went to Docker Hub.
- The name `build-test / build-test` means: the `build-test` job in my file calls the reusable workflow, and its `build-test` job does the work.
- The line at the bottom came from `$GITHUB_STEP_SUMMARY`: `PR checks passed for feature/new-message`.

---

## Task 5: Main branch pipeline

```yaml
jobs:
  test:
    uses: ./.github/workflows/reusable-build-test.yml

  docker:
    needs: test
    if: needs.test.outputs.test_result == 'passed'
    uses: ./.github/workflows/reusable-docker.yml
    with:
      image_name: ${{ vars.DOCKER_USERNAME }}/capstone-app
      tag: sha-${{ needs.test.outputs.short_sha }}
    secrets:
      docker_token: ${{ secrets.DOCKER_TOKEN }}

  deploy:
    needs: docker
    environment:
      name: production
```

- 3 jobs in a line: test, then image, then deploy.
- The image is only built if the tests said `passed`.
- `environment: production` makes the deploy job wait until I approve it.

Merge the PR:

```bash
gh pr merge --merge --delete-branch
git pull
```

Open **Actions → Main pipeline** and click the newest run. The deploy job waits for me.

![waiting for approval](Screenshot/04-waiting-approval.png)

- The merge commit `96cd6f0` started **Main pipeline #2**.
- `test / build-test` passed in 7s, `docker / docker` in 23s. The image was already on Docker Hub before I approved anything.
- `deploy` says `production waiting for review`, and the run status is **Waiting**. The yellow banner has the **Review deployments** button.

Click **Review deployments**, tick **production**, click **Approve and deploy**. Wait until all 3 jobs are green.

Click the **deploy** job.

![deploy log](Screenshot/06-deploy-log.png)

- All 3 jobs are green on the left. deploy took 3s.
- `Deploying image: docker.io/saketsingh1810/capstone-app:sha-96cd6f0 to production`. The `image_url` output went from the Docker job to deploy, and the tag is the same `96cd6f0` as the commit.
- `Evaluated environment url: https://hub.docker.com/r/saketsingh1810/capstone-app`. That's the `url:` I gave the environment. It shows up as a link on the run page.
- docker finished at 07:43:00 and deploy started at 07:44:04. That minute was the pipeline waiting for me.

**Main pipeline #1 was still waiting.** I never approved the run from my first push, and the run from the merge went ahead anyway. Each run waits on its own, and a newer run doesn't cancel an older one. GitHub keeps a waiting deploy for up to 30 days, then fails it.

Open my [Docker Hub page](https://hub.docker.com/r/saketsingh1810/capstone-app).

![Docker Hub](Screenshot/07-docker-hub.png)

- `saketsingh1810/capstone-app`, tag `latest`, 46.6 MB, updated 2 minutes ago.
- The Docker job log shows both tags have the same digest, so they are one image with 2 names:

```
latest: digest: sha256:a328ec2828a8... size: 856
sha-96cd6f0: digest: sha256:a328ec2828a8... size: 856
```

- Main pipeline #1 also pushed `sha-0c75627`, because its docker job ran before the wait.

---

## Task 6: Scheduled health check

```yaml
on:
  schedule:
    - cron: "0 */12 * * *"  # every 12 hours
  workflow_dispatch:
```

```yaml
      - name: Check /health
        run: |
          sleep 5
          code=$(curl -s -o /dev/null -w "%{http_code}" localhost:8000/health)
```

- It pulls `latest` from Docker Hub, runs it, waits 5 seconds and asks `/health`.
- The report goes to `$GITHUB_STEP_SUMMARY`. Whatever I write there shows up on the run's **Summary** page.
- `if: always()` on the last step removes the container even when the check fails.

Run it now:

```bash
gh workflow run health-check.yml
```

Open **Actions → Health check**, click the run. The report is on the **Summary** page.

![health summary](Screenshot/08-health-summary.png)

- **Health check #1**, manually triggered, passed in 32s. The `health` job itself took 13s.
- Report: `Image: saketsingh1810/capstone-app:latest`, `Status: PASSED`, `Time: Fri Jan 1 07:46:06 UTC 2027` (that's 1:16 PM in India).
- No log digging needed. The result is right on the run page.

Click the **health** job.

![health log](Screenshot/09-health-log.png)

- `Status code: 200` from `/health`.
- `{"commit":"96cd6f0","message":"Hello from my capstone pipeline, v2"}` from `/`.
- So `latest` on Docker Hub really is my merged code: the `v2` text from the PR and the merge commit id, stamped in by `--build-arg COMMIT`.

---

## Task 7: Badges and what's next

The repo's README has a badge for each pipeline. Open the repo on GitHub.

![README badges](Screenshot/10-readme-badges.png)

- All 3 badges say `passing`: PR pipeline, Main pipeline, Health check.
- A badge is just an image link: `.../actions/workflows/<file>.yml/badge.svg`. GitHub draws it from the latest run of that workflow.
- Earlier, in 02b, the same badges said `no status`.

**What I'd add next:**

| Idea | Why |
|---|---|
| a `staging` environment before `production` | test the real image somewhere safe first |
| roll back to the last good `sha-` tag | if the health check fails, go back in one step |
| a Slack message when a deploy or health check fails | so I don't have to keep checking the Actions page |
| an image scan (Trivy) after the build | stop images with known security holes. That's Day 49 |

---

## What I learned

- **Reusable workflows plus outputs is what makes this a pipeline.** `test_result` and `short_sha` go from test to docker, and `image_url` goes from docker to deploy. Each job only knows what the job before it sent.
- **Only one secret was needed.** The Docker username is public, so it's a variable. The login step gets it from the image name with `${IMAGE%%/*}`.
- **A PR only tests.** Docker Hub only gets images from code that is already on `main`.
- **Approval stops the deploy, not the build.** The image was pushed before I clicked approve. Each run waits on its own too: run #1 was still waiting while run #2 went out.
- **Make the environment before the first push.** If you don't, GitHub makes it with no rules.
- **The health check is the real proof.** It pulled `latest` and got back `96cd6f0` and the `v2` text, the exact code I merged.
