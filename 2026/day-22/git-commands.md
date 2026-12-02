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
