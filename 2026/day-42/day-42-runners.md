# Day 42 – Runners: GitHub-Hosted & Self-Hosted

Every job needs a machine to run on. That machine is called a **runner**.

Till now GitHub gave me the machine. Today I also connected my own laptop to GitHub and made a job run on it.

**My practice repo:** [github-actions-practice](https://github.com/saket-singh97/github-actions-practice)

**Files I used today:**

| File | Runs on | What it does |
|---|---|---|
| [hosted.yml](workflow/hosted.yml) | Ubuntu, Windows and macOS (GitHub's machines) | prints the OS, machine name and user, and the tool versions |
| [self-hosted.yml](workflow/self-hosted.yml) | my laptop (WSL Ubuntu) | prints where it is and leaves a file on my laptop |
| [self-hosted-label.yml](workflow/self-hosted-label.yml) | my laptop, picked by its label | the same job, but it asks for the `wsl-ubuntu` label |

All three are started with a button (`workflow_dispatch`), so a push does not start them.

---

## Before I started

My older `hello.yml` and `matrix.yml` start on every push. I did not want them running each time I pushed today, so I turned them off.

```bash
cd ~/github-actions-practice
git pull
gh workflow disable hello.yml
gh workflow disable matrix.yml
gh workflow list --all
```

![old workflows off](Screenshot/00-old-workflows-off.png)

- `My first pipeline` (hello.yml) and `Python matrix` (matrix.yml) now show `disabled_manually`.
- The other 3 stay `active`. They don't start on a push anyway.
- Disable only switches a workflow off. The file is still in the repo, and `gh workflow enable` turns it back on.
- The same screenshot also has the push of `hosted.yml` (commit `f4748ca`).

---

## Task 1: GitHub-hosted runners

A **GitHub-hosted runner** is a fresh virtual machine that GitHub starts for my job. When the job ends, GitHub deletes it. The next job gets a new clean machine.

**Who manages it?** GitHub. They set up the machine, install the tools and keep it updated. I only choose the OS with `runs-on:`.

```yaml
---
name: Hosted runners

on:
  workflow_dispatch:

jobs:
  linux:
    runs-on: ubuntu-latest
    steps:
      - name: Who am I?
        run: |
          echo "OS: ${{ runner.os }} (${{ runner.arch }})"
          echo "Machine name: $(hostname)"
          echo "User: $(whoami)"

      - name: Tools that come ready
        run: |
          docker --version
          python3 --version
          node --version
          git --version

  windows:
    runs-on: windows-latest
    steps:
      - name: Who am I?
        shell: bash
        run: |
          echo "OS: ${{ runner.os }} (${{ runner.arch }})"
          echo "Machine name: $(hostname)"
          echo "User: $(whoami)"

  mac:
    runs-on: macos-latest
    steps:
      - name: Who am I?
        run: |
          echo "OS: ${{ runner.os }} (${{ runner.arch }})"
          echo "Machine name: $(hostname)"
          echo "User: $(whoami)"
```

- 3 jobs, and none of them waits for another, so all 3 start at the same time.
- On Windows the default shell is PowerShell. I wrote `shell: bash` so the same 3 lines work there too.
- `runner.os` and `runner.arch` are filled in by GitHub before the step runs.

```bash
D42="/mnt/s/Devops Training/90DaysOfDevOps/2026/day-42"
cp "$D42/workflow/hosted.yml" .github/workflows/
git add .github/workflows/hosted.yml
git commit -m "Add hosted runners workflow"
git push
```

```bash
gh workflow run hosted.yml
sleep 5
RUN=$(gh run list --workflow hosted.yml --limit 1 --json databaseId --jq '.[0].databaseId')
gh run watch "$RUN"
```

![run started](Screenshot/01a-run-hosted.png)

- `gh run watch` said `has already completed with 'success'`. The whole run took 11 seconds, so it was over before the watch began.

![3 jobs at the same time](Screenshot/01b-hosted-3-jobs.png)

- All 3 jobs green, total 11s.
- From the API: all 3 jobs were created at the same second (05:07:23 UTC). Mac and Windows started at 05:07:26, Linux at 05:07:29. Nobody waited for anybody.
- Each job took only a few seconds: Windows 2s, Linux 3s, Mac 4s.

```bash
gh run view "$RUN" --log | grep -E "OS:|Machine name:|User:" | grep -v echo
```

![who am I on each machine](Screenshot/02-who-am-i-and-tools.png)

| Job | OS | Machine name | User |
|---|---|---|---|
| linux | Linux (X64) | `runnervmee2he` | `runner` |
| windows | Windows (X64) | `runnervm8z2it` | `runneradmin` |
| mac | macOS (ARM64) | `sat12-bq150-...local` (a very long name) | `runner` |

- 3 different machines, each with a random name. The next run gets new machines with new names.
- The Mac is ARM64 (Apple chip). Linux and Windows are X64.
- On Windows the user is `runneradmin`, on the other two it is `runner`.
- I put Task 2's commands in the same terminal, so the bottom half of this screenshot is Task 2.

---

## Task 2: What comes pre-installed

```bash
gh run view "$RUN" --log | grep -E "Docker version|Python 3\.|Z v[0-9]|git version"
gh run view "$RUN" --log | grep -E "Image:|Included Software"
```

These are the bottom 2 commands in the [Task 1 screenshot](Screenshot/02-who-am-i-and-tools.png).

| Tool | Version on `ubuntu-latest` |
|---|---|
| Docker | 29.4.2 |
| Python | 3.14.4 |
| Node | v24.24.0 |
| Git | 2.56.1 |

| Job | Image GitHub gave me |
|---|---|
| linux | `ubuntu-26.04` |
| mac | `macos-26-arm64` |
| windows | `windows-2025-vs2026` |

- I installed nothing. All 4 tools were already there.
- `ubuntu-latest` is Ubuntu 26.04 right now. "latest" moves when GitHub moves it.
- The `Included Software` line gives a link to the full list for that exact image.

**The full list:** GitHub keeps the list of everything on each machine in the [runner-images](https://github.com/actions/runner-images) repo. The `Included Software` link in the log opens the list for the exact machine my job got.

**Why does it matter?**

- Every job starts on a new empty machine. If nothing came installed, every run would spend minutes installing Docker, Python and Node again.
- Every run gets the same versions, so a run does not break because a tool changed in the middle.

---

## Task 3: My own runner (self-hosted)

A **self-hosted runner** is my own machine connected to GitHub. A small program (the runner app) runs on it. It keeps asking GitHub "any job for me?" and runs the job when one comes.

The runner calls GitHub, GitHub does not call my laptop. So I did not open any port on my laptop.

I used my laptop: WSL Ubuntu 22.04.

### Safety first

**My practice repo is public. That is a risk with a self-hosted runner.** Anyone can open a pull request on a public repo. A PR can change a workflow to `runs-on: self-hosted`, and then a stranger's code would run on my laptop.

So I did two things:

1. I changed the repo setting so GitHub asks me before running workflows for **any** outside contributor's PR (it was only first-time contributors before).
2. I removed the runner when I finished today (last section).

```bash
R=repos/saket-singh97/github-actions-practice
gh api $R/actions/permissions/fork-pr-contributor-approval
gh api -X PUT $R/actions/permissions/fork-pr-contributor-approval -f approval_policy=all_external_contributors
gh api $R/actions/permissions/fork-pr-contributor-approval
```

![safety setting](Screenshot/04-safety-setting.png)

- Before: `first_time_contributors`. Only people opening their first PR needed my approval.
- After: `all_external_contributors`. Anyone outside my repo needs my approval before their PR runs any workflow.
- The `PUT` printed nothing. That is normal, it means it worked.
- I kept this setting on after the day.

### Download the runner

The steps are on GitHub at repo **Settings → Actions → Runners → New self-hosted runner → Linux**. I followed the same steps in my terminal.

```bash
mkdir ~/actions-runner && cd ~/actions-runner
curl -o runner.tar.gz -L https://github.com/actions/runner/releases/download/v2.339.1/actions-runner-linux-x64-2.339.1.tar.gz
echo "54f810059f43463d2caf9d57fec2fc04fab8f57fd207c6d77be57ff7f07ba11f  runner.tar.gz" | sha256sum -c
tar xzf runner.tar.gz
ls
```

- The `sha256sum -c` line checks that the file I got is the same file GitHub published. `OK` means it matches.

![runner downloaded](Screenshot/05-runner-download.png)

- The download was 136 MB and took 5 seconds.
- `runner.tar.gz: OK`, so the file matches what GitHub published.
- After `tar`, the folder has `config.sh` (to connect) and `run.sh` (to start).

### Connect it to my repo

To connect, the runner needs a one-time token. The Settings page shows one, but I got it with `gh` into a variable, so it never shows on my screen.

```bash
TOKEN=$(gh api -X POST $R/actions/runners/registration-token --jq .token)
./config.sh --url https://github.com/saket-singh97/github-actions-practice --token "$TOKEN" --name my-laptop --unattended
unset TOKEN
```

- `--name my-laptop` is the name I see on GitHub.
- `--unattended` means "don't ask me questions, use the defaults".

![runner connected](Screenshot/06-runner-config.png)

- `Connected to GitHub`, `Runner successfully added`, `Settings Saved.`
- The token is never printed. The screen only shows `"$TOKEN"`, the name of the variable.
- `unset TOKEN` removed it from the terminal after use.

### Start it

In a second terminal:

```bash
cd ~/actions-runner
./run.sh
```

![runner listening](Screenshot/07-runner-listening.png)

- `Current runner version: '2.339.1'` and `Listening for Jobs`. Now it waits for work.

`./run.sh` runs only while this terminal is open. To keep it running after I close the terminal or restart, the runner has `sudo ./svc.sh install` and `sudo ./svc.sh start`. I did not need that today.

![runner idle on GitHub](Screenshot/08-runner-idle.png)

- `my-laptop` shows **Idle**: online and waiting for a job.
- The task said a green dot. On my screen the dot was blue, but the word is Idle. An offline runner shows **Offline** instead.
- It got 3 labels by itself: `self-hosted`, `Linux`, `X64`.

---

## Task 4: Run a job on my laptop

```yaml
---
name: Self-hosted runner

on:
  workflow_dispatch:

jobs:
  laptop:
    runs-on: self-hosted
    steps:
      - name: Where am I?
        run: |
          echo "Machine name: $(hostname)"
          echo "User: $(whoami)"
          echo "Folder: $(pwd)"

      - name: Leave a file on my laptop
        run: |
          echo "Run ${{ github.run_number }} at $(date)" >> ~/from-github.txt
          cat ~/from-github.txt
```

- `>>` adds a line at the end of the file. It does not replace the file.

```bash
cd ~/github-actions-practice
cp "$D42/workflow/self-hosted.yml" .github/workflows/
git add .github/workflows/self-hosted.yml
git commit -m "Run a job on my own laptop"
git push
sleep 5
gh workflow run self-hosted.yml
```

![job running on my laptop](Screenshot/09-job-on-laptop.png)

- Left: I pushed (commit `c10ad21`) and clicked the button with `gh workflow run`.
- Right: the runner terminal on my laptop. `Running job: laptop` at 05:15:05, then `Job laptop completed with result: Succeeded` at 05:15:17.
- The job ran on my laptop, not on a GitHub machine.

```bash
sleep 10
RUN=$(gh run list --workflow self-hosted.yml --limit 1 --json databaseId --jq '.[0].databaseId')
gh run view "$RUN" --log | grep -E "Runner name:|Machine name:|User:|Folder:|Run [0-9]+ at" | grep -v echo
```

![self-hosted log](Screenshot/10-self-hosted-log.png)

- `Runner name: 'my-laptop'` and `Machine name: DESKTOP-8UNJ8GE`. That is my own laptop's name.
- `User: rax-linux`. That is my own WSL user, so the job can do anything my user can do.
- `Folder: /home/rax-linux/actions-runner/_work/github-actions-practice/github-actions-practice`. Every job works inside `_work`.
- The date says `IST`. My laptop is set to India time. GitHub's machines use UTC.

### Is the file really on my laptop?

```bash
cat ~/from-github.txt
ls ~/actions-runner/_work/
gh workflow run self-hosted.yml
sleep 20
cat ~/from-github.txt
```

![file on my laptop](Screenshot/11-file-on-laptop.png)

- The file was there on my laptop: `Run 1 at Tue Dec 22 10:45:07 IST 2026`.
- `_work` has a `github-actions-practice` folder plus a few folders the runner made (`_temp`, `_tool`, `_PipelineMapping`).
- After the second run the file has 2 lines. **Files stay on a self-hosted runner.** On a GitHub machine, the file would be gone with the machine.

---

## Task 5: Labels

A **label** is a tag on a runner. `runs-on` can ask for labels, and GitHub sends the job only to a runner that has **all** of them.

My runner got 3 labels by itself: `self-hosted`, `Linux`, `X64`. I wanted my own label, `wsl-ubuntu`.

I changed the workflow first, before the runner had the label:

```yaml
    runs-on: [self-hosted, wsl-ubuntu]
```

```bash
cp "$D42/workflow/self-hosted-label.yml" .github/workflows/self-hosted.yml
git commit -am "Run only on the wsl-ubuntu label"
git push
sleep 5
gh workflow run self-hosted.yml
sleep 10
gh run list --workflow self-hosted.yml --limit 3
```

![waiting for a runner](Screenshot/12-waiting-for-runner.png)

- Run #3 (commit `533680f`) stayed **Queued** with a yellow dot.
- My runner was online, but it did not have the `wsl-ubuntu` label. So GitHub had no runner to send the job to.
- It does not fail right away. It waits for a runner with all the labels.

Then I added the label to my runner:

```bash
ID=$(gh api $R/actions/runners --jq '.runners[0].id')
gh api -X POST $R/actions/runners/$ID/labels -f "labels[]=wsl-ubuntu" --jq '.labels[].name'
sleep 15
gh run list --workflow self-hosted.yml --limit 3
```

![label added](Screenshot/13-label-added.png)

- The runner's labels are now `self-hosted`, `Linux`, `X64`, `wsl-ubuntu`.
- The stuck run picked up and passed. It shows `1m27s`, while the other two took 18–19s.
- From the API: the job was created at 05:18:51 and started at 05:20:03. It waited 72 seconds for the label.
- The file on my laptop now has a third line: `Run 3 at Tue Dec 22 10:50:06 IST 2026`.

![runner with my label](Screenshot/14-runner-labels.png)

- `wsl-ubuntu` now sits next to the 3 labels it had before.

**Why labels help:** with one runner it does not matter. With many runners (a GPU machine, an ARM machine, a server inside the office network), labels decide which job goes to which machine.

---

## Task 6: GitHub-hosted vs self-hosted

| | GitHub-hosted | Self-hosted |
|---|---|---|
| Who manages it? | GitHub | Me: OS updates, tools, keeping it switched on |
| Cost | Free on public repos. Private repos get some free minutes each month, then you pay per minute | I pay for the machine (my laptop's power, or the cloud VM bill) |
| Pre-installed tools | A lot: Docker, Python, Node, Git and many more | Only what I install myself |
| Good for | Normal CI jobs and open source projects | Jobs that need my own network (like a private database), special hardware (like a GPU), or a fixed setup |
| Security concern | A fresh machine for every job, deleted after. A stranger's PR can't touch my machine | The job runs on my own machine and its files stay there. Never let strangers' PRs run on it |

---

## Removing the runner

In the `./run.sh` terminal I pressed `Ctrl+C` to stop it. Then:

```bash
cd ~/actions-runner
./config.sh remove --token "$(gh api -X POST $R/actions/runners/remove-token --jq .token)"
gh api $R/actions/runners --jq .total_count
```

![runner removed](Screenshot/15-runner-removed.png)

- `Runner removed successfully`. It also deleted `.credentials` and `.runner`, the files that linked my laptop to the repo.
- `total_count` is `0`. My repo has no self-hosted runner now.
- The `~/actions-runner` folder is still on my laptop. It is not connected to anything. `rm -rf ~/actions-runner` deletes it.

---

## What I learned

- **A runner is just the machine that runs the job.** `runs-on` picks it.
- **GitHub's machines are new every time.** Random names, tools ready, deleted after the job.
- **My own runner keeps everything.** The file from run 1 was still there in run 2 and run 3.
- **A job waits if no runner matches.** Run #3 sat in Queued for 72 seconds till I added the label.
- **Self-hosted on a public repo is risky.** I set approval for all outside PRs and removed the runner when I was done.
