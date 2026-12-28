# Day 44 – Secrets, Artifacts & Running Real Tests in CI

Till now my pipelines only printed text. Today they did real work: they used a password without showing it, saved files after the machine was gone, and ran a script I wrote on Day 20.

**My practice repo:** [github-actions-practice](https://github.com/saket-singh97/github-actions-practice)

**Files I used today:**

| File | Starts on | What it shows |
|---|---|---|
| [secret-check.yml](workflow/secret-check.yml) | a button | read a secret without printing it |
| [docker-login.yml](workflow/docker-login.yml) | a button | log in to Docker Hub with 2 secrets |
| [log-test.yml](workflow/log-test.yml) | a push that changes my log script | run my Day 20 script, check its numbers, save the report |
| [pass-file.yml](workflow/pass-file.yml) | a button | job 1 makes a file, job 2 uses it |
| [cache-pip.yml](workflow/cache-pip.yml) | a button | keep pip downloads for the next run |

**Scripts from earlier days** (they go in the root of the practice repo):

| File | From | What it does |
|---|---|---|
| [log_analyzer.sh](scripts/log_analyzer.sh) | [Day 20](../day-20/log_analyzer.sh) | counts errors in a log file and writes a report |
| [sample.log](scripts/sample.log) | new | a small log for my book-shelf app with known numbers: 4 errors, 1 critical line |
| [show.py](scripts/show.py) | [Day 38](../day-38/show.py) | prints every value in a YAML file with its type |
| [surprises.yaml](scripts/surprises.yaml) | [Day 38](../day-38/surprises.yaml) | the YAML values that surprised me on Day 38 |
| [requirements.txt](scripts/requirements.txt) | new | the one package `show.py` needs: `pyyaml==6.0.5` |

---

## Setup: copy everything once

```bash
cd ~/github-actions-practice
git pull
D44="/mnt/s/Devops Training/90DaysOfDevOps/2026/day-44"
```

- `D44` is a short name for my Day 44 folder. It is gone when I close the terminal, so I set it again in a new one.

```bash
cp "$D44"/workflow/*.yml .github/workflows/
cp "$D44"/scripts/* .
git add .
git commit -m "Add Day 44 workflows and scripts"
git push
```

![files pushed](Screenshot/01-files-pushed.png)

- Commit `d9ad3cd`: 10 files, 256 lines. Pushed `5e3c812..d9ad3cd` to `main`.
- Every file shows `mode 100755`, which means "can be run". They came from my Windows drive, where WSL sees every file that way. It does no harm.
- This push started 3 workflows: my new **Test my log script** (run #1, green), plus Day 43's **Smart pipeline** and **If checks**, which run on every push.

---

## Task 1: My first secret

A secret is a value GitHub keeps locked: a password, a token, a key. A workflow can use it, but nobody can read it back, not even me.

I made the secrets from the terminal. `gh secret set` asks for the value and hides what I type.

**Before this block:** a Docker Hub token. On hub.docker.com: my picture → **Account settings** → **Personal access tokens** → **Generate new token**. Name `github-actions-practice`, access **Read & Write** (Day 45 pushes images). Docker shows the token only once, so I copy it straight away. No screenshot of this page.

```bash
gh secret set MY_SECRET_MESSAGE
gh secret set DOCKER_USERNAME
gh secret set DOCKER_TOKEN
gh secret list
```

- `MY_SECRET_MESSAGE`: a short practice text, not a real password.
- `DOCKER_USERNAME`: my Docker Hub username. `DOCKER_TOKEN`: the token I just copied.

![secrets set](Screenshot/02-secrets-set.png)

- `DOCKER_TOKEN` now shows a long row of `*`, about 36. That is the length of a real Docker access token (they start with `dckr_pat_`).
- **My mistake on 22 Dec:** the first time, I pasted my Docker Hub **password** here, not a token. The prompt showed far too few `*` for a token. Login still worked, so nothing looked wrong. But a password opens my whole account and can't be limited. A token can be **Read & Write only**, and I can delete it alone without changing my password. So on 27 Dec I made a token and set `DOCKER_TOKEN` again.
- I set `MY_SECRET_MESSAGE` again too, with a short practice text (9 `*`).
- `gh secret list`: `DOCKER_TOKEN` and `MY_SECRET_MESSAGE` updated less than a minute ago, `DOCKER_USERNAME` about 5 days ago. Only names and times, never values.
- In the same screenshot I started both workflows again with the new secrets: runs `52119209515` (Docker login) and `52119228235` (Secret check).

The same list on GitHub: repo → **Settings** → **Secrets and variables** → **Actions**.

![secrets page](Screenshot/03-secrets-page.png)

- 3 repository secrets with a lock next to each: `DOCKER_TOKEN`, `DOCKER_USERNAME`, `MY_SECRET_MESSAGE`.
- There is no way to see a value. I can only replace it (pencil) or delete it (bin).
- GitHub's own note on this page: secrets are **not passed to workflows started by a pull request from a fork**. So a stranger's PR can't read them.

Now the workflow. It checks that the secret is there, tries to print it, reads a secret I never made, and shows the one trick that gets past the hiding.

```yaml
---
name: Secret check

on:
  workflow_dispatch:

jobs:
  check:
    runs-on: ubuntu-latest
    steps:
      - name: Is the secret set?
        env:
          MSG: ${{ secrets.MY_SECRET_MESSAGE }}
        run: |
          if [ -n "$MSG" ]; then
            echo "The secret is set: true"
          else
            echo "The secret is set: false"
          fi

      - name: Print it directly
        run: echo "My secret is ${{ secrets.MY_SECRET_MESSAGE }}"

      - name: A secret I never created
        env:
          NOPE: ${{ secrets.NEVER_CREATED }}
        run: echo "Length of NEVER_CREATED is ${#NOPE}"

      # a made-up value, not a secret, so nothing real can leak
      - name: Masking only hides the exact text
        run: |
          DEMO="pretend-password"
          echo "::add-mask::$DEMO"
          echo "$DEMO"
          echo "$DEMO" | rev
```

- `-n "$MSG"` means "is it not empty?". This prints yes or no and never the value.
- `${#NOPE}` is the length of the value.
- `::add-mask::` tells GitHub to hide this text in the log, the same way it hides secrets. `rev` prints the text backwards.
- The last step uses a made-up value on purpose. I don't want a real secret, even turned around, in a public log.

```bash
gh workflow run secret-check.yml
```

Then in the browser: **Actions** → **Secret check** → the run → open every step.

![secret check log](Screenshot/04-secret-check-log.png)

- Run #1, green in 5s. Run #2 on 27 Dec, after I set the secrets again, printed the same lines.
- **Is the secret set?** printed `The secret is set: true`. The value never showed up.
- **Print it directly** is closed in this screenshot. Its log, from the API:

```text
Run echo "My secret is ***"
My secret is ***
```

  GitHub swapped the value for `***`, even in the line that shows the command.
- **A secret I never created** printed `Length of NEVER_CREATED is 0`. A missing secret gives no error. It is just empty, so a typo in a secret name fails quietly.
- **Masking only hides the exact text**: `echo "$DEMO"` printed `***`, but `rev` printed `drowssap-dneterp`. That is `pretend-password` backwards, in plain text.

### Why I should never print a secret

- Logs on a public repo can be read by anyone, and they stay for 90 days.
- `***` hides only the exact text. My `rev` step showed that the same value, turned around, prints in plain text. Base64 or cutting it into pieces gets past it too.
- Logs get copied into chats and tickets. Once a token is out, I have to make a new one everywhere it was used.
- So the rule: check that a secret is there (`-n`), or check its length. Never print it.

---

## Task 2: Secrets as environment variables

On Day 45 my pipeline will push an image to Docker Hub. So today I checked that my 2 Docker secrets really work. The step logs in and logs out. The token is never written in the file and never shown on screen.

```yaml
---
name: Docker login check

on:
  workflow_dispatch:

jobs:
  login:
    runs-on: ubuntu-latest
    steps:
      - name: Log in with secrets, no password in this file
        env:
          DOCKER_USERNAME: ${{ secrets.DOCKER_USERNAME }}
          DOCKER_TOKEN: ${{ secrets.DOCKER_TOKEN }}
        run: |
          echo "$DOCKER_TOKEN" |
            docker login -u "$DOCKER_USERNAME" --password-stdin
          docker logout
```

- `env:` turns each secret into a normal shell variable for this step only.
- `--password-stdin` reads the token from the pipe, not from the command line.

```bash
gh workflow run docker-login.yml
```

![docker login](Screenshot/05-docker-login.png)

- This screenshot is from 22 Dec. It shows `gh workflow run` starting both workflows (runs `51002699306` and `51002881211`). That first Docker login used my password.
- After I switched to the token, run #2 (27 Dec) logged in again. Its log, from `gh run view --log`:

```text
WARNING! Your credentials are stored unencrypted in '/home/runner/.docker/config.json'.
Login Succeeded
Removing login credentials for https://index.docker.io/v1/
```

- `Login Succeeded`: the token is real. (On [Day 45](../day-45/day-45-docker-cicd.md) I found out it could log in but not push, so I made a new one.)
- My username and token appear nowhere in the log.
- The warning says Docker saved the login in a file. That file is gone when the machine is deleted, and `docker logout` removes it even before that.

---

## Task 3: Save a file after the machine is gone

The machine is deleted when the job ends, along with every file on it. An **artifact** is a file I ask GitHub to keep.

My Day 20 script writes a report file. `log-test.yml` (full file in Task 5) saves that report:

```yaml
      - name: Save the report
        if: always()
        uses: actions/upload-artifact@v7
        with:
          name: log-report
          path: log_report_*.txt
          retention-days: 5
```

- `if: always()` saves the report even when a check fails. A report from a failed run is the one I need most.
- `retention-days: 5` deletes it after 5 days, so old files don't pile up.

The push in Setup already started this workflow. In the browser: **Actions** → **Test my log script** → the run → **Artifacts** at the bottom → click `log-report` to download it.

![artifact on the run page](Screenshot/06-artifact-run-page.png)

- **Test my log script #2**, commit `d9ad3cd`, Success in 15s, **Artifacts: 1**.
- Under **Artifacts**: `log-report`, 379 bytes, with a SHA256 digest. The download arrow is at the right.
- The file is kept for 5 days because of `retention-days: 5`.

The same file from the terminal:

```bash
gh run download -n log-report -D ~/day44-report
cat ~/day44-report/*.txt
```

![artifact downloaded](Screenshot/07-artifact-downloaded.png)

- `gh run download -n log-report` printed nothing. It found the newest `log-report`, downloaded it and unzipped it into `~/day44-report`.
- The report from GitHub's machine: 11 lines, **4 errors**, top error `2 Failed to connect`, and the critical event on **line 7**. These are the numbers I planned when I wrote `sample.log`.

---

## Task 4: Pass a file from one job to the next

Every job gets a new machine with an empty folder. Job 1 uploads the file, job 2 downloads it.

```yaml
---
name: Pass a file between jobs

on:
  workflow_dispatch:

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - name: Make a build info file
        run: |
          echo "Built from commit ${GITHUB_SHA::7}" > build-info.txt
          echo "Built at $(date)" >> build-info.txt
          echo "Built on $(hostname)" >> build-info.txt

      - uses: actions/upload-artifact@v7
        with:
          name: build-info
          path: build-info.txt

  deploy:
    needs: build
    runs-on: ubuntu-latest
    steps:
      - name: Is the file here before download?
        run: ls build-info.txt || echo "Not here. New machine, empty folder."

      - uses: actions/download-artifact@v8
        with:
          name: build-info

      - name: Use the file from job 1
        run: |
          cat build-info.txt
          echo "Deploying on $(hostname)"
```

- `${GITHUB_SHA::7}` is the first 7 characters of the commit ID.
- `ls ... || echo ...` means "if `ls` fails, print this instead".

```bash
gh workflow run pass-file.yml
```

![pass file run](Screenshot/08-pass-file-run.png)

- Graph: **build (7s) → deploy (3s)**, total 41s. One artifact, `build-info`, 225 bytes.
- The deploy log, from the API:

```text
ls: cannot access 'build-info.txt': No such file or directory
Not here. New machine, empty folder.
Downloading single artifact
- build-info (ID: 17523267658, Size: 225, ...)
Artifact download completed successfully.
Built from commit d9ad3cd
Built at Tue Dec 22 07:47:00 UTC 2026
Built on ip-10-0-134-238
Deploying on runnervmee2he
```

- Before the download, the file was not there. After it, it was.
- 2 different machines. `build` ran on `ip-10-0-134-238`, and its log says `Cloud: AWS`, `us-west-2`. `deploy` ran on `runnervmee2he`, `Cloud: Azure`, `eastus`. The file crossed from one cloud to another.

### When I would use artifacts in a real pipeline

- **Build once, use the same file later.** Build the app in one job, then test and deploy that exact file in the next jobs.
- **Test reports.** Keep the report after the machine is deleted, so I can open it when a run fails.
- **Logs from a failed run.** With `if: always()` they are saved even when a step fails.
- **Things to hand over.** A zip or binary that someone downloads from the run page.

---

## Task 5: Run a real script in CI

I took my log analyzer from Day 20 and gave it a log where I already know the answers: 4 errors, and the critical line is line 7. If the script reports anything else, the pipeline goes red.

```yaml
---
name: Test my log script

on:
  push:
    paths:
      - "log_analyzer.sh"
      - "sample.log"
      - ".github/workflows/log-test.yml"
  workflow_dispatch:

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7

      - name: Run my Day 20 script
        run: bash log_analyzer.sh sample.log

      - name: Check the numbers
        run: |
          grep "Total errors:     4" log_report_*.txt
          grep "Line 7: " log_report_*.txt

      - name: Save the report
        if: always()
        uses: actions/upload-artifact@v7
        with:
          name: log-report
          path: log_report_*.txt
          retention-days: 5
```

- `paths:` runs this workflow only when one of these 3 files changes.
- `grep` exits with 1 when it finds nothing. That fails the step, and the run goes red.
- The script needs only `bash`, `grep` and `sed`, which come ready on `ubuntu-latest`. So there is nothing to install here. The install step is in Task 6.

The push in Setup started run #1, and it passed. Screenshot 06 is run #2, which I started by hand. It passed too.

### Break it on purpose

I change `ERROR` to `ERR0R` (zero, not O) inside the script. The script still runs fine, but it now counts wrong.

```bash
sed -i 's/ERROR|Failed/ERR0R|Failed/' log_analyzer.sh
git commit -am "Break the error count on purpose"
git push
```

![log test red](Screenshot/09-log-test-red.png)

- Run #3, **Break the error count on purpose**, commit `969b054`, **Failure** in 13s.
- Annotation: `Process completed with exit code 1`.
- From the log: the script itself passed and wrote `Total errors:     2`. It still counted the 2 `Failed to connect` lines, because `Failed` was still in the pattern. Then **Check the numbers** wanted 4, `grep` found nothing, and the step failed.
- The report was still saved (`log-report`, 379 bytes), because of `if: always()`.
- The same push also started Day 43's Smart pipeline (#4) and If checks (#6). Both stayed **green**. They don't know what my script should print. Only the test that knows the right answer caught the bug.

### Fix it

`git revert` makes a new commit that undoes the last one.

```bash
git revert --no-edit HEAD
git push
gh run list -w log-test.yml -L 3
```

![log test fixed](Screenshot/10-log-test-fixed.png)

- `git revert` made commit `def7847`, `Revert "Break the error count on purpose"`, and pushed it.
- When I took the screenshot, the revert run still showed `*` (running, 1s). The API shows it finished: run #4, **success** in 14s, `Total errors:     4` again.
- The list: green (#2, by hand), red (#3), then the fix.

---

## Task 6: Cache

Every run starts on a clean machine, so `pip` downloads the same packages every time. A cache keeps the download folder on GitHub and brings it back next time.

```yaml
---
name: Cache pip

on:
  workflow_dispatch:

jobs:
  show:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7

      - uses: actions/setup-python@v7
        with:
          python-version: "3.13"

      - name: Bring back pip downloads from last time
        id: pip-cache
        uses: actions/cache@v6
        with:
          path: ~/.cache/pip
          key: pip-${{ runner.os }}-${{ hashFiles('requirements.txt') }}

      - name: Was it a cache hit?
        run: echo "cache-hit = ${{ steps.pip-cache.outputs.cache-hit }}"

      - name: Install what show.py needs
        run: time pip install -r requirements.txt

      - name: Run my Day 38 script
        run: python show.py surprises.yaml
```

- `path` is the folder to keep. `~/.cache/pip` is where pip saves what it downloads.
- `key` is the name of the cache. `hashFiles('requirements.txt')` changes when that file changes, so a new package list gets a new cache.
- `time` shows how long the install took.

Run it once, wait for it to finish, then run it again:

```bash
gh workflow run cache-pip.yml
```

![cache miss](Screenshot/11-cache-miss.png)

- Cache pip #1, commit `def7847`, Success in 19s. The `show` job took 10s.
- From the log:

```text
Cache not found for input keys: pip-Linux-da262d7a3334db9e...
cache-hit =
Downloading pyyaml-6.0.5-...whl (839 kB)
real    0m3.297s
...
Cache saved with key: pip-Linux-da262d7a3334db9e...
```

- On a miss, `cache-hit` printed **nothing**, not `false`.
- pip downloaded PyYAML (839 kB). At the end of the job, the cache step saved the pip folder.
- My Day 38 script printed the same surprises as on my laptop: `version float 1.1`, `answer bool False`, `port int 1342`.

```bash
gh workflow run cache-pip.yml
```

![cache hit](Screenshot/12-cache-hit.png)

- Cache pip #2, `show` job in 7s. **Bring back pip downloads** took 1s, the install 2s.
- From the log:

```text
Cache hit for: pip-Linux-da262d7a3334db9e...
Cache Size: ~1 MB (963535 B)
Cache restored successfully
cache-hit = true
Using cached pyyaml-6.0.5-...whl (839 kB)
real    0m2.539s
...
Cache hit occurred on the primary key ..., not saving cache.
```

- This time pip said `Using cached` and downloaded nothing.
- With a hit, the cache is not saved again at the end.

```bash
gh run list -w cache-pip.yml -L 2
gh cache list
```

![cache list](Screenshot/13-cache-list.png)

- Run 1: 19s. Run 2: 17s.
- `gh cache list`: 1 cache, key `pip-Linux-da262d...`, size 940.95 KiB.
- The honest result: the install went from 3.3s to 2.5s, but bringing the cache back took about 1s. For one small package of 839 kB, the cache saved almost nothing. The 2s between the 2 runs is mostly normal ups and downs. A project with many big packages would save much more.

### What is cached and where

- **What:** the folder `~/.cache/pip`, where pip keeps the files it downloads. Not the installed packages, only the downloads.
- **Where:** on GitHub's cache storage for my repo, not on the runner. The runner is deleted after the job. I can see the cache with `gh cache list`, or on the repo under **Actions** → **Caches**.
- **Name:** `pip-Linux-<hash of requirements.txt>`. If I change `requirements.txt`, the hash changes and a new cache is made.
- GitHub deletes a cache that is not used for 7 days.

---

## Artifact or cache?

| | Artifact | Cache |
|---|---|---|
| What it is for | the result of a run | a shortcut for the next run |
| Example today | `log-report`, `build-info` | the pip download folder |
| Who uses it | me (download) or a later job in the same run | the next runs of the workflow |
| Where I see it | the run page, under Artifacts | `gh cache list` |
| How long it stays | `retention-days` (5 days for my report) | until it is not used for 7 days |

- If I need the file, it's an artifact. If I only want the next run to be faster, it's a cache.

---

## What I learned

- **A secret is easy to use and hard to read.** `${{ secrets.NAME }}` gives it to a step, and GitHub prints `***` in its place.
- **`***` hides only the exact text.** So I never print a secret, not even "just to check".
- **A missing secret is just empty.** No error, so I check it with `-n`.
- **Every job starts with an empty folder.** Artifacts carry files from one job to the next.
- **A test needs a known answer.** My broken script still exited with 0. Only the check against the right number turned the run red.
- **`if: always()` on the upload step** keeps the report from the run that failed, which is the one I want to read.
- **A cache only helps when the download is big.** For one small package, it saved less than a second.
- **A token, not a password.** A login that works can still be the wrong kind of secret. A token can be limited and deleted on its own.
