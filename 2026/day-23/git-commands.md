# My Git Commands

My own Git reference, started on Day 22 of #90DaysOfDevOps. I add new commands here as I learn them, one commit per update.

## Setup & Config

| Command | What it does | Example |
|---|---|---|
| `git --version` | shows which Git is installed | `git --version` |
| `git config --global user.name "<name>"` | the name stamped on every commit | `git config --global user.name "Saket Singh"` |
| `git config --global user.email "<email>"` | the email stamped on every commit | `git config --global user.email "me@example.com"` |
| `git config --global init.defaultBranch main` | new repos start on `main` instead of `master` | `git config --global init.defaultBranch main` |
| `git config --global --list` | shows all my global settings | `git config --global --list` |
| `git config --list --show-origin` | every setting and the file it comes from | `git config --list --show-origin` |
| `git init` | turns the current folder into a Git repo, creates `.git/` | `git init` |
| `git <command> --help` | opens the manual for a command | `git log --help` |
## Basic Workflow

| Command | What it does | Example |
|---|---|---|
| `git status` | what changed, what's staged, which branch I'm on | `git status` |
| `git status -s` | the same in short form, one line per file | `git status -s` |
| `git add <file>` | stages a file for the next commit | `git add git-commands.md` |
| `git add .` | stages every change in this folder | `git add .` |
| `git commit -m "<message>"` | saves everything staged as one commit | `git commit -m "Add basic workflow commands"` |
## Viewing Changes

| Command | What it does | Example |
|---|---|---|
| `git diff` | changes I haven't staged yet | `git diff` |
| `git diff --staged` | changes that are staged and go into the next commit | `git diff --staged` |
| `git log` | full history: hash, author, date, message | `git log` |
| `git log --oneline` | one line per commit | `git log --oneline` |
| `git log --oneline --graph --all` | history with branches drawn as lines | `git log --oneline --graph --all` |
| `git log --stat` | which files each commit changed | `git log --stat` |
| `git show <hash>` | one commit with its full diff | `git show HEAD` |
## Undoing Changes

| Command | What it does | Example |
|---|---|---|
| `git restore <file>` | throws away my unstaged edits in a file, there is no undo | `git restore git-commands.md` |
| `git restore --staged <file>` | unstages a file, my edits stay on disk | `git restore --staged git-commands.md` |

## Branching

| Command | What it does | Example |
|---|---|---|
| `git branch` | lists my local branches, `*` marks the one I'm on | `git branch` |
| `git branch -a` | local branches and the ones on GitHub (`remotes/origin/...`) | `git branch -a` |
| `git branch -vv` | each branch with its last commit and the GitHub branch it tracks | `git branch -vv` |
| `git branch <name>` | creates a branch at the current commit, but doesn't move me there | `git branch feature-1` |
| `git switch <name>` | moves me to another branch | `git switch feature-1` |
| `git switch -c <name>` | creates a branch and moves me there in one step | `git switch -c feature-2` |
| `git checkout <name>` | the older way to switch. It also restores files, so `switch` is clearer | `git checkout feature-1` |
| `git branch --show-current` | prints only the name of the branch I'm on | `git branch --show-current` |
| `git branch -d <name>` | deletes a branch, but only if its work is already merged | `git branch -d feature-2` |
| `git branch -D <name>` | deletes a branch even if its commits would be lost | `git branch -D old-idea` |

## Remotes (GitHub)

| Command | What it does | Example |
|---|---|---|
| `git remote add origin <url>` | connects my repo to one on GitHub, `origin` is the usual name | `git remote add origin https://github.com/saket-singh97/devops-git-practice.git` |
| `git remote -v` | shows the remotes and their URLs | `git remote -v` |
| `git push -u origin <branch>` | uploads a branch. `-u` remembers the link, after that `git push` is enough | `git push -u origin main` |
| `git push` | uploads new commits of the branch I'm on | `git push` |
| `git fetch` | downloads new commits from GitHub, my files stay as they are | `git fetch` |
| `git pull` | `git fetch` and then merges the new commits into my branch | `git pull` |
| `git log --oneline main..origin/main` | commits that are on GitHub but not in my `main` yet | `git log --oneline main..origin/main` |
| `git clone <url>` | downloads a whole repo with all its history | `git clone https://github.com/octocat/Hello-World.git` |
| `git remote add upstream <url>` | adds the original repo of a fork, to get its updates later | `git remote add upstream https://github.com/octocat/Hello-World.git` |
| `git push origin --delete <branch>` | deletes a branch on GitHub | `git push origin --delete feature-1` |
