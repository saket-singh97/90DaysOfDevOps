# Day 40 – My First GitHub Actions Workflow

Yesterday I only read about pipelines. Today I made my own.

GitHub Actions is the CI/CD tool inside GitHub. I put a YAML file in my repo, and GitHub runs it on its own machine every time I push. That file is called a **workflow**.

**My practice repo:** [github-actions-practice](https://github.com/saket-singh97/github-actions-practice)

**Files I used today:**

| File | What's in it |
|---|---|
| [first.yml](workflow/first.yml) | my first pipeline, 2 steps |
| [more-steps.yml](workflow/more-steps.yml) | the same pipeline with 8 steps |
| [hello.sh](workflow/hello.sh) | the small script from Day 39, it prints my name in capital letters |

In the practice repo, the pipeline file is always `.github/workflows/hello.yml`.

---

## Task 1: Set up

```bash
cd ~
gh repo create github-actions-practice --public --add-readme --clone
cd github-actions-practice
git config user.email "$(gh api user --jq '"\(.id)+\(.login)@users.noreply.github.com"')"
mkdir -p .github/workflows
ls -a
```

The `git config` line makes git use GitHub's private email for this repo. The repo is public, so I don't want my real email in the commits.

![setup](Screenshot/01-setup.png)

One command made the repo on GitHub and also copied it to my laptop. `.github` starts with a dot, so it's a hidden folder. Plain `ls` doesn't show it, `ls -a` does.

The folder name must be exactly `.github/workflows/`. GitHub looks for pipelines only there.

---

## Task 2: My first pipeline

```yaml
---
name: My first pipeline

on: push

jobs:
  greet:
    runs-on: ubuntu-latest
    steps:
      - name: Get my code
        uses: actions/checkout@v7

      - name: Say hello
        run: echo "Hello from GitHub Actions!"
```

```bash
D40="/mnt/s/Devops Training/90DaysOfDevOps/2026/day-40"
cp "$D40/workflow/first.yml" .github/workflows/hello.yml
yamllint .github/workflows/hello.yml
git add .
git commit -m "Add my first pipeline"
git push
```

![first push](Screenshot/02-first-push.png)

- I typed `git add.` without the space and got `'add.' is not a git command`. The right one is `git add .`
- `yamllint` gave a warning about `on:`. Old YAML reads the word `on` as `true`, the same way `no` became `False` on Day 38. GitHub reads it correctly, so I can leave it.

I didn't run any command to start the pipeline. The push started it.

Then I opened the **Actions** tab on GitHub:

![first green run](Screenshot/03-first-green.png)

It passed. The full run took 11 seconds, and my job took 4 of them. The rest was mostly waiting for a machine.

I wrote 2 steps, but GitHub shows 5. It adds its own: `Set up job` at the start, and `Post Get my code` and `Complete job` at the end to clean up.

My GitHub theme shows blue for pass and orange for fail. In the normal theme they are green and red.

---

## Task 3: What each word means

| Word | What it does |
|---|---|
| `on:` | when to start. `on: push` means every push, on any branch |
| `jobs:` | the list of jobs. I have one, and I named it `greet` |
| `runs-on:` | which machine to use. `ubuntu-latest` is a Linux machine from GitHub |
| `steps:` | the things to do, one after another, from top to bottom |
| `uses:` | run something that another person already made. `actions/checkout` copies my repo to the machine |
| `run:` | run a command, the same way I type it in my terminal |
| `name:` | the title I see on GitHub. It's only for people to read |

The easy way to remember the last ones: **`uses` is ready-made, `run` is my own command.**

Why is `checkout` needed? The machine is new every time. It has tools like git and bash, but without this step it does not have my files.

---

## Task 4: More steps

I added 6 more steps:

| Step | Command | What it shows |
|---|---|---|
| What time is it there? | `date` | the clock of GitHub's machine |
| Which branch did I push? | `echo "Branch is ${{ github.ref_name }}"` | GitHub fills in the branch name |
| Show my files | `ls -a` | checkout really copied my repo |
| What machine is this? | `${{ runner.os }}` and `/etc/os-release` | the system and its version |
| Run my script | `bash hello.sh` | my own file runs on their machine |
| Last step | `echo` | runs only if every step above passed |

`${{ }}` is a blank that GitHub fills in before it runs the command.

```bash
cp "$D40/workflow/more-steps.yml" .github/workflows/hello.yml
cp "$D40/workflow/hello.sh" .
git add .
git commit -m "Add more steps"
git push
```

![push more steps](Screenshot/04-more-steps.png)

![more steps](Screenshot/04b-more-steps.png)

All 8 steps passed in 13 seconds. I opened 2 of them in the screenshot. This is what the 6 new steps printed:

| Step | Output |
|---|---|
| What time is it there? | `Sat Dec 19 07:07:59 UTC 2026` |
| Which branch did I push? | `Branch is main` |
| Show my files | `.git  .github  README.md  hello.sh` |
| What machine is this? | `System is Linux`, `Ubuntu 26.04.1 LTS` |
| Run my script | `Hello SAKET` |
| Last step | `I run only if every step above passed` |

- The time is in UTC. In India it was 12:37 PM, which is 5 hours 30 minutes ahead.
- My laptop has Ubuntu 22.04, but GitHub's machine has 26.04. `ubuntu-latest` changes when a new version comes. If I need the same version every time, I can write `ubuntu-24.04`.

---

## Task 5: Break it on purpose

I changed one word. The script needs `bash`, and I told the pipeline to use `sh`. This is the same mistake that broke it on Alpine on Day 39.

```bash
sed -i 's/run: bash hello.sh/run: sh hello.sh/' .github/workflows/hello.yml
git diff
git commit -am "Break it on purpose"
git push
```

![red run](Screenshot/05-red-run.png)

The run failed with `Process completed with exit code 2`.

Every command gives a number when it ends. `0` means it worked, and any other number means it failed. GitHub looks at this number to decide pass or fail.

I can read the error in the terminal too:

```bash
gh run view --log-failed
```

![red log](Screenshot/06-red-log.png)

`--log-failed` shows only the step that failed, so I don't have to read everything. The useful line is this one:

```
hello.sh: 4: Bad substitution
```

It gives me the file, the line number and the problem. Line 4 has `${name^^}`, and `sh` doesn't understand it.

Then I put the word back:

```bash
sed -i 's/run: sh hello.sh/run: bash hello.sh/' .github/workflows/hello.yml
git commit -am "Fix the pipeline"
git push
gh run list
```

![all runs](Screenshot/07-all-runs.png)

4 pushes, 4 runs. Only "Break it on purpose" has an `X`. The small boxes are ticks that my terminal font can't draw.

**What does a failed pipeline look like?**

The run and the job both get an X. Inside the job, the steps were like this:

| Step | Result |
|---|---|
| first 6 steps | passed |
| Run my script | **failed** |
| Last step | skipped |

GitHub stops at the first failed step and skips the rest. In a real pipeline the last step could be the deploy, so broken code never goes out.

**How do I read the error?**

1. Open the run that has an X, then open the job.
2. Open the step that has an X.
3. `exit code 2` only says that it failed. The real reason is usually 1 or 2 lines above it.

---

## What I learned

- **A pipeline is just a YAML file in the right folder.** Mine has 14 lines, and every push runs it.
- **The machine is new every time.** My files are not on it, so `checkout` comes first.
- **One wrong word is enough to fail it.** I changed `bash` to `sh`. GitHub showed me the file and the line in 13 seconds.
