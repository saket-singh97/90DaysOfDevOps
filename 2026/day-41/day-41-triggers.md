# Day 41 – Triggers & Matrix Builds

Yesterday my pipeline ran only when I pushed. Today I learned the other ways to start it, and how to run one job on many machines at the same time.

A **trigger** is the thing that starts a workflow. It goes under `on:`.

**My practice repo:** [github-actions-practice](https://github.com/saket-singh97/github-actions-practice)

**Files I used today:**

| File | Trigger | What it does |
|---|---|---|
| [pr-check.yml](workflow/pr-check.yml) | a pull request | prints the branch name of the PR |
| [nightly.yml](workflow/nightly.yml) | a clock, every night | prints who started it and the time |
| [manual.yml](workflow/manual.yml) | a button I click | asks me staging or production |
| [matrix-1.yml](workflow/matrix-1.yml) | a push to main | one job on 3 Python versions |
| [matrix-2.yml](workflow/matrix-2.yml) | a push to main | the same, on Linux and Windows |
| [matrix-3.yml](workflow/matrix-3.yml) | a push to main | one pair removed, and one job fails |

In the practice repo, all of them sit in `.github/workflows/`.

---

## Task 1: Run on a pull request

A **pull request** (PR) is how I ask to add my branch to `main`. A PR check runs before anything goes into `main`.

```yaml
---
name: PR check

on:
  pull_request:
    types: [opened, synchronize]
    branches: [main]

jobs:
  check:
    runs-on: ubuntu-latest
    steps:
      - name: Which branch is this PR from?
        env:
          BRANCH: ${{ github.head_ref }}
        run: |
          echo "PR check running for branch: $BRANCH"

      - name: What happened to the PR?
        run: |
          echo "Event is ${{ github.event_name }}"
          echo "Action is ${{ github.event.action }}"
```

| Line | What it means |
|---|---|
| `types: [opened, synchronize]` | run when the PR is opened, and when I push new commits to it |
| `branches: [main]` | only for PRs that want to go into `main` |
| `github.head_ref` | the name of my branch, the one the PR comes from |

Why did I put the branch name in `env:` first? Anyone can open a PR with any branch name. If I put `${{ github.head_ref }}` straight into `run:`, a strange branch name could become a command. GitHub's security guide says to pass it through `env:`.

The line with `: ` inside is under `run: |`. Without the `|`, YAML reads `branch: ` as a new key and the file breaks.

```bash
cd ~/github-actions-practice
git pull
D41="/mnt/s/Devops Training/90DaysOfDevOps/2026/day-41"
cp "$D41/workflow/pr-check.yml" .github/workflows/
git add .
git commit -m "Add PR check"
git push
```

![PR check added](Screenshot/00-pr-check-added.png)

The PR check file is now on `main`.

Then I made a branch, changed one line and opened a PR:

```bash
git switch -c day41-readme
echo "Day 41: learning triggers" >> README.md
git commit -am "Add a line to README"
git push -u origin day41-readme
gh pr create --base main --title "Add a line to README" --body "Testing the PR check"
sleep 5
gh pr checks --watch
```

![PR created](Screenshot/01-pr-created.png)

The first `gh pr checks --watch` printed nothing. GitHub had not started the checks yet, even after 5 seconds. I ran it again and got 2 checks:

| Check | Started by | Time |
|---|---|---|
| `PR check/check` | `pull_request`, because I opened the PR | 3s |
| `My first pipeline/greet` | `push`, because I pushed my branch | 8s |

One action from me, two pipelines. My Day 40 file runs on every push, on any branch, so it ran too.

![PR page](Screenshot/02-pr-page.png)

**Does it show up on the PR page?** Yes. Above the Merge button it says **All checks have passed, 2 successful checks**, and the Checks tab shows 2. The small tick next to my commit `9b03709` means the same thing.

If a check had failed, this box would be red. That's how a team knows a PR is not ready to merge.

Then I pushed one more commit to the same branch:

```bash
echo "PR checks run again when I push" >> README.md
git commit -am "Update README again"
git push
sleep 5
gh pr checks --watch
ID=$(gh run list --workflow pr-check.yml --limit 1 --json databaseId --jq '.[0].databaseId')
gh run view $ID --log | grep -E "running for|Action is"
```

![PR updated](Screenshot/03-pr-updated.png)

Both checks ran again for the new commit. The log shows:

```
PR check running for branch: day41-readme
Action is synchronize
```

`synchronize` is GitHub's word for "new commits came to this PR". The first run said `opened`. My `types: [opened, synchronize]` line covers both.

`grep` also found the `echo` commands themselves. Those are the lines with `##[group]Run` and the strange `^[[36;1m` symbols, which are colour codes. The clean lines are the output.

---

## Task 2: Run on a clock

```yaml
on:
  schedule:
    - cron: "0 0 * * *"
  workflow_dispatch:
```

A **cron** line has 5 parts:

```
0     0     *     *     *
min   hour  day   month weekday
```

`*` means "every". So `0 0 * * *` means minute 0, hour 0, every day: midnight.

The clock is in **UTC**, not India time. Midnight UTC is 5:30 AM in India.

I also added `workflow_dispatch:`, so I can test it now and don't have to wait for midnight.

```bash
gh pr merge --squash --delete-branch
git log --oneline -3
cp "$D41/workflow/nightly.yml" .github/workflows/
git add .
git commit -m "Add nightly check"
git push
```

```bash
gh workflow run nightly.yml
sleep 5
gh run list --workflow nightly.yml
```

![nightly](Screenshot/04-nightly.png)

`gh pr merge` did 4 things in one command:

1. merged the PR as one commit: `ff63cd8 Add a line to README (#1)`
2. deleted the branch on GitHub
3. deleted the branch on my laptop
4. moved me back to `main` and pulled the new commit

Then `gh workflow run` started the nightly check right away. The list shows the event as `workflow_dispatch`, which means it was started by hand. The real run at midnight will say `schedule`.

**What is the cron for every Monday at 9 AM?**

| Cron | When it runs |
|---|---|
| `0 0 * * *` | every day at 00:00 UTC (5:30 AM in India) |
| `0 9 * * 1` | **every Monday at 9:00 AM UTC** (the answer) |
| `30 3 * * 1` | every Monday at 9:00 AM India time (that is 3:30 AM UTC) |

In the last part, `1` is Monday. `0` is Sunday.

Later the same morning I checked the list again:

![nightly same day](Screenshot/13-nightly-same-day.png)

Still only my manual run. The first run from the clock will be on 22 December at 00:00 UTC.

---

## Task 3: Run with a button

```yaml
---
name: Manual deploy

on:
  workflow_dispatch:
    inputs:
      environment:
        description: Where should it go?
        type: choice
        options:
          - staging
          - production
        default: staging

jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
      - name: Pretend to deploy
        run: |
          echo "Deploying to ${{ inputs.environment }}"
          echo "Started by ${{ github.actor }}"
```

`type: choice` gives me a dropdown, so nobody can type a wrong name. It doesn't really deploy anything yet, it only prints.

```bash
cp "$D41/workflow/manual.yml" .github/workflows/
git add .
git commit -m "Add manual deploy"
git push
```

Then on GitHub: **Actions** tab, **Manual deploy** on the left, **Run workflow**, pick `production`, and click the green button.

![manual run](Screenshot/05-manual-run.png)

The run page says **Manually triggered**, and under the file name: `on: workflow_dispatch`. It took 12 seconds.

![manual log](Screenshot/06-manual-log.png)

**Can I start it by hand and see my input?** Yes. I picked `production` in the dropdown, and the step printed:

```
Deploying to production
Started by saket-singh97
```

---

## Task 4: One job, many machines

A **matrix** is a list of values. GitHub makes one job for each value and runs them at the same time.

First, why are the versions in quotes? I learned this on Day 38:

```bash
python3 -c 'import yaml; print(yaml.safe_load("v: [3.10, 3.11, 3.12]"))'
python3 --version
python3 -c "import tomllib"
```

![yaml trap](Screenshot/07-yaml-trap.png)

- `3.10` without quotes became `3.1`. GitHub would try to install Python 3.1, which is very old. With quotes, `"3.10"` is text and stays `3.10`.
- My laptop has Python 3.10.12, and `import tomllib` fails on it. I use this in Task 5.

```yaml
    strategy:
      matrix:
        python-version: ["3.10", "3.11", "3.12"]
    steps:
      - name: Install Python
        uses: actions/setup-python@v7
        with:
          python-version: ${{ matrix.python-version }}

      - name: Which Python?
        run: python --version
```

`${{ matrix.python-version }}` is a blank. Each job fills it with its own version.

```bash
cp "$D41/workflow/matrix-1.yml" .github/workflows/matrix.yml
git add .
git commit -m "Add Python matrix"
git push
```

![3 jobs](Screenshot/08-matrix-3.png)

The summary has a box called **Matrix: test** with 3 jobs inside. One job in the file became 3. All 3 passed, and the run took 17 seconds:

| Job | Python it got |
|---|---|
| `test (3.10)` | 3.10.22 |
| `test (3.11)` | 3.11.18 |
| `test (3.12)` | 3.12.16 |

Then I added a second list, for the machine:

```yaml
    runs-on: ${{ matrix.os }}
    strategy:
      matrix:
        os: [ubuntu-latest, windows-latest]
        python-version: ["3.10", "3.11", "3.12"]
```

```bash
cp "$D41/workflow/matrix-2.yml" .github/workflows/matrix.yml
git commit -am "Add Windows to the matrix"
git push
```

![push with Windows](Screenshot/09-matrix-6.png)

I typed the wrong commit message here. This commit only adds Windows, but I named it "Exclude one pair and add tomllib", which is the message for the next task. So 2 runs in my list have the same name.

![6 jobs](Screenshot/09b-matrix-6.png)

With 6 jobs, GitHub folds the box: **6 jobs completed**. The list on the left shows each job with its machine and version.

**How many jobs now?** 2 machines × 3 versions = **6 jobs**. All 6 passed, and the run took 57 seconds.

| Python | Ubuntu got | Windows got |
|---|---|---|
| `"3.10"` | 3.10.22 | 3.10.11 |
| `"3.11"` | 3.11.18 | 3.11.9 |
| `"3.12"` | 3.12.16 | 3.12.10 |

- `"3.12"` means "any 3.12". Each machine took the newest 3.12 it could get, and for Windows that is an older one.
- 3.11 and 3.12 were already on both machines. 3.10 was not, so `setup-python` downloaded it. On Windows that took 53 seconds, and the other jobs took 5 to 10 seconds.

---

## Task 5: Remove one pair, and break one job

```yaml
    strategy:
      fail-fast: true
      matrix:
        os: [ubuntu-latest, windows-latest]
        python-version: ["3.10", "3.11", "3.12"]
        exclude:
          - os: windows-latest
            python-version: "3.10"
```

`exclude:` takes out one pair. Here it is Python 3.10 on Windows.

I also added a step that fails on purpose, but only on one job:

```yaml
      - name: Read a TOML file
        run: python -c "import tomllib; print('tomllib works')"
```

`tomllib` came in Python 3.11. Python 3.10 doesn't have it. After the exclude, only one job has 3.10: Ubuntu with 3.10.

The last step only waits 30 seconds, like slow tests. Without it, the other jobs finished before the 3.10 job failed, so there was nothing left to stop.

```yaml
      - name: Pretend to run tests
        run: sleep 30
```

`fail-fast: true` is the normal setting. I wrote it in the file so I can see it and change it.

```bash
cp "$D41/workflow/matrix-3.yml" .github/workflows/matrix.yml
git commit -am "Exclude one pair and add tomllib"
git push
```

![push fail-fast true](Screenshot/10-fail-fast-true.png)

`git diff` shows only the new 30 second step. Before this, I pushed the same file without that step. That run had 1 red job, but the other 4 were already done before it failed, so nothing was cancelled.

![fail-fast true](Screenshot/10b-fail-fast-true.png)

The run says **Failure** after 34 seconds. On the left, only `ubuntu-latest, 3.10` has an X. The other 4 have a `!`, which means cancelled.

| Job | Result |
|---|---|
| `ubuntu-latest, 3.10` | **failed** at "Read a TOML file": `ModuleNotFoundError: No module named 'tomllib'` |
| the other 4 | **cancelled** in the middle of the 30 second wait |

GitHub wrote why: `The strategy configuration was canceled because "test.ubuntu-latest_3_10" failed`.

The other 4 jobs had no problem. They were stopped only because one job failed.

Then I changed only `true` to `false`:

```bash
sed -i 's/fail-fast: true/fail-fast: false/' .github/workflows/matrix.yml
git diff
git commit -am "Turn off fail-fast"
git push
```

![fail-fast false](Screenshot/11-fail-fast-false.png)

Same file, one word changed. This time:

| Job | Result |
|---|---|
| `ubuntu-latest, 3.10` | **failed** after 11 seconds, same tomllib error |
| the other 4 | **passed**, in 33 to 35 seconds, because each waited the full 30 |

The run took 41 seconds and is still marked as failed, because one job failed. But now I know the other 4 are fine.

**What does `fail-fast: true` do, and what does `false` do?**

| Setting | When one job fails |
|---|---|
| `fail-fast: true` (the normal one) | GitHub cancels the other jobs that are still running or waiting. It saves time, but I don't learn if the others would pass. |
| `fail-fast: false` | the other jobs keep going, so I see every result. Here 4 passed and 1 failed. |

I'd use `true` when one failure means the change is bad anyway, so GitHub doesn't waste time. I'd use `false` when I want to know which versions work and which don't.

---

## All my runs today

```bash
gh workflow run manual.yml -f environment=staging
sleep 5
gh run list --limit 15
```

![all runs](Screenshot/12-all-runs.png)

- 3 kinds of event in one list: `push`, `pull_request` and `workflow_dispatch`.
- The yellow `*` at the top is the manual run that was still going.
- Only one `X`: the matrix with the tomllib step.
- The 30 second run and the fail-fast run came after this screenshot.

---

## What I learned

- **One file can have more than one trigger.** My nightly check starts by the clock or by a button.
- **A matrix turns 1 job into many.** 2 machines × 3 versions = 6 jobs, and they all run at the same time.
- **Put versions in quotes.** `3.10` without quotes is `3.1`.
- **fail-fast decides what happens to the others.** `true` stops them to save time, `false` lets them finish so I see everything.
