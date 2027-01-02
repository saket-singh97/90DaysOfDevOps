# Day 49 – DevSecOps: Add Security to Your CI/CD Pipeline

DevSecOps means the pipeline checks for security problems on every change, the same way it runs tests. A known hole in my image or in a package is caught by a failing check, not found by someone weeks later. Today I added those checks to my Day 48 pipeline.

**Project repo:** [github-actions-capstone](https://github.com/saket-singh97/github-actions-capstone)

## What changed since Day 48

| File | What's new |
|---|---|
| [reusable-docker.yml](workflow/reusable-docker.yml) | Trivy scans the image **after the build and before the push** |
| [pr-pipeline.yml](workflow/pr-pipeline.yml) | new `dependency-review` job, fails on `high` |
| [main-pipeline.yml](workflow/main-pipeline.yml) | `permissions: contents: read` |
| [reusable-build-test.yml](workflow/reusable-build-test.yml) | `permissions: contents: read` |
| [health-check.yml](workflow/health-check.yml) | `permissions: contents: read` |
| [Dockerfile](app/Dockerfile) | removes `pip` after installing. Trivy made me do this, see Task 1 |

The 5 workflow files replace the ones in `.github/workflows/`. The Dockerfile replaces the one at the repo root.

---

## Task 2 first: Secret scanning and push protection

I did this one first, because it needs no code.

In the browser: repo **Settings → Advanced Security**.

![security settings, top](Screenshot/01a-security-settings.png)

![security settings, bottom](Screenshot/01b-security-settings.png)

- **Dependency graph** is `On`. Dependency review needs it (Task 3).
- I turned on **Dependabot alerts** too. Right after that, a run called `Dependency Graph #1` showed up in my Actions list. GitHub ran it by itself, it's not one of my files.
- **Secret Protection** is on (the button says `Disable`, so it's enabled), and **Push protection** is `On`.
- I didn't switch these two on myself. GitHub had already turned them on for my public repo. The API says the same: `secret_scanning=enabled`, `secret_scanning_push_protection=enabled`.

- **Secret scanning** looks through the repo for things that look like real tokens and keys, and raises an alert. It also checks old commits.
- **Push protection** checks the push itself. If it finds a token, the push is rejected, so the secret never lands in the repo at all.
- Scanning tells you after it happened. Push protection stops it from happening.

**What if an AWS key leaks into a public repo?** Secret scanning spots it and GitHub tells AWS, so AWS can lock the key down. I'd still have to delete that key, make a new one, and clean it out of the git history. Push protection would have saved me all of that by blocking the push.

---

## Task 1: Scan the Docker image with Trivy

```yaml
      - name: Build with 2 tags
        run: |
          docker build --build-arg COMMIT="${TAG#sha-}" \
            -t "$IMAGE:$TAG" -t "$IMAGE:latest" .

      - name: Scan the image with Trivy
        uses: aquasecurity/trivy-action@ed142fd0673e97e23eac54620cfb913e5ce36c25
        with:
          image-ref: ${{ inputs.image_name }}:${{ inputs.tag }}
          format: table
          severity: CRITICAL,HIGH
          ignore-unfixed: true
          exit-code: "1"

      - name: Log in to Docker Hub
        ...
      - name: Push
        ...
```

- Trivy checks the image against a list of known holes (CVEs): in the base system and in the Python packages.
- `severity: CRITICAL,HIGH` means it only cares about the serious ones.
- `exit-code: "1"` fails the step when it finds one. Then Push is skipped, the docker job fails, and deploy never starts.
- `ignore-unfixed: true` skips holes that have no fix yet. I can't fix those, and they'd block every build forever.

**I changed the order on purpose:** build, scan, **then** log in and push.

- On Day 48 the image was already on Docker Hub before I clicked approve. Now a bad image never leaves the runner.
- The scan runs before the login, so the scanner never sees my Docker token.

**Why a long commit id instead of `@v0.36.0`?** A tag can be moved to other code. In March 2026 someone got write access to the `trivy-action` repo and moved almost all of its tags to code that stole secrets from pipelines. Every pipeline that used one of those tags ran that code. A commit id always means the same code. I got the one for v0.36.0 with:

```bash
gh api repos/aquasecurity/trivy-action/commits/v0.36.0 -q .sha
```

### The first run failed, on my own image

Copy the new files and push:

```bash
cd ~/github-actions-capstone
D49="/mnt/s/Devops Training/90DaysOfDevOps/2026/day-49"
cp "$D49"/workflow/*.yml .github/workflows/
```

```bash
git add .
git commit -m "Add security checks"
git push
```

I expected green. I got red on the very first run.

![Trivy blocked the pipeline](Screenshot/02-trivy-fail-run.png)

- **Main pipeline #3** from commit `52eaa1e` failed. `test` passed, `docker` failed, `deploy` was skipped.
- I re-ran it once to be sure. Same result, failed again in 30s. This screenshot is the re-run.
- Nothing reached Docker Hub. **Log in to Docker Hub** and **Push** were both skipped.

![the failed Trivy step](Screenshot/03-trivy-fail-step.png)

- The top of the step shows what it ran with: my pinned commit `ed142fd...`, `severity: CRITICAL,HIGH`, `ignore-unfixed: true`, `exit-code: 1`, and Trivy `v0.70.0`.
- Further down, the log had this (I shortened the table):

```
Python (python-pkg)
Total: 5 (HIGH: 5, CRITICAL: 0)

msgpack     1.1.2   fixed in 1.2.3    CVE-2026-114613, GHSA-6v7p-g79w-8964
setuptools  70.3.0  fixed in 78.1.1   CVE-2025-47273
urllib3     2.7.0   fixed in 2.8.0    CVE-2026-97687, CVE-2026-97689
```

- The Debian part of the image had `0`. All 5 were in Python packages.

### Where the holes really were

None of these packages are in my `requirements.txt`. The warning in the log gave a hint: `Third-party SBOM may lead to inaccurate vulnerability detection`. An SBOM is a file that lists what's inside a piece of software.

I looked inside the base image:

```bash
docker run --rm python:3.13-slim find / -name "*.cdx.json"
```

- It found one file: `/usr/local/lib/python3.13/site-packages/pip/_vendor/bom.cdx.json`.
- That file lists `msgpack 1.1.2`, `setuptools 70.3.0` and `urllib3 2.7.0`. These are exactly the packages Trivy flagged.
- So the holes are in **pip's own copies** of those packages. pip carries them inside itself.
- pip itself (26.2.2) had 0 findings. The problem was only in what it carries around.

### The fix: no pip in the final image

My app needs pip only to install Flask and gunicorn. Once that's done, nothing uses it.

```dockerfile
RUN pip install --no-cache-dir -r requirements.txt \
    && pip uninstall -y pip
```

I tested it on my laptop before pushing:

- `python -m pip` now says `No module named pip`.
- No SBOM file left in the image.
- `/health` still gives `200`.

```bash
cp "$D49"/app/Dockerfile .
git commit -am "Remove pip from the final image"
git push
```

![Trivy passed](Screenshot/04-trivy-pass.png)

- **Main pipeline #4** from `d28421b`: all 3 jobs green, and the Trivy step is green.
- In the report, the `pip` line and the `Python` line with 5 findings are gone. Debian shows `0`, and every package left (Flask, gunicorn, Werkzeug, Jinja2 and the rest) shows `0`.
- The SBOM warning line still shows up, but nothing is flagged any more.
- Then the login, the push (`sha-d28421b` and `latest`, same digest), and after my approval: `Deploying image: docker.io/saketsingh1810/capstone-app:sha-d28421b to production`.

---

## Task 3: Check new packages on every PR

```yaml
  dependency-review:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7

      - name: Check new packages for known holes
        uses: actions/dependency-review-action@v5.0.1
        with:
          fail-on-severity: high

  pr-comment:
    needs: [build-test, dependency-review]
```

- It compares the packages before and after the PR. It only looks at what the PR adds or changes.
- It only works on `pull_request`, because it needs a "before" and an "after".
- `pr-comment` now waits for both jobs, so "PR checks passed" only shows when tests **and** packages are fine.
- `@v5.0.1` and not `@v5`: this action has no short `v5` tag, so `@v5` would break the workflow.

**Why `high` and not `critical`?** I checked GitHub's advisory list for the package I wanted to test with:

```bash
gh api "/advisories?ecosystem=pip&affects=requests@2.19.1" -q '.[].severity'
```

- `requests 2.19.1` has 1 `high` and 4 `medium` advisories, and no `critical`.
- With `fail-on-severity: critical` it would have passed. My Trivy scan blocks HIGH too, so now both checks follow the same rule.

Before this job can run, the repo needs its dependency graph. In **Settings → Advanced Security**, turn on **Dependabot alerts**.

### A PR with an old package

```bash
git switch -c add-requests
echo "requests==2.19.1" >> requirements.txt
git commit -am "Add requests"
git push -u origin add-requests
```

```bash
gh pr create --title "Add requests" --body "Testing dependency review."
```

![PR checks failed](Screenshot/06-pr-checks-fail.png)

- PR #2 from `add-requests`: `1 failing, 1 skipped, 1 successful checks`.
- `dependency-review` failed after 9s. `build-test` passed, because the tests don't care about a new package.
- `pr-comment` was skipped, because it now needs both jobs to pass.

![dependency review log](Screenshot/07-dep-review-log.png)

- `requirements.txt » requests@2.19.1 - Insufficiently Protected Credentials in Requests (high severity)`, with a link to `GHSA-x84v-xcm2-53pg`.
- `Error: Dependency review detected vulnerable packages.`
- Under **Dependency Changes** it shows exactly what the PR added: `+ requests@2.19.1`.
- Only the `high` one is listed. The 4 `medium` ones didn't count, because of `fail-on-severity: high`.

### Fix it with a newer version

```bash
sed -i 's/requests==2.19.1/requests==2.34.2/' requirements.txt
git commit -am "Use a newer requests"
git push
```

- `2.34.2` is the newest `requests` today, and GitHub has no advisories for it.

![PR checks passed](Screenshot/08-pr-checks-pass.png)

- Commit `366e5a8` "Use a newer requests": `All checks have passed`, 3 successful checks.
- `dependency-review` passed in 4s, and `pr-comment` ran this time.
- The first commit `a26cecb` still has its red ✗ in the list. The new one has a green ✓.

I don't need `requests` in the app, so this PR is only a test. It won't be merged into `main`.

---

## Task 4: Give each workflow only the access it needs

```yaml
permissions:
  contents: read
```

- I put this at the top of all 5 workflow files.
- Every run gets a `GITHUB_TOKEN`. This block says what that token is allowed to do. Now it can only read the code.
- None of my jobs write to the repo. The PR job doesn't post a comment, it only writes to the summary page, so it doesn't need `pull-requests: write` either.

![token permissions](Screenshot/05-token-permissions.png)

- **Main pipeline #4**, `test / build-test`, **Set up job**: only `Contents: read` and `Metadata: read`.
- On Day 48 the same place said `Contents: read`, `Metadata: read`, `Packages: read`. So `Packages: read` is gone.
- My repo's default was already read-only (`default_workflow_permissions: read`). The block still matters, because it lives in the file. It stays even if someone changes the repo setting.
- The same log shows GitHub turning each tag into a commit id when it downloads the action: `actions/checkout@v7 (SHA:3d3c42e5...)`. The tag is looked up again on every run, and that's why a moved tag hurts.

**Why bother?** Every action I use runs with that token. If one of them goes bad, like `trivy-action` in March 2026, a token with write access could push code, change my workflows or delete branches. A read-only token can only read code that is public anyway.

---

## Task 5: My secure pipeline

```
PR opened
  -> build & test
  -> dependency review (fail on high)          <- new
  -> PR checks pass or fail

Merge to main
  -> build & test
  -> Docker build
  -> Trivy scan (fail on HIGH or CRITICAL)     <- new
  -> Docker push (only if the scan passes)
  -> deploy (waits for my approval)

Always on
  -> secret scanning                           <- new
  -> push protection                           <- new
```

**What I'd add next:**

| Idea | Why |
|---|---|
| pin `checkout` and `setup-python` to commit ids too | the same tag trick could hit any action |
| send Trivy results to the **Security** tab (SARIF) | see every finding in one place, not only in logs |
| scan the image on PRs too | catch a bad base image before it's merged |
| OIDC for cloud logins | short-lived tokens instead of saved secrets, when I deploy to AWS |

---

## What I learned

- **My first scan failed on my own image.** I hadn't added anything bad. The holes were in package copies that pip carries inside itself.
- **Find where a finding comes from before fixing it.** The SBOM warning led me to pip's file. Upgrading my packages wouldn't have helped. Removing pip did.
- **Scan before push.** The failed runs left nothing on Docker Hub.
- **The severity setting decides what counts.** `requests 2.19.1` passes with `critical` and fails with `high`.
- **A tag points to code, a commit id is the code.** The Trivy action attack in March 2026 worked because pipelines used tags.
- **Least access is one block.** `permissions: contents: read`, and the token lost `Packages: read`.
