# Day 43 – Jobs, Steps, Env Vars & Conditionals

Till now my jobs ran on their own, all at the same time. Today I made them wait for each other, pass data to each other, and skip steps when they are not needed.

**My practice repo:** [github-actions-practice](https://github.com/saket-singh97/github-actions-practice)

**Files I used today:**

| File | Starts on | What it shows |
|---|---|---|
| [multi-job.yml](workflow/multi-job.yml) | a button | build, then test, then deploy (`needs:`) |
| [env-levels.yml](workflow/env-levels.yml) | a button | variables at 3 levels, and GitHub's own values |
| [pass-data.yml](workflow/pass-data.yml) | a button | one job hands a value to the next (`outputs:`) |
| [if-checks.yml](workflow/if-checks.yml) | a push or a PR | steps and jobs that run only sometimes (`if:`) |
| [smart-pipeline.yml](workflow/smart-pipeline.yml) | a push to any branch | lint and test together, then a summary |

---

## Task 1: Jobs that wait for each other

Jobs run at the same time by default. `needs:` changes that. A job with `needs: build` waits for `build`, and runs **only if `build` passed**.

```yaml
---
name: Build test deploy

on:
  workflow_dispatch:
    inputs:
      break_build:
        description: Make the build fail on purpose
        type: boolean
        default: false

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - name: Build
        run: echo "Building the app"

      - name: Break it on purpose
        if: inputs.break_build
        run: |
          echo "The build broke"
          exit 1

  test:
    needs: build
    runs-on: ubuntu-latest
    steps:
      - name: Test
        run: echo "Running tests"

  deploy:
    needs: test
    runs-on: ubuntu-latest
    steps:
      - name: Deploy
        run: echo "Deploying"
```

- `break_build` is a tick box on the Run button. It lets me break the build without changing the file.

```bash
cd ~/github-actions-practice
git pull
D43="/mnt/s/Devops Training/90DaysOfDevOps/2026/day-43"
cp "$D43/workflow/multi-job.yml" .github/workflows/
git add .github/workflows/multi-job.yml
git commit -m "Add build test deploy chain"
git push
```

```bash
sleep 5
gh workflow run multi-job.yml
sleep 5
RUN=$(gh run list --workflow multi-job.yml --limit 1 --json databaseId --jq '.[0].databaseId')
gh run watch "$RUN"
```

![chain run](Screenshot/01-chain-run.png)

- Pushed as commit `74384df`. I ran `git commit` twice by mistake. The second one just said `nothing to commit`, no harm done.
- The watch shows the jobs in order: build, then test, then deploy. Each took 3 seconds.
- In build, `Break it on purpose` has a `-` in front. The tick box was off, so `if: inputs.break_build` was false and the step was skipped.

![chain graph](Screenshot/02-chain-graph.png)

- The graph draws the chain: **build → test → deploy**, joined by lines.
- Each job 3s, but the whole run took **30s**. Every job waits for the one before it, and each one needs a new machine to start.

### What if the build fails?

```bash
gh workflow run multi-job.yml -f break_build=true
sleep 5
RUN=$(gh run list --workflow multi-job.yml --limit 1 --json databaseId --jq '.[0].databaseId')
gh run watch "$RUN"
gh run view "$RUN"
```

![chain broken](Screenshot/03-chain-broken.png)

- `build` failed at `Break it on purpose` with exit code 1.
- `test` and `deploy` have a `-` in front and no time. They never started.
- The whole run took 13s, not 30s. Nothing ran after the build broke.

![chain broken graph](Screenshot/04-chain-broken-graph.png)

- `build` is red. `test` and `deploy` show the grey skipped circle.
- This is why `needs:` matters: **a broken build never reaches deploy.**

---

## Task 2: Variables at 3 levels

`env:` can sit at 3 places. The higher it sits, the more steps can see it.

| Where | Who can see it |
|---|---|
| top of the file (workflow) | every job and every step |
| inside a job | every step of that job |
| inside a step | only that step |

```yaml
---
name: Env levels

on:
  workflow_dispatch:

env:
  APP_NAME: book-shelf

jobs:
  show:
    runs-on: ubuntu-latest
    env:
      ENVIRONMENT: staging
    steps:
      - name: Print all three
        env:
          VERSION: 1.0.0
        run: |
          echo "App: $APP_NAME"
          echo "Environment: $ENVIRONMENT"
          echo "Version: $VERSION"

      - name: Is VERSION here too?
        run: |
          echo "Version: '$VERSION'"

      - name: Which commit, and who started it
        run: |
          echo "Commit: ${{ github.sha }}"
          echo "Started by: ${{ github.actor }}"
```

- `github.sha` and `github.actor` are not variables I made. GitHub fills them in for every run. They are called **context** values, and I read them with `${{ }}`.

```bash
cp "$D43/workflow/env-levels.yml" "$D43/workflow/pass-data.yml" .github/workflows/
git add .github/workflows/env-levels.yml .github/workflows/pass-data.yml
git commit -m "Add env levels and pass data workflows"
git push
```

```bash
sleep 5
gh workflow run env-levels.yml
sleep 5
RUN=$(gh run list --workflow env-levels.yml --limit 1 --json databaseId --jq '.[0].databaseId')
gh run watch "$RUN" > /dev/null
gh run view "$RUN" --log | grep -E "App:|Environment:|Version:|Commit:|Started by:" | grep -v echo
```

![env levels](Screenshot/05-env-levels.png)

- All three were there in one step: `App: book-shelf`, `Environment: staging`, `Version: 1.0.0`.
- The next step printed `Version: ''`. `VERSION` was set inside the first step only, so the second step could not see it.
- `Commit:` is `e5b344f8...`, the same commit I just pushed (`e5b344f`). `Started by: saket-singh97`.
- The first 3 lines (`Version: 20261207.648`, `Commit: 28fb6ac...`, `Version: 20261214.36.1`) are not mine. They come from `Set up job`, where GitHub prints details of the machine image. My grep caught them because they also have `Version:` and `Commit:` in them.

---

## Task 3: Pass a value from one job to the next

Every job gets its own new machine. So a variable made in one job is not there in the next job. To send a value across, I use an **output**.

```yaml
---
name: Pass data between jobs

on:
  workflow_dispatch:

jobs:
  make-date:
    runs-on: ubuntu-latest
    outputs:
      today: ${{ steps.pick.outputs.today }}
    steps:
      - name: Pick today's date
        id: pick
        run: echo "today=$(date +%F)" >> "$GITHUB_OUTPUT"

      - name: Also save it as a normal variable
        run: echo "TODAY=$(date +%F)" >> "$GITHUB_ENV"

      - name: Can this job see the variable?
        run: echo "TODAY in make-date is '$TODAY'"

  use-date:
    needs: make-date
    runs-on: ubuntu-latest
    steps:
      - name: Read the output
        run: |
          echo "Date from make-date: ${{ needs.make-date.outputs.today }}"

      - name: Can this job see the variable?
        run: echo "TODAY in use-date is '$TODAY'"
```

The value goes through 3 hops:

```text
step "pick" writes   today=2026-12-22   into $GITHUB_OUTPUT
job make-date says   outputs: today = steps.pick.outputs.today
job use-date reads   needs.make-date.outputs.today
```

- `id: pick` gives the step a name, so the job can point to it.
- `use-date` must have `needs: make-date`. Without it, it can't read the output.
- I also saved the date into `$GITHUB_ENV`, to see how far a normal variable goes.

```bash
gh workflow run pass-data.yml
sleep 5
RUN=$(gh run list --workflow pass-data.yml --limit 1 --json databaseId --jq '.[0].databaseId')
gh run watch "$RUN" > /dev/null
gh run view "$RUN" --log | grep -E "Date from make-date|TODAY in" | grep -v echo
```

![pass data](Screenshot/06-pass-data.png)

- `use-date` printed `Date from make-date: 2026-12-22`. The output crossed from one job to the other.
- `TODAY in make-date is '2026-12-22'`. A variable put in `$GITHUB_ENV` works in the **next steps of the same job**.
- `TODAY in use-date is ''`. Empty. The variable did not reach the other job, because it ran on a different machine.

**Why pass outputs between jobs?** One job finds out something (a version number, an image tag, a date), and a later job needs it. Running the same command again in the next job could give a different answer. An output makes sure both jobs use the same value.

---

## Task 4: Run only sometimes (`if:`)

```yaml
---
name: If checks

on:
  push:
    branches: ["**"]
  pull_request:
    branches: [main]

jobs:
  checks:
    runs-on: ubuntu-latest
    steps:
      - name: Where am I?
        run: echo "Event is ${{ github.event_name }}, ref is ${{ github.ref }}"

      - name: Only on main
        if: github.ref == 'refs/heads/main'
        run: echo "This is the main branch"

      - name: A check that fails, but is allowed to
        id: flaky
        continue-on-error: true
        run: |
          echo "Pretend this check is broken"
          exit 1

      - name: Only if the check above failed
        if: steps.flaky.outcome == 'failure'
        run: echo "The check failed, and the job still goes on"

      - name: Does failure() see it?
        if: failure()
        run: echo "failure() is true"

  push-only:
    if: github.event_name == 'push'
    runs-on: ubuntu-latest
    steps:
      - name: Runs on a push, not on a PR
        run: echo "This run came from a push"
```

| Line | What it does |
|---|---|
| `if:` on a step | skips only that step when it is false |
| `if:` on a job | skips the whole job when it is false |
| `continue-on-error: true` | the step can fail, and the job still carries on |
| `steps.flaky.outcome` | the real result of the step with `id: flaky` |
| `failure()` | true when the job is failing so far |

- `branches: ["**"]` means any branch.
- `gh run watch "$RUN" > /dev/null` waits till the run is done, without filling my screen.
- I added the `failure()` step to see if it notices the failed check.

```bash
cp "$D43/workflow/if-checks.yml" .github/workflows/
git add .github/workflows/if-checks.yml
git commit -m "Add if checks"
git push
sleep 5
RUN=$(gh run list --workflow if-checks.yml --limit 1 --json databaseId --jq '.[0].databaseId')
gh run watch "$RUN"
```

![if checks on main](Screenshot/07-if-checks-push.png)

- Pushed as commit `2bc5f85`, and the push started the run by itself.
- `gh run watch` said `already completed with 'success'`. The run took only 10s.

![if checks steps](Screenshot/08-if-checks-main.png)

![if checks steps](Screenshot/08b-if-checks-main.png)

- The run is green, with both jobs ticked: `checks` and `push-only`.
- But there is `1 error` under Annotations: `Process completed with exit code 1`. That is my broken check. It failed, and the run still passed.
- Inside `checks`:
  - `Where am I?`: `Event is push, ref is refs/heads/main`
  - `Only on main`: ran, because this was main
  - `A check that fails, but is allowed to`: shows `Error: Process completed with exit code 1`, but its icon is a tick
  - `Only if the check above failed`: ran, because `steps.flaky.outcome` was `failure`
  - `Does failure() see it?`: **skipped**
- The GitHub API says the same thing about the broken check: its `conclusion` is `success`. So a step has two results. `outcome` is what really happened (failure), and `conclusion` is what counts after `continue-on-error` (success).
- That is why `failure()` was false. As far as the job knows, nothing failed.

**What does `continue-on-error: true` do?** It lets a step fail without failing the job. The error still shows in the log and in Annotations, but the step counts as passed. It is useful for a check I want to see but not block on. The catch: `failure()` won't notice it, so I check `steps.<id>.outcome` instead.

---

## Task 5: Putting it together

```yaml
---
name: Smart pipeline

on:
  push:
    branches: ["**"]

jobs:
  lint:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7

      - name: Check the workflow files
        run: yamllint -d relaxed .github/workflows/

  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7

      - name: Does hello.sh say the right thing?
        run: |
          bash hello.sh
          test "$(bash hello.sh)" = "Hello SAKET"

  summary:
    needs: [lint, test]
    runs-on: ubuntu-latest
    steps:
      - name: Push to main
        if: github.ref_name == 'main'
        run: echo "This was a push to main"

      - name: Push to a feature branch
        if: github.ref_name != 'main'
        env:
          BRANCH: ${{ github.ref_name }}
        run: |
          echo "This was a push to a feature branch: $BRANCH"

      - name: Commit message
        env:
          MESSAGE: ${{ github.event.head_commit.message }}
        run: |
          echo "Commit message: $MESSAGE"
```

- `lint` and `test` have no `needs:`, so they run at the same time.
- `summary` has `needs: [lint, test]`, so it waits for **both**.
- `lint` uses `yamllint`, and `test` checks that my `hello.sh` from Day 40 still prints `Hello SAKET`. Both tools come ready on `ubuntu-latest`.
- The branch name and the commit message go through `env:` first, like on Day 41. Anyone who can push picks the branch name and the message, so I don't put them straight into the script.
- First I wrote `run: echo "This was a push to a feature branch: $BRANCH"` on one line. yamllint failed it. The `: ` inside the line breaks YAML. Same trap as Day 41, so I used `run: |`.
- The hint says `github.event.commits[0].message`. That is the **first** commit of the push. `head_commit.message` is the **last** one, which is what I want when I push more than one commit.

### Push to main

```bash
cp "$D43/workflow/smart-pipeline.yml" .github/workflows/
git add .github/workflows/smart-pipeline.yml
git commit -m "Add smart pipeline"
git push
sleep 5
RUN=$(gh run list --workflow smart-pipeline.yml --limit 1 --json databaseId --jq '.[0].databaseId')
gh run watch "$RUN"
gh run view "$RUN" --log | grep -E "This was a push|Commit message:" | grep -v echo
```

![smart pipeline on main](Screenshot/09-smart-main.png)

- Pushed as commit `5e3c812`. The run passed in 22s.
- `test` (3s) and `lint` (6s) both ran. In `summary`, `Push to main` ran and `Push to a feature branch` has a `-` (skipped).
- The log says `This was a push to main` and `Commit message: Add smart pipeline`.
- The `slTo` in the push output is just me typing while git was printing. Not an error.

![smart pipeline graph](Screenshot/10-smart-graph.png)

- `lint` and `test` sit in one box, which means they ran together. Both lines join into `summary`.
- From the API: `lint` started at 06:27:48 and `test` at 06:27:49. `summary` started at 06:28:00, after `lint` finished at 06:27:54.

### Push to a feature branch

```bash
git switch -c feature/readme-note
echo "Day 43: testing a feature branch" >> README.md
git commit -am "Add a note to the README"
git push -u origin feature/readme-note
sleep 5
RUN=$(gh run list --workflow smart-pipeline.yml --branch feature/readme-note --limit 1 --json databaseId --jq '.[0].databaseId')
gh run watch "$RUN" > /dev/null
gh run view "$RUN" --log | grep -E "This was a push|Commit message:" | grep -v echo
```

![smart pipeline on a feature branch](Screenshot/11-smart-feature.png)

- New branch `feature/readme-note`, commit `eb1be16`.
- This time the log says `This was a push to a feature branch: feature/readme-note`.
- `Commit message: Add a note to the README`. Same file, and a different step ran because the branch changed.

### Open a PR from that branch

```bash
gh pr create --base main --title "Add a note to the README" --body "Testing if checks on a pull request"
sleep 40
gh run list --limit 6
```

![runs after the PR](Screenshot/12-pr-runs.png)

- PR #2 opened. That started 2 new runs with the `pull_request` event: `If checks` and my `PR check` from Day 41.
- Below them are the 2 runs from the feature branch push, and the 2 from main.
- `Smart pipeline` did not run for the PR. It only listens to `push`.

![push-only skipped on the PR](Screenshot/13-push-only-skipped.png)

- `Triggered via pull request`, `opened #2`.
- `checks` ran, and `push-only` shows the skipped circle with `0s`. `if: github.event_name == 'push'` was false.
- From the API: in this run `Only on main` was skipped too. On a PR, the ref is `refs/pull/2/merge`, not `refs/heads/main`.

### Clean up

```bash
git switch main
gh pr close feature/readme-note --delete-branch
git branch -a
gh run list --limit 12
```

![all runs today](Screenshot/14-all-runs.png)

- My first try at closing failed: `gh pr close --delete-branch` said `number, url, or branch required`. This `gh` version wants the branch name or PR number. With `feature/readme-note` it worked: PR #2 closed and the branch was deleted.
- `git branch -a` still lists `remotes/origin/feature/readme-note` and an old `remotes/origin/day41-readme`. GitHub has only `main` now. These are old copies on my laptop. `git fetch --prune` clears them.
- 11 runs today: 10 green, and 1 red, which was the build I broke on purpose.

---

## `needs:` and `outputs:` in my own words

- **`needs:`** means "wait for this job, and run only if it passed". It turns a group of jobs into a chain.
- **`outputs:`** means "this job leaves a value for later jobs". The later job reads it with `needs.<job>.outputs.<name>`.
- One gives the order, the other carries the data.

---

## What I learned

- **Jobs run together unless I say `needs:`.** With `needs:`, a broken build stops test and deploy.
- **A step's `env` stays in that step.** For the whole job, put it on the job. For every job, put it at the top.
- **Each job is a new machine.** Variables don't travel between jobs. Outputs do.
- **`continue-on-error` hides the failure from `failure()`.** `steps.<id>.outcome` still shows the truth.
- **The same file can act differently.** Main or feature branch, push or PR, `if:` decides which steps run.
