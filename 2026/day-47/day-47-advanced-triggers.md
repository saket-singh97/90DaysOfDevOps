# Day 47 – Advanced Triggers: PR Events, Cron Schedules & Event-Driven Pipelines

Till now my workflows mostly started on `push`. Today I tried the other ways a workflow can start:

- when something happens to a **pull request**
- on a **timer** (cron)
- only when **some files** change
- right after **another workflow** finishes
- when **something outside GitHub** asks for it

**My practice repo:** [github-actions-practice](https://github.com/saket-singh97/github-actions-practice)

**Files I used today** (all go in `.github/workflows/`):

| File | Starts when | What it does |
|---|---|---|
| [pr-lifecycle.yml](workflow/pr-lifecycle.yml) | a PR is opened, updated, reopened or closed | prints what happened, and one extra line if the PR was merged |
| [pr-gate.yml](workflow/pr-gate.yml) | a PR to `main` | 3 checks: file size, branch name, PR description |
| [scheduled-tasks.yml](workflow/scheduled-tasks.yml) | Monday 2:30 AM UTC, every 6 hours, or by hand | says which schedule started it and checks a URL |
| [app-changed.yml](workflow/app-changed.yml) | a push to `main` or `release/*` that touches `web/` | shows what changed |
| [skip-docs.yml](workflow/skip-docs.yml) | a push to `main`, unless only docs changed | shows what changed |
| [tests.yml](workflow/tests.yml) | every push | tests `hello.sh` |
| [deploy-after-tests.yml](workflow/deploy-after-tests.yml) | **Run Tests** finished on `main` | deploys (pretend) only if the tests passed |
| [external-trigger.yml](workflow/external-trigger.yml) | an API call with type `deploy-request` | prints where to deploy |

---

## Setup: copy and push

```bash
cd ~/github-actions-practice
git pull
D47="/mnt/s/Devops Training/90DaysOfDevOps/2026/day-47"
cp "$D47"/workflow/*.yml .github/workflows/
```

- `D47` is a short name for my Day 47 folder. All 8 files go in one folder.

```bash
git add .github
git commit -m "Add Day 47 trigger workflows"
git push
```

![files pushed](Screenshot/01-files-pushed.png)

- `8 files changed, 217 insertions(+)` and `6c2a23f..782aaec main -> main`.
- This push started **Skip docs** and **Run Tests**, and after the tests, **Deploy after tests**.
- **App changed** did not start. Skip docs printed what changed: only the 8 files in `.github/workflows/`, nothing in `web/`.

---

## Task 1: Pull request events

```yaml
on:
  pull_request:
    types: [opened, synchronize, reopened, closed]
```

- `opened`: a new PR. `synchronize`: I pushed a new commit to the PR. `reopened`: a closed PR is open again. `closed`: closed **or** merged.
- Without `types:`, GitHub only uses `opened`, `synchronize` and `reopened`. So `closed` has to be asked for.

```yaml
      - name: What happened to the PR?
        env:
          ACTION: ${{ github.event.action }}
          TITLE: ${{ github.event.pull_request.title }}
          AUTHOR: ${{ github.event.pull_request.user.login }}
          FROM: ${{ github.head_ref }}
          TO: ${{ github.base_ref }}

      - name: Only when the PR is merged
        if: >-
          github.event.action == 'closed' &&
          github.event.pull_request.merged == true
```

- `head_ref` is the PR's own branch. `base_ref` is the branch it wants to go into.
- Anyone can write anything in a PR title. So the title goes in `env:` and the script uses `$TITLE`. I don't paste `${{ }}` straight into `run:`.
- `closed` alone is not enough. A PR can be closed without merging. So I check both.

Make a good PR, from a branch with a good name:

```bash
git switch -c feature/new-heading
sed -i 's/my pipeline</my pipeline, Day 47</' web/index.html
git commit -am "Change the page heading"
git push -u origin feature/new-heading
```

- `sed -i` changes the heading on my page from Day 45, right inside the file.

```bash
gh pr create --title "Change the page heading" --body "Adds Day 47 to the heading."
```

- This fires `opened`.

Push one more commit to the same PR:

```bash
echo '<!-- day 47 -->' >> web/index.html
git commit -am "Add a note to the page"
git push
```

- This fires `synchronize`. Single quotes, so bash doesn't touch the `!` (my Day 45 mistake).

![PR created](Screenshot/02a-pr-created.png)

- `gh pr create` printed the link to PR #3.
- The branch has 2 commits now: `d0c94ae` (heading) and `0a4df59` (note).

Open the PR on GitHub and scroll down to the checks.

![good PR checks](Screenshot/02b-pr-checks-pass.png)

- `PR gate / branch-name-check`, `PR gate / file-size-check` and `PR lifecycle / show` are green.
- The logs said `Good branch name: feature/new-heading`, `web/index.html: 474 bytes` and `The PR has a description`.
- My older workflows are in the list too: If checks, PR check, Run Tests, Smart pipeline. A PR runs every workflow that listens to `pull_request`, and the branch push runs the `push` ones.

Merge it:

```bash
gh pr merge --merge --delete-branch
git pull
```

- `--delete-branch` deletes the branch on GitHub and on my laptop, and puts me back on `main`.

Open **Actions → PR lifecycle**, click the newest run and open the job.

![merged PR log](Screenshot/03-pr-merged-log.png)

- `Event: closed`, `Title: Change the page heading`, `Author: saket-singh97`, `Branch: feature/new-heading -> main`.
- The step "Only when the PR is merged" ran: `PR #3 was merged into main`.
- The merge made commit `8aba921` on `main`.

---

## Task 2: A PR gate

3 jobs run on every PR to `main`. They run side by side, so one failing doesn't stop the others.

| Job | Fails when |
|---|---|
| `file-size-check` | a file added or changed in the PR is bigger than 1 MB |
| `branch-name-check` | the branch doesn't start with `feature/`, `fix/` or `docs/` |
| `pr-body-check` | never. It only gives a warning when the description is empty |

```yaml
          for f in $(git diff --name-only --diff-filter=AM "$BASE" HEAD); do
            size=$(stat -c %s "$f")
            if [ "$size" -gt 1048576 ]; then
              echo "::error file=$f::$f is bigger than 1 MB"
```

- `git diff --name-only` lists the files the PR changed. `--diff-filter=AM` keeps only **A**dded and **M**odified files, because a deleted file has no size.
- `fetch-depth: 0` in checkout gets the full history. Without it, `git diff` can't find `main` to compare with.
- 1 MB = 1048576 bytes. `::error::` and `::warning::` are special lines. GitHub shows them as red and yellow notes on the run.

Now a bad PR: bad branch name, a 2 MB file, and no description:

```bash
git switch -c quick-test
head -c 2000000 /dev/urandom > big.bin
git add big.bin
git commit -m "Add a big file"
git push -u origin quick-test
```

- `head -c 2000000 /dev/urandom` makes a file of 2 MB of random bytes.

```bash
gh pr create --title "Big file test" --body ""
```

![bad PR checks](Screenshot/04-pr-gate-fail.png)

- PR #4: `2 failing, 1 skipped, 11 successful checks`.
- `branch-name-check` failed with `Bad branch name: quick-test`.
- `file-size-check` failed too.
- `pr-body-check` passed, but left a yellow note: `This PR has no description`. A warning, not a fail, like I wanted.
- The **Merge pull request** button is still there. A red check doesn't block a merge by itself. For that, `main` needs a rule that makes these checks required.

Click **file-size-check** in that list.

![file size log](Screenshot/05-file-size-log.png)

- `big.bin: 2000000 bytes`, then `Error: big.bin is bigger than 1 MB` and `Process completed with exit code 1`.
- My `::error::` line became a red `Error:` line in the log, and a note under **Annotations** at the top.

I don't want this PR. Close it, open it again, and close it for good:

```bash
gh pr close quick-test
gh pr reopen quick-test
gh pr close quick-test --delete-branch
```

- The middle line fires `reopened`. Now I have seen all 4 types.

Open **Actions → PR lifecycle** and click the newest **Big file test** run.

![PR closed, not merged](Screenshot/06-pr-closed-log.png)

- `Event: closed`, `Branch: quick-test -> main`.
- "Only when the PR is merged" is grey, so it was skipped. The PR was closed, not merged, so my `if:` said no.
- PR lifecycle ran 7 times today, one run for each event:

| Run | PR | Event |
|---|---|---|
| 1 | #3 | `opened` |
| 2 | #3 | `synchronize` |
| 3 | #3 | `closed` (merged) |
| 4 | #4 | `opened` |
| 5 | #4 | `closed` |
| 6 | #4 | `reopened` |
| 7 | #4 | `closed` |

- `reopened` also started **PR gate** again, because it is one of its default types. It failed again, same as before.

---

## Task 3: Scheduled workflows

```yaml
on:
  schedule:
    - cron: "30 2 * * 1"  # every Monday, 2:30 AM UTC (8:00 AM IST)
    - cron: "0 */6 * * *"  # every 6 hours
  workflow_dispatch:
```

- The 5 parts of cron are: minute, hour, day of month, month, day of week.
- `*/6` in the hour part means every 6th hour: 00:00, 06:00, 12:00 and 18:00 UTC.
- `${{ github.event.schedule }}` tells me which of the 2 lines started the run. In a run started by hand it is empty, so my script prints `none, started by hand`.
- `workflow_dispatch` is there so I can test it now, without waiting for Monday.

**Cron answers:**

| When | Cron | Why |
|---|---|---|
| every weekday, 9 AM IST | `30 3 * * 1-5` | cron runs in UTC. IST is UTC + 5:30, so 9:00 IST is 3:30 UTC. `1-5` is Monday to Friday |
| first day of every month, midnight | `0 0 1 * *` | minute 0, hour 0, day 1, every month (midnight UTC) |

**Why a scheduled run can be late or skipped:**

- Many workflows start at the top of every hour, so GitHub gets busy then. A run can start late, and if it is busy enough, it can be dropped.
- In a public repo, scheduled workflows turn off by themselves after 60 days with no activity in the repo.
- Schedules only run from the default branch (`main` for me).

Run it by hand:

```bash
gh workflow run scheduled-tasks.yml
```

![schedule by hand](Screenshot/07-schedule-manual.png)

- `Schedule: none, started by hand`. I started it from my terminal, so `github.event.schedule` was empty.
- `Status code: 200`. The page is up, so the health check passed.

- The workflow is on `main` now, so it also runs by itself at 00:00, 06:00, 12:00 and 18:00 UTC (5:30, 11:30, 17:30 and 23:30 IST), maybe a bit late. I only tested it by hand today.

---

## Task 4: Path and branch filters

```yaml
# app-changed.yml
on:
  push:
    branches: [main, "release/*"]
    paths:
      - "web/**"
```

```yaml
# skip-docs.yml
on:
  push:
    branches: [main]
    paths-ignore:
      - "**.md"
      - "docs/**"
```

- My app lives in `web/` (the page from Day 45), not in `src/` or `app/`. So I filter on `web/**`.
- `**` matches any folders inside. `web/**` is everything under `web/`.
- I used `"**.md"`, not `"*.md"`. One `*` stops at a `/`, so `"*.md"` only matches `.md` files in the top folder.
- `branches` and `paths` work together: it has to be the right branch **and** the right files.

So far:

- The setup push only changed `.github/workflows/`. **Skip docs** ran. **App changed** did not.
- The merge in Task 1 changed `web/index.html` on `main`. Both ran.

Now push a docs-only change:

```bash
git switch main
echo "Day 47: a docs only change" >> README.md
git commit -am "Docs only change"
git push
```

Open **Actions → App changed** and click its run.

![app changed log](Screenshot/09-app-changed-log.png)

- The run is for `Merge pull request #3 from saket-singh97/feature/new-heading`. That merge was the only push that touched `web/`.
- `What changed?` printed `web/index.html`.
- **App changed** has only this 1 run today. The setup push and the docs push didn't start it.

Open **Actions → Skip docs** and click its first run.

![skip docs log](Screenshot/10-skip-docs-log.png)

- This is the run from my setup push. `What changed?` lists only files in `.github/workflows/`. None of them is a `.md` file, so the workflow ran.
- **Skip docs** has only 2 runs today: this one and the merge of PR #3. My `Docs only change` push (`1397789`) has no run. That is `paths-ignore` at work.

**`paths` or `paths-ignore`?**

- `paths` when the workflow is about **one part** of the repo. Build the app only when app files change.
- `paths-ignore` when the workflow is about **everything except a few files**. Run all checks, but not for a typo fix in the README.
- GitHub doesn't let me use both on the same event. If I need both, I can use `paths` with a `!` line to leave some files out.

---

## Task 5: `workflow_run`, one workflow after another

```yaml
on:
  workflow_run:
    workflows: ["Run Tests"]
    types: [completed]
    branches: [main]

jobs:
  deploy:
    if: github.event.workflow_run.conclusion == 'success'
  stop:
    if: github.event.workflow_run.conclusion != 'success'
```

- `workflows:` takes the **name** inside the file (`name: Run Tests`), not the file name `tests.yml`.
- `completed` means finished, pass or fail. That's why I check `conclusion` myself.
- `branches: [main]` means only test runs on `main` lead to a deploy. My feature branch pushes ran the tests, but nothing deployed.
- The commit that was tested is in `github.event.workflow_run.head_sha`. In a `workflow_run` run, `github.sha` is just the newest commit on `main`, which might be a different one.

Open **Actions → Deploy after tests** and click the newest run.

![deploy after tests](Screenshot/11-deploy-after-tests.png)

- `deploy` is green and `stop` is grey (skipped), because the tests passed.
- `Run Tests passed for commit 1397789` and `Deploying 1397789 (pretend)`. `1397789` is my docs-only commit, the last one Run Tests tested on `main`.
- This is run #3. **Deploy after tests** ran 3 times, once after each test run on `main`: the setup push, the merge and the docs push. Run Tests also ran on my 2 feature branches, but no deploy came after those.

**`workflow_run` vs `workflow_call`:**

| | `workflow_call` (Day 46) | `workflow_run` (today) |
|---|---|---|
| How it starts | another workflow calls it, like a function | it starts by itself when another workflow **finishes** |
| Same run? | yes, its jobs show up inside the caller's run | no, it is a new run of its own |
| Can it get inputs and secrets? | yes, the caller passes them | no inputs. It can read the other run's result, like `conclusion` |
| Good for | sharing the same steps | "do B after A": deploy after tests, notify after a build |

---

## Task 6: `repository_dispatch`, a trigger from outside

```yaml
on:
  repository_dispatch:
    types: [deploy-request]
```

- Anything that can call the GitHub API can start this workflow: a script, a bot, another tool.
- It needs a token that can write to the repo. My `gh` login already has the `repo` scope.
- `client_payload` is extra data I send with the call. The workflow reads it as `github.event.client_payload.environment`.

First, the command from the task:

```bash
gh api repos/{owner}/{repo}/dispatches -f event_type=deploy-request -f client_payload='{"environment":"production"}'
```

- `{owner}/{repo}` is filled in by `gh` from the repo I'm standing in.

![task command](Screenshot/12-dispatch-try.png)

- `HTTP 422`: `For 'properties/client_payload', "{\"environment\":\"production\"}" is not an object.`
- `-f` sends the value as text. So GitHub got a piece of text that looks like JSON, not a real object. No run started.

Then with `client_payload[environment]=` instead:

```bash
gh api repos/{owner}/{repo}/dispatches -f event_type=deploy-request -f 'client_payload[environment]=production'
```

- `key[subkey]=value` is how `gh api` builds a nested value: `{"client_payload": {"environment": "production"}}`.

Open **Actions → External trigger** and click the run.

![external trigger log](Screenshot/13-external-trigger.png)

- `gh api` printed nothing this time. For this API, an empty answer (HTTP 204) means it worked.
- The run is called `deploy-request #1`. For this trigger, GitHub names the run after the event type.
- `Event type: deploy-request` and `Deploy to:  production`. My payload got through.

**When would an outside system start a pipeline?**

- A Slack bot: someone types `/deploy production`, the bot calls this API.
- A monitoring tool sees the site is down and starts a restart or rollback.
- Another repo finishes building a library and asks this repo to run its tests against it.
- Someone publishes a new post in a CMS, and the site gets rebuilt.

---

## What I learned

- `types:` picks which PR moments start a workflow. `closed` is not in the default list, so I had to ask for it.
- Closed is not the same as merged. I check `github.event.pull_request.merged == true` too.
- A red check doesn't stop the merge button by itself. A branch rule has to make the check required.
- Cron runs in UTC. 9 AM IST is `30 3` in cron.
- When `paths` or `paths-ignore` skips a workflow, there is no run at all. It's not a grey skipped run, it just isn't there.
- `workflow_run` needs the workflow's **name**, and `workflow_run.head_sha` tells me which commit was tested.
- `gh api -f` sends text. For a nested value I need `key[subkey]=value`, or I get a 422.
- In YAML, a one-line `run:` with `: ` or ` #` in it breaks. `: ` looks like a new key, and ` #` starts a comment. I hit both while writing these files, and `run: |` fixed them.
