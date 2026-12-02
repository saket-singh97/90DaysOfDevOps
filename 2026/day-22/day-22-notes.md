# Introduction to Git: My First Repository (Day 22)

Git 2.34.1 on Ubuntu 22.04 (WSL2).

I made the practice repo in my WSL home folder, `~/devops-git-practice`, and not inside this 90DaysOfDevOps folder. That folder is already a Git repo, and a repo inside another repo confuses Git. At the end I copied `git-commands.md` here.

---

## Task 1: Install and configure Git

```bash
git --version
git config --global user.name "Saket Singh"
git config --global user.email "<my email>"
git config --global init.defaultBranch main
git config --global --list
```

| Command | What it does |
|---|---|
| `git --version` | checks Git is installed and which version |
| `user.name` / `user.email` | the name and email stamped on every commit I make. Without them `git commit` refuses with "Please tell me who you are" |
| `init.defaultBranch main` | new repos start on `main`. Without it Git 2.34 still uses `master` and prints a hint |
| `--global` | saves it in `~/.gitconfig`, for every repo of this user |
| `git config --global --list` | shows what I just set |

Git on Windows and Git in WSL are two separate programs with two separate config files. My Windows Git was already set up (I push this repo with it), but in WSL nothing was set yet.

![git config](Screenshot/01-config.png)

`git config --global --list` shows all 3 settings. Git stores the key names in small letters, so `init.defaultBranch` shows as `init.defaultbranch`.

---

## Task 2: Create the project

```bash
mkdir ~/devops-git-practice
cd ~/devops-git-practice
git init
git status
ls -a .git
cat .git/HEAD
```

| Inside `.git/` | What it is |
|---|---|
| `HEAD` | which branch I'm on right now: `ref: refs/heads/main` |
| `config` | settings for this one repo |
| `objects/` | every saved version of every file, compressed. This is the history |
| `refs/` | branches and tags, each one points to a commit |
| `hooks/` | sample scripts Git can run before or after a commit |
| `index` | the staging area. It only appears after the first `git add` |

![git init](Screenshot/02-init.png)

`git init` created `.git/` in `/home/rax-linux/devops-git-practice`. `git status` says `On branch main` and `No commits yet`, so the default branch setting worked. `.git/` has `HEAD`, `config`, `objects`, `refs`, `hooks` and a few more, but no `index` yet because nothing is staged. `HEAD` points to `refs/heads/main`.

---

## Task 3 and 4: git-commands.md and the first commit

I wrote the file in 4 parts, one part per commit. Part 1 is the Setup & Config table:

```bash
git status
git add git-commands.md
git status
git commit -m "Add setup and config commands"
git log
```

| Command | What it does |
|---|---|
| `git status` before `add` | the file is "Untracked", Git sees it but doesn't track it |
| `git add` | moves it into the staging area: "Changes to be committed" |
| `git commit -m` | saves the staged file as a commit with my message |
| `git log` | shows the commit: hash, my name and email, date, message |

![first commit](Screenshot/03-first-commit.png)

Before `git add` the file was under `Untracked files` in red. After it, `Changes to be committed: new file: git-commands.md` in green. The commit says `(root-commit) 0f913bd`, the very first commit, with 16 lines added. `git log` shows the full hash, my name and email, the date and the message.

---

## Task 5: More changes, more history

For each next part: add it to the file, look at what changed, stage, commit.

```bash
git diff                   # what changed, not staged yet
git add git-commands.md
git diff --staged          # what will go into the commit
git commit -m "Add basic workflow commands"
```

A message says what the commit does, in a few words, starting with a verb. "update" or "fix" alone says nothing a month later.

![more commits](Screenshot/04-more-commits.png)

`git diff` shows the new Basic Workflow lines in green with a `+`. The line `@@ -14,3 +14,12 @@` means: in the old file 3 lines starting at line 14, in the new file 12 lines starting at line 14, so 9 new lines. The commit `b4cef6e` says the same: `9 insertions(+)`.

### Where it went wrong

![two commands joined](Screenshot/04b-more-commits.png)

I pasted the next part right after the commit line, and the Enter between them was missing. Bash read both as one command:

```
git commit -m "Add viewing changes commands"cat >> git-commands.md <<'EOF'
```

That did 3 things I didn't want:
- the commit message became `Add viewing changes commandscat`
- `>> git-commands.md` sent git's own output into my file: `[main ffef47b] ...` and `1 file changed, 11 insertions(+)`
- the Undoing Changes text went into git, not into the file

So commit 4, `Add commands to undo changes`, didn't contain the undo commands at all, only those 2 lines of git output. I also tried `git restore --staged` there: after it `git status -s` showed ` M`, modified but not staged anymore, and `git add` staged it again.

### Fixing it

![remove the junk](Screenshot/04c-fix.png)

`tail -n 3` showed the 2 junk lines at the end of the file. `sed -i '/^\[main /d; /^ 1 file changed/d'` deleted exactly those 2 lines, and the second `tail` ends with my table again.

![fix commit](Screenshot/04c-fix1.png)

Then I added the Undoing Changes part properly. `git diff` shows the 2 junk lines in red with `-` and the new section in green with `+`. Commit `5707644`: `6 insertions(+), 2 deletions(-)`.

```bash
git log --oneline
git show --stat HEAD
```

![history](Screenshot/05-log.png)

| # | Hash | Message | What really went in |
|---|---|---|---|
| 1 | `0f913bd` | Add setup and config commands | Setup & Config |
| 2 | `b4cef6e` | Add basic workflow commands | Basic Workflow |
| 3 | `ffef47b` | Add viewing changes commandscat | Viewing Changes, with `cat` stuck to the message |
| 4 | `228788c` | Add commands to undo changes | only 2 lines of git output |
| 5 | `5707644` | Remove pasted git output and add undo commands | the fix |

The mistake is still in the history, and that's fine. Git doesn't hide what happened, the fix is a new commit on top. Old commits can be rewritten, but that comes later in the challenge and only makes sense before they are pushed.

---

## Task 6: The Git workflow in my own words

**1. What is the difference between `git add` and `git commit`?**

`git add` puts a change in a waiting area, the staging area. `git commit` takes everything in that area and saves it for good as one snapshot with a message. Add means "this goes in", commit means "save it now".

**2. What does the staging area do? Why doesn't Git just commit directly?**

It lets me choose what goes into a commit. If I changed 3 files but only 2 belong together, I stage those 2 and commit them, and the 3rd gets its own commit with its own message. It's also my last check: `git diff --staged` shows exactly what I'm about to save. If Git committed directly, every commit would be "everything I touched", and the history would be hard to read.

**3. What information does `git log` show?**

For every commit, newest first: the hash (the commit's ID), the author's name and email, the date, and the message. `git log --oneline` shows only a short hash and the message.

**4. What is the `.git/` folder and what happens if you delete it?**

`.git/` is the repository itself: every commit, the branches, the settings and the staging area. The files I see in the folder are only the current version. If I delete `.git/`, my files stay, but all the history is gone and Git doesn't know the folder anymore. There is no undo, unless the repo was pushed somewhere.

I tried it on a copy, not on my real repo:

```bash
cp -r ~/devops-git-practice /tmp/git-test
rm -rf /tmp/git-test/.git
cd /tmp/git-test
git status
ls
cd ~ && rm -rf /tmp/git-test
```

![delete .git](Screenshot/06-delete-git.png)

Without `.git/`, `git status` says `fatal: not a git repository`, but `ls` still shows `git-commands.md`. The file survived, the history didn't.

**5. Working directory, staging area and repository: what's the difference?**

| Area | What it is | How I look at it |
|---|---|---|
| Working directory | the files on disk that I edit | `git status`, `git diff` |
| Staging area | the changes I've picked for the next commit | `git diff --staged` |
| Repository | the saved commits, inside `.git/` | `git log` |

A change moves from left to right: I edit a file (working directory), `git add` it (staging area), `git commit` it (repository).

---

## What I Learned

- Git has 3 places: the working directory where I edit, the staging area where I pick what goes in, and the repository where commits are saved. `git add` moves a change to staging, `git commit` saves it
- `git status` always tells me where things are and what to do next. Reading it is faster than guessing
- Small commits with clear messages make the history readable: I can see what changed and when
- Git keeps mistakes in the history. My commits 3 and 4 are wrong, and commit 5 fixes them on top instead of hiding them
- When pasting several commands, one missing Enter joins two lines into one command. Mine glued `cat` onto a commit message and wrote git's output into my file. I paste one block at a time now
- Git on Windows and Git in WSL are separate, with separate settings. My WSL one had no name or email until today
