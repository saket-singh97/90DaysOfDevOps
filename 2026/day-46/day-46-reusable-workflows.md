# Day 46 – Reusable Workflows & Composite Actions

Till now I copied the same steps into every workflow. Today I wrote them once and called them from other places, like a function.

- A **reusable workflow** is a whole workflow that another workflow can call.
- A **composite action** is a few steps packed into one step.

**My practice repo:** [github-actions-practice](https://github.com/saket-singh97/github-actions-practice)

**Files I used today:**

| File | Goes to | What it does |
|---|---|---|
| [reusable-build.yml](workflow/reusable-build.yml) | `.github/workflows/` | the shared build. It only runs when someone calls it |
| [call-build.yml](workflow/call-build.yml) | `.github/workflows/` | calls the shared build twice, then reads what it sent back |
| [action.yml](action/action.yml) | `.github/actions/setup-and-greet/` | my composite action: a greeting, the date and the runner OS |
| [greet.yml](workflow/greet.yml) | `.github/workflows/` | a button that runs my composite action |

---

## Task 1: What is `workflow_call`?

1. **Reusable workflow:** a normal workflow file that other workflows can call. I write the jobs once, and every caller gets the same jobs.
2. **`workflow_call`:** the trigger that makes a workflow callable. It also lists what the caller must send: `inputs`, `secrets`, and what comes back: `outputs`. A file with only `workflow_call` never starts by itself.
3. **Calling a workflow vs using an action:**
   - An action (`uses:` inside `steps:`) is **one step** in my job. It runs on my job's machine.
   - A reusable workflow (`uses:` on the **job**, no `steps:`) brings **whole jobs**. Each job gets its own fresh machine.
4. **Where it lives:** in `.github/workflows/`, right in that folder, not in a subfolder. I call it with `./.github/workflows/reusable-build.yml` from the same repo, or `owner/repo/.github/workflows/file.yml@main` from another repo.

---

## Setup: copy everything once

```bash
cd ~/github-actions-practice
git pull
D46="/mnt/s/Devops Training/90DaysOfDevOps/2026/day-46"
```

- `D46` is a short name for my Day 46 folder.

```bash
cp "$D46"/workflow/*.yml .github/workflows/
mkdir -p .github/actions/setup-and-greet
cp "$D46"/action/action.yml .github/actions/setup-and-greet/
```

- 3 workflows go in `.github/workflows/`. The action gets its own folder. GitHub finds it by the file name `action.yml`.

---

## Task 2: My reusable workflow

```yaml
on:
  workflow_call:
    inputs:
      app_name:
        type: string
        required: true
      environment:
        type: string
        required: false
        default: staging
    secrets:
      docker_token:
        required: true
    outputs:
      build_version:
        description: version made inside this workflow
        value: ${{ jobs.build.outputs.build_version }}
```

- `inputs` are the values a caller sends in. `app_name` must be sent. `environment` is `staging` if the caller says nothing.
- The task said `environment` should be required **and** have a default. Those two fight each other: if a caller must always send it, the default is never used. So I made it `required: false`. Now the default really works, and I test it in Task 3.
- `secrets` must be passed by the caller. A reusable workflow does **not** see my repo secrets by itself.
- The job only says what it builds, checks the token without printing it, and makes a version like `v1.0-<short commit id>`.
- I put the inputs and the secret in `env:` and use `$APP`, `$TOKEN` in the script. I don't paste `${{ }}` values straight into `run:`.

---

## Task 3: The caller

```yaml
jobs:
  # no environment given, so the default "staging" is used
  staging:
    uses: ./.github/workflows/reusable-build.yml
    with:
      app_name: hello-pipeline
    secrets:
      docker_token: ${{ secrets.DOCKER_TOKEN }}

  production:
    needs: staging
    uses: ./.github/workflows/reusable-build.yml
    with:
      app_name: hello-pipeline
      environment: production
    secrets:
      docker_token: ${{ secrets.DOCKER_TOKEN }}
```

- Both jobs call the **same file**. Only the `with:` values are different.
- These jobs have no `runs-on` and no `steps`. The called workflow brings its own.
- `app_name` is `hello-pipeline`, my image from Day 45.

```bash
git add .github
git commit -m "Add reusable build, caller and greet action"
git push
```

![files pushed](Screenshot/01-files-pushed.png)

- `4 files changed, 152 insertions(+)`: 3 workflows and 1 `action.yml`.
- `ad9c146..6c2a23f main -> main`: it went on top of my Day 45 badge commit.
- This one push started 4 workflows: **Call build**, **Docker publish** (Day 45), **Smart pipeline** and **If checks**. All green.
- **Reusable build** did not start by itself. It only has `workflow_call`, so it waits to be called.

Open **Actions → Call build** and click the new run.

![caller run](Screenshot/02-call-build-run.png)

- `Success` in `40s`, started by my push of `6c2a23f` on `main`.
- The jobs show as `staging / build` and `production / build`: the caller's job name, then the job name inside the reusable file.
- They run in a line: staging, then production, then report. `needs:` made each one wait for the one before.
- The jobs took 6s, 4s and 2s. The rest of the 40s was waiting for a fresh machine for each job.

![staging log](Screenshot/03-staging-log.png)

- `Building hello-pipeline for staging`. I never sent `environment` to this job, so the default `staging` was used.
- The next step printed `Docker token is set: true`. The token came through `secrets:`, and its value was never printed.

![production log](Screenshot/04-production-log.png)

- `Building hello-pipeline for production`. Same file as staging, only the `with:` value changed.
- It started at 15:46:50, 10 seconds after staging ended at 15:46:40. That is `needs: staging` at work.
- This job also printed `Docker token is set: true`.

---

## Task 4: Outputs

A value has to be passed up 3 times to get out of a reusable workflow:

| Level | Line |
|---|---|
| step | `echo "build_version=v1.0-${GITHUB_SHA::7}" >> "$GITHUB_OUTPUT"` with `id: version` |
| job | `build_version: ${{ steps.version.outputs.build_version }}` |
| workflow | `value: ${{ jobs.build.outputs.build_version }}` under `workflow_call.outputs` |

The caller reads it like any other job output:

```yaml
  report:
    needs: [staging, production]
    runs-on: ubuntu-latest
    steps:
      - name: Read what the reusable workflow sent back
        run: |
          echo "Staging made ${{ needs.staging.outputs.build_version }}"
          echo "Production made ${{ needs.production.outputs.build_version }}"
```

![report log](Screenshot/05-report-log.png)

- `Staging made v1.0-6c2a23f` and `Production made v1.0-6c2a23f`. The value got out of the reusable workflow and into my report job.
- Both are the same because both jobs built the same commit `6c2a23f`, and the version comes from the commit id.
- The first log line already shows `Run echo "Staging made v1.0-6c2a23f"`. GitHub fills in `${{ }}` before the script runs.

---

## Task 5: My composite action

```yaml
runs:
  using: composite
  steps:
    - name: Greet
      shell: bash
      env:
        NAME: ${{ inputs.name }}
        LANG_CODE: ${{ inputs.language }}
      run: |
        case "$LANG_CODE" in
          hi) echo "Namaste, $NAME!" ;;
          *) echo "Hello, $NAME!" ;;
        esac
```

- `using: composite` makes it a composite action.
- Every `run:` step needs `shell: bash`. In a normal workflow bash is the default, but not here.
- I called the variable `LANG_CODE`, not `LANG`. `LANG` already means something in Linux: it sets the system language.
- The full file also prints the date and `$RUNNER_OS`, and sets the output `greeted=true`.

In [greet.yml](workflow/greet.yml) the action is one step:

```yaml
      - uses: actions/checkout@v7

      - id: hello
        uses: ./.github/actions/setup-and-greet
        with:
          name: ${{ inputs.name }}
          language: ${{ inputs.language }}
```

- `checkout` comes first. My action is a file in my repo, and the runner starts with an empty folder.

Run it twice, once in each language:

```bash
gh workflow run greet.yml -f language=hi
gh workflow run greet.yml -f language=en
```

- `-f` fills in a button input. I didn't pass `name`, so it uses the default.

![greet in hindi](Screenshot/06-greet-hi.png)

- Greet #1, started with `language=hi`. It printed `Namaste, Saket!`. I didn't pass `name`, so the default `Saket` was used.
- `Run actions/checkout@v7` ran first, so `./.github/actions/setup-and-greet` was in the folder when the next step needed it.
- The action also printed `Today is 29 Dec 2026` and `Runner OS: Linux`.
- The last step printed `greeted = true`. The output went from the action to the next step through `steps.hello.outputs.greeted`.

![greet in english](Screenshot/07-greet-en.png)

- Greet #2, with `language=en`. It printed `Hello, Saket!`, the `*)` line in my `case`.
- My 3 action steps show up inside one step, `Run ./.github/actions/setup-and-greet`. To the job it is just one step.
- Inside it, each of my steps sits between `##[start-action display=...]` and `##[end-action ... outcome=success]` lines. That is how the log marks where each inner step starts and ends.
- This run got a machine on AWS, the first one got Azure. Both were `ubuntu-latest`, and the result was the same.

---

## Task 6: Reusable workflow vs composite action

| | Reusable workflow | Composite action |
|---|---|---|
| Triggered by | `workflow_call`, called with `uses:` on a **job** | `uses:` on a **step** |
| Can contain jobs? | Yes, one or more, each on its own machine | No. It runs inside the caller's job |
| Can contain multiple steps? | Yes, inside its jobs | Yes, under `runs.steps` |
| Lives where? | Only `.github/workflows/` | Any folder with an `action.yml`. I used `.github/actions/setup-and-greet/` |
| Can accept secrets directly? | Yes, with `secrets:` (or `secrets: inherit`) | No. The caller has to pass them in as inputs |
| Best for | a whole pipeline many repos share: build, test, deploy | a few steps I repeat in many jobs: setup, greeting, login |

---

## What I learned

- A reusable workflow brings **whole jobs** and is called on a job. A composite action brings **steps** and is called on a step.
- A reusable workflow never runs by itself. My Actions page has no run of **Reusable build**, only runs of the workflows that call it.
- `required: true` and a `default` don't make sense together. If the input is required, the default never gets used.
- Secrets are not shared by default. The caller has to pass each one, or use `secrets: inherit`.
- An output has to be passed up 3 times: step, job, then `workflow_call.outputs`.
- In a composite action every `run:` step needs `shell: bash`, and a local action needs `checkout` first.
