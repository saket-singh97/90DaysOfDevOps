# Git Branching & Working with GitHub (Day 23)

Git 2.34.1 on Ubuntu 22.04 (WSL2). Same practice repo as Day 22, `~/devops-git-practice`, now also on GitHub.

---

## Task 1: Understanding branches

**1. What is a branch in Git?**

A name that points to a commit. When I commit on a branch, the name moves forward to the new commit. Making a branch copies no files, it's only a small file in `.git/refs/heads/` with a commit hash in it.

**2. Why use branches instead of committing everything to `main`?**

`main` should always work, it's what gets deployed. On a branch I can try something and even break it, and `main` stays fine. Several features can be worked on at the same time, and each one is checked and merged when it's ready, or simply deleted.

**3. What is `HEAD`?**

"Where I am right now". It usually points to a branch: `.git/HEAD` said `ref: refs/heads/main` on Day 22. A new commit always goes to the branch `HEAD` points to.

**4. What happens to my files when I switch branches?**

Git changes the files in my folder to match the last commit of the branch I switch to. A file that exists only on `feature-1` disappears when I go to `main` and comes back when I go back. It isn't deleted, it's safe in the commit. If I have changes that aren't committed and the switch would overwrite them, Git refuses to switch.

---

## Task 2: Branching commands

### Create and switch

```bash
cd ~/devops-git-practice
git branch
git branch feature-1
git switch feature-1
git switch -c feature-2
git branch
git checkout feature-1
git branch --show-current
```

| Command | What it does |
|---|---|
| `git branch` | lists the branches, `*` is the one I'm on |
| `git branch feature-1` | creates the branch at my current commit, I stay on `main` |
| `git switch -c feature-2` | creates and switches in one step |
| `git checkout feature-1` | switches too, the older way |

**`git switch` vs `git checkout`:** `checkout` does many jobs. It switches branches, but `git checkout -- file` also throws away changes in a file, and it can jump to a single commit. One typo and it does the wrong job. Since Git 2.23 the jobs are split: `git switch` only moves between branches, `git restore` only fixes files.

![branches](Screenshot/01-branches.png)

I made `feature-1` and `feature-2` with `git branch` first, so `git switch -c feature-1` and `-c feature-2` both said `fatal: A branch named ... already exists`. `-c` only creates new branches, so I tried it with `feature-3`: `Switched to a new branch 'feature-3'`.
`git branch` then listed 4 branches with `*` on `feature-3`, `git checkout feature-1` moved me back, and `--show-current` printed `feature-1`. (The `gir branch` in the middle is a typo, Ubuntu suggested `git`.)

### A commit only on feature-1

```bash
echo "Work for feature 1. This file only exists on the feature-1 branch." > feature-1.md
git add feature-1.md
git commit -m "Add feature-1 note file"
git log --oneline -3
ls
```

![feature commit](Screenshot/02-feature-commit.png)

The commit `bfdd7d3` was made on `feature-1`. `git log` shows `HEAD -> feature-1` on it, and one commit below it `main`, `feature-2` and `feature-3` still point to `5707644`. `ls` shows `feature-1.md` next to `git-commands.md`. (`--online` again, it's `--oneline`.)

### Back on main

```bash
git switch main
ls
git log --oneline -3
git log --oneline --graph --all
```

![main check](Screenshot/03-main-check.png)

On `main`, `ls` shows only `git-commands.md`, `feature-1.md` is gone from the folder. `git log` on `main` starts at `5707644`, the feature commit isn't there. `--graph --all` still shows one straight line, because `main` hasn't moved since the branch was made. The two lines only split once `main` gets a new commit of its own while `feature-1` is still there.

### Delete a branch

```bash
git branch -d feature-1
git branch -d feature-2
git branch
```

![delete](Screenshot/04-delete.png)

`git branch -d feature-1` refused: `The branch 'feature-1' is not fully merged`. Its commit exists only on that branch, so deleting it would lose the work, and `-d` protects against that. `feature-2` had nothing of its own, so `-d` deleted it straight away.
Then I ran `git branch -D feature-1`, capital D, which deletes anyway. That was a mistake, I still needed `feature-1` for GitHub. How I got it back is in Task 3.

### Branching and remote commands in git-commands.md

I added a Branching and a Remotes section to the file in this folder and copied it into the practice repo:

```bash
cp "/mnt/s/Devops Training/90DaysOfDevOps/2026/day-23/git-commands.md" .
git diff --stat
git add git-commands.md
git commit -m "Add branching and remote commands"
git log --oneline --graph --all
```

![commands update](Screenshot/05-commands-update.png)

`git diff --stat` (after a typo, `--stats`) shows 30 new lines in `git-commands.md`. The commit `7431fdd` is on `main`, and `main` is now one commit ahead of `feature-3`.

---

## Task 3: Push to GitHub

The repo on GitHub has to be empty: no README, no .gitignore, no license. If GitHub made a README, the repo there would start with its own first commit that my local repo doesn't have, and my first push would be rejected.

### What went wrong first

I added the remote and pushed, and got this every time:

```
remote: Repository not found.
fatal: repository 'https://github.com/saket-singh97/devops-git-practice.git/' not found
```

I first thought WSL couldn't reach GitHub. Two checks showed it could:

```bash
git ls-remote https://github.com/octocat/Hello-World.git | head -2   # worked, printed 2 hashes
git ls-remote origin                                                 # Repository not found
```

So the connection was fine and the problem was my repo. I had also tried to log in from WSL through the Git Credential Manager of Windows Git, but it kept hanging, waiting for a login window I never saw.

### The fix: GitHub CLI in WSL

```bash
git config --global --unset credential.helper
sudo apt install -y gh
gh auth login            # GitHub.com, HTTPS, log in with a web browser
gh auth setup-git
gh auth status           # Logged in to github.com as saket-singh97
gh repo list --limit 10
```

`gh repo list` showed my 7 repos, and `devops-git-practice` wasn't one of them. The repo had never been created. That's all "Repository not found" meant.

```bash
gh repo create devops-git-practice --public
git remote -v
git push -u origin main
git push -u origin feature-1
git branch -vv
```

| Command | What it does |
|---|---|
| `gh auth login` | logs the GitHub CLI in through the browser, `gh auth setup-git` then lets Git use that login |
| `gh repo create <name> --public` | creates an empty repo on GitHub from the terminal |
| `git remote add origin <url>` | saves the GitHub address under the name `origin` |
| `git push -u origin main` | uploads `main`. `-u` links my `main` to `origin/main`, so later a plain `git push` or `git pull` knows where to go |
| `git branch -vv` | shows each branch and the GitHub branch it's linked to |

![push](Screenshot/06-push.png)

`gh repo create` made the repo, and `git push -u origin main` worked: `[new branch] main -> main`, `Branch 'main' set up to track remote branch 'main' from 'origin'`.
`git push -u origin feature-1` failed with `src refspec feature-1 does not match any`, because I had deleted `feature-1` with `-D` in Task 2. I pushed `feature-3` instead to see a 2nd branch go up, then fixed it properly:

### Getting the deleted branch back

When I deleted `feature-1`, Git printed `Deleted branch feature-1 (was bfdd7d3)`. A branch is only a name for a commit, and the commit was still in `.git/`, so I put a new name on it:

```bash
git branch feature-1 bfdd7d3
git log --oneline -2 feature-1
git push -u origin feature-1
git push origin --delete feature-3
git branch -d feature-3
git branch -a
```

![recover](Screenshot/06b-recover.png)

`feature-1` is back on `bfdd7d3` with my `Add feature-1 note file` commit, and the push made it on GitHub: `[new branch] feature-1 -> feature-1`. `git push origin --delete feature-3` removed the extra branch on GitHub, `git branch -d feature-3` removed it locally. `git branch -a` now shows `main` and `feature-1`, and on GitHub `remotes/origin/main` and `remotes/origin/feature-1`.

### origin vs upstream

Both are just names for remotes, nothing special in Git itself.
- `origin` is the remote I cloned from or connected first, usually my own copy. I push there.
- `upstream` is the original project that my fork came from. I pull its updates but can't push to it.

This 90DaysOfDevOps repo is the real example: I forked TrainWithShubham's repo, so my fork on GitHub is my `origin`. Their original repo would be `upstream`.

---

## Task 4: Pull from GitHub

The plan: edit `git-commands.md` in the GitHub editor, commit it to `main`, then bring it down:

```bash
git fetch
git status
git log --oneline main..origin/main
git pull
tail -n 2 git-commands.md
git log --oneline -3
```

![pull](Screenshot/08-pull.png)

My edit on GitHub never got saved, so there was nothing new to bring down. `git ls-remote origin` showed GitHub's `main` still on `7431fdd`, the same as mine. That's why `git status` says `up to date with 'origin/main'`, `git log main..origin/main` prints nothing, and `git pull` says `Already up to date.` This is what fetch and pull look like when there's nothing new. I still have to redo the edit on GitHub to see a real pull.

### git fetch vs git pull

| | `git fetch` | `git pull` |
|---|---|---|
| downloads new commits from GitHub | yes | yes |
| changes my files and my branch | no, only `origin/main` moves | yes, it merges them in |
| when I use it | to look first: `git log main..origin/main` | when I know I want the changes |

`git pull` is `git fetch` plus `git merge`. Fetching first is the safer habit, I see what's coming before it touches my work.

---

## Task 5: Clone vs fork

Clone a public repo:

```bash
cd ~
git clone https://github.com/octocat/Hello-World.git
cd Hello-World
git remote -v
git log --oneline -3
```

![clone](Screenshot/09-clone.png)

`git clone` made a `Hello-World` folder. The first time I forgot `cd Hello-World` and got `fatal: not a git repository`, a clone doesn't move me into the new folder. Inside it, `git remote -v` shows `origin` pointing to `octocat/Hello-World`, so I can pull from it but not push. `git log` shows its 3 commits, all on `master`, this repo still uses the old default name.

Then the fork, with the GitHub CLI instead of the button:

```bash
gh repo fork octocat/Hello-World --clone=false
gh repo list --limit 10
```

My first clone of the fork said `Repository not found`, because I hadn't created the fork yet. Same lesson as Task 3. Then I cloned it:

```bash
cd ~
git clone https://github.com/saket-singh97/Hello-World.git hello-fork
cd hello-fork
git remote -v
git remote add upstream https://github.com/octocat/Hello-World.git
git remote -v
git fetch upstream
git branch -a
```

![fork](Screenshot/10-fork.png)

`gh repo fork` printed `Created fork saket-singh97/Hello-World`, and `gh repo list` shows it as `public, fork`. In my clone of the fork, `origin` is my copy. After `git remote add upstream`, the 2nd `git remote -v` also lists `upstream`, octocat's original. `git fetch upstream` brought its 3 branches as `upstream/master`, `upstream/octocat-patch-1` and `upstream/test`, and `git branch -a` shows both sets: `remotes/origin/...` and `remotes/upstream/...`.

**What is the difference between clone and fork?**

Clone is a Git command: it copies a repo from GitHub to my machine. Fork is a GitHub button: it copies someone's repo into my GitHub account, on the server. After a fork I still clone my fork to work on it.

**When would I clone and when fork?**

Clone when the repo is mine, or when I only want to read or run the code. Fork when I want to change a project I'm not allowed to push to: I push to my fork and open a pull request to the original. That's how this whole challenge works, I push my days to my fork, not to TrainWithShubham's repo.

**How do I keep my fork in sync with the original?**

```bash
git remote add upstream <original repo url>    # once
git fetch upstream
git merge upstream/master                      # or upstream/main, whatever the original uses
git push origin
```

GitHub also has a "Sync fork" button on the fork's page that does the same.

Clean up the two test folders after:

```bash
rm -rf ~/Hello-World ~/hello-fork
```

---

## What I Learned

- A branch is only a name for a commit. That's why I could bring back a deleted branch with `git branch feature-1 bfdd7d3`, the commit was never gone
- `git branch -d` protects unmerged work, `-D` doesn't. I'll only use `-D` when I really want to throw a branch away
- "Repository not found" can simply mean the repo doesn't exist. `git ls-remote` on a public repo showed my connection was fine, and `gh repo list` showed the repo was missing
- `-u` on the first push links my branch to the one on GitHub, after that `git push` and `git pull` need no names
- `git fetch` only downloads, `git pull` downloads and merges. When there's nothing new, both just say so
- Fork is a GitHub thing, clone is a Git thing. `origin` is my copy, `upstream` is the original
