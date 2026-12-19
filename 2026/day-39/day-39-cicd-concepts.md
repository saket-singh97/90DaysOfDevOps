# Day 39 – What is CI/CD?

CI/CD means: when someone pushes code, a machine tests it, builds it and deploys it by itself. The steps it follows are called a **pipeline**.

No pipeline today. First I wanted to understand why people use it, and then look at a real one. I picked [Express](https://github.com/expressjs/express), because my Day 36 book-shelf app is built with it.

---

## Task 1: The problem

5 developers push to the same repo and deploy to production by hand.

**1. What can go wrong?**

- two people deploy at the same time, and one removes the other's work
- someone forgets a step, like restarting the app
- nobody ran the tests, so users find the bug first
- something breaks, and nobody knows which change did it or how to go back

**2. What does "it works on my machine" mean?**

The code runs on my laptop, but not on the server or on my teammate's laptop. The code is the same, but the machine is different: another version, another tool, a missing file. It's a real problem because users run it on the server, not on my laptop.

I tried it with a small script, [hello.sh](works-on-my-machine/hello.sh). It prints my name in capital letters.

```bash
D39="/mnt/s/Devops Training/90DaysOfDevOps/2026/day-39"
cd "$D39/works-on-my-machine"
cat hello.sh
bash hello.sh                                                           # my Ubuntu
docker run --rm -v "$PWD:/work:ro" alpine:3.25 sh /work/hello.sh        # another Linux
docker run --rm -v "$PWD:/work:ro" ubuntu:22.04 bash /work/hello.sh     # a container like my Ubuntu
```

![my machine](Screenshot/01-my-machine.png)

| Where I ran it | Result |
|---|---|
| my Ubuntu | `Hello SAKET` |
| Alpine container | `syntax error: bad substitution` |
| Ubuntu container | `Hello SAKET` |

Same file, but it broke on Alpine. `${name^^}` makes the text capital, and only `bash` understands it. Alpine is a very small Linux. It comes with `sh`, not `bash`.

The error says line 5, but my file has only 4 lines. The real problem is on line 4.

The Ubuntu container worked because it has the same tools as my machine. This is why people put the app in a Docker image: the tools go with the code.

**3. How many times a day can a team safely deploy by hand?**

Once, maybe twice. Every deploy needs someone to stop their work, follow all the steps and check the app after. With a pipeline the steps are the same every time, so a team can deploy many times a day.

---

## Task 2: CI vs CD vs CD

| Name | What it does | Who sends it to users? |
|---|---|---|
| **Continuous Integration** (CI) | Every push is tested by a machine. It finds bugs before the code is merged | nobody, it only tests |
| **Continuous Delivery** (CD) | CI + the new version is always ready to go out | a person says "go" |
| **Continuous Deployment** (CD) | Same as Delivery, but nobody has to say "go" | the pipeline, if all tests pass |

The easy way to remember it: **Delivery waits for a person. Deployment doesn't.**

Teams use Continuous Deployment only when they trust their tests, because no person checks before the users get it.

**Real examples.** I found all 3 in the same project, Express:

| Type | File | What starts it |
|---|---|---|
| CI | [express / ci.yml](https://github.com/expressjs/express/blob/master/.github/workflows/ci.yml) | a push or a pull request |
| Delivery | [express / npm-publish.yml](https://github.com/expressjs/express/blob/master/.github/workflows/npm-publish.yml) | a person publishes a release |
| Deployment | [expressjs.com / deploy.yml](https://github.com/expressjs/expressjs.com/blob/main/.github/workflows/deploy.yml) | a push to `main`, then the website updates itself |

```bash
cd ~
RAW="https://raw.githubusercontent.com/expressjs"
curl -s $RAW/express/master/.github/workflows/npm-publish.yml | head -6
curl -s $RAW/expressjs.com/main/.github/workflows/deploy.yml | head -7
gh run list --repo expressjs/expressjs.com --workflow deploy.yml --limit 5
```

![delivery and deployment](Screenshot/02-delivery-deployment.png)

The `on:` part of each file shows the difference:

- `npm-publish.yml` has `release: types: [published]`. Nothing goes to npm until a person publishes a release. This is **Delivery**.
- `deploy.yml` has `push: branches: main`. Every push to `main` updates the website. This is **Deployment**.

The last 5 website deploys all say `push` under EVENT, so nobody started them by hand. Each one took between 2 and 5 minutes.

`workflow_dispatch` means there is also a button on GitHub to run it by hand. The small boxes under STATUS are green ticks. My terminal font can't draw them.

---

## Task 3: Parts of a pipeline

| Part | What it does | Example from Express |
|---|---|---|
| **Trigger** | starts the pipeline | a push or a pull request |
| **Stage** | a big phase: test, build, deploy | test first, then coverage |
| **Job** | a group of steps that runs on one machine | `lint`, `test`, `coverage` |
| **Step** | one command inside a job | `npm install` |
| **Runner** | the machine that runs the job | `ubuntu-latest` |
| **Artifact** | a file that a job saves for later | the test coverage report |

One thing to remember: each job gets its own new machine. So a file made in one job is not there in the next job, unless I save it as an artifact.

---

## Task 4: My pipeline diagram

This is the pipeline I want for my book-shelf app. Staging is a copy of the real server, used only for testing.

```mermaid
flowchart TD
    A[I push code to GitHub] -->|trigger| B[Stage 1: Test]
    B -->|pass| C[Stage 2: Build the Docker image and push it to Docker Hub]
    B -->|fail| X[Stop here. Nothing is deployed]
    C --> D[Stage 3: Deploy to the staging server]
    D --> E{Does the app open?}
    E -->|yes| F[Done. Ready for a person to check]
    E -->|no| G[Go back to the old image]
```

I already know the commands for stages 2 and 3 from Day 36. On Day 36 I typed them by hand, and a pipeline would run them for me:

| Stage | Command |
|---|---|
| 1. Test | my app has no tests yet, so this is the first thing to add |
| 2. Build | `docker compose build` and `docker compose push shelf` |
| 3. Deploy | `docker compose pull` and `docker compose up -d --no-build` |
| Check | `curl localhost:8036` |

The order matters. Test is first, so bad code never becomes an image.

---

## Task 5: A real pipeline

I opened `ci.yml` from the Express repo.

```bash
curl -s $RAW/express/master/.github/workflows/ci.yml -o ~/express-ci.yml
head -15 ~/express-ci.yml                                        # what starts it
sed -n '/^jobs:/,$p' ~/express-ci.yml | grep -E '^  [a-z]+:'     # the jobs
grep -A3 'matrix:' ~/express-ci.yml                              # which machines and versions
```

![express file](Screenshot/03-express-file.png)

- `paths-ignore: '*.md'` means: if a push changes only `.md` files in the main folder, don't run. No need to test the code when only the README changed.
- The file has 3 jobs: `lint`, `test` and `coverage`.
- `matrix` means: run the same job many times with different values. Here it is 2 systems x 9 Node versions = 18 runs of `test`.

Then I looked at one real run of it:

```bash
gh run list --repo expressjs/express --workflow ci.yml --branch master --status success --limit 3
gh run view 41517558311 --repo expressjs/express | head -26
rm ~/express-ci.yml
```

![express run](Screenshot/04-express-run.png)

**The file has 3 jobs, but 20 jobs ran:** 1 lint + 18 tests + 1 coverage.

If I add up the time of all 20 jobs, it is about 14 minutes. The full run took only 2m5s, because the jobs run at the same time on different machines.

Windows was slower than Ubuntu for every Node version. The slowest job was Node 23 on Windows, 1m34s.

`coverage` is last in the list because the file says `needs: test`. It waits for all 18 tests to finish.

| Question | Answer |
|---|---|
| What triggers it? | a push to 5 branches (`master`, `develop`, `4.x`, `5.x`, `5.0`), any pull request, or the button on GitHub |
| How many jobs? | 3 in the file, 20 when it runs |
| What does it do? | `lint` checks the code style. `test` runs the tests on Ubuntu and Windows with Node 18 to 26. `coverage` joins the 18 reports and shows how much of the code is tested |

---

## What I learned

- **Same code can fail on another machine.** My 4-line script worked on Ubuntu and broke on Alpine. A pipeline finds this before the users do.
- **Delivery and Deployment differ by one thing: a person.** I can see which one it is by reading the `on:` part of the file.
- **A few lines can do a lot of work.** Express wrote 3 jobs, and GitHub ran 20 of them in about 2 minutes.

A red pipeline is not a bad thing. It stopped a bug from reaching the users.
