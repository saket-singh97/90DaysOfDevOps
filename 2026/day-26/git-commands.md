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
| `git remote set-url origin <url>` | changes the address of `origin`, for a wrong or renamed repo | `git remote set-url origin https://github.com/saket-singh97/devops-git-practice.git` |
| `gh repo create <name> --public` | creates an empty repo on GitHub from the terminal | `gh repo create devops-git-practice --public` |
| `gh repo fork <owner/repo> --clone=false` | forks a repo into my GitHub account | `gh repo fork octocat/Hello-World --clone=false` |

## Merging

| Command | What it does | Example |
|---|---|---|
| `git merge <branch>` | brings another branch's commits into the branch I'm on | `git merge feature-login` |
| `git merge <branch> --no-edit` | merges and keeps Git's default message, without opening an editor | `git merge feature-signup --no-edit` |
| `git merge --no-ff <branch>` | always makes a merge commit, even when a fast-forward is possible | `git merge --no-ff feature-login` |
| `git merge --squash <branch>` | puts all of the branch's changes in staging as one change, I commit it myself | `git merge --squash feature-profile` |
| `git merge --abort` | gives up a merge that has conflicts and goes back to before it | `git merge --abort` |
| `git commit --no-edit` | finishes a merge after I fixed a conflict, with the default message | `git commit --no-edit` |

## Rebase

| Command | What it does | Example |
|---|---|---|
| `git rebase <branch>` | moves my branch's commits on top of the newest commit of another branch | `git rebase main` |
| `git rebase --continue` | goes on after I fixed a conflict in the middle of a rebase | `git rebase --continue` |
| `git rebase --abort` | cancels the rebase, everything goes back to how it was | `git rebase --abort` |

## Stash

| Command | What it does | Example |
|---|---|---|
| `git stash push -m "<message>"` | puts my uncommitted changes aside, the folder is clean again | `git stash push -m "half-done welcome change"` |
| `git stash list` | all saved stashes, the newest is `stash@{0}` | `git stash list` |
| `git stash pop` | puts the newest stash back and removes it from the list | `git stash pop` |
| `git stash apply stash@{n}` | puts a specific stash back and keeps it in the list | `git stash apply stash@{1}` |
| `git stash drop stash@{n}` | deletes one stash | `git stash drop stash@{0}` |
| `git stash clear` | deletes all stashes | `git stash clear` |

## Cherry-pick

| Command | What it does | Example |
|---|---|---|
| `git cherry-pick <hash>` | copies one commit from another branch onto the branch I'm on | `git cherry-pick 48edc62` |
| `git cherry-pick <branch>~1` | the same, for the commit one before that branch's last commit | `git cherry-pick feature-hotfix~1` |
| `git cherry-pick --abort` | cancels a cherry-pick that has conflicts | `git cherry-pick --abort` |

## Reset & Revert

| Command | What it does | Example |
|---|---|---|
| `git reset --soft HEAD~1` | undoes the last commit, its changes stay staged | `git reset --soft HEAD~1` |
| `git reset --mixed HEAD~1` | undoes the last commit, its changes stay in my files but unstaged. Same as `git reset HEAD~1` | `git reset --mixed HEAD~1` |
| `git reset --hard HEAD~1` | undoes the last commit and throws its changes away. Only for commits that aren't pushed | `git reset --hard HEAD~1` |
| `git reflog` | every place `HEAD` has been, even after a reset. The way back to "lost" commits | `git reflog -5` |
| `git reset --hard HEAD@{1}` | goes back to where `HEAD` was one step ago, undoes a bad reset | `git reset --hard HEAD@{1}` |
| `git revert <hash>` | makes a new commit that undoes an old one. Safe for pushed commits | `git revert --no-edit 2397e0a` |

## GitHub CLI (gh)

| Command | What it does | Example |
|---|---|---|
| `gh auth login` | logs `gh` in to GitHub, through the browser or a token | `gh auth login` |
| `gh auth status` | shows which account is logged in | `gh auth status` |
| `gh auth refresh -s <scope>` | adds a permission to the login, for example to delete repos | `gh auth refresh -h github.com -s delete_repo` |
| `gh repo create <name> --public --add-readme` | creates a repo on GitHub that already has a README | `gh repo create gh-cli-test --public --add-readme` |
| `gh repo clone <owner/repo>` | clones a repo, shorter than the full URL | `gh repo clone saket-singh97/gh-cli-test` |
| `gh repo view <owner/repo>` | shows a repo's description and README | `gh repo view saket-singh97/gh-cli-test` |
| `gh repo view --web` | opens the repo in the browser | `BROWSER=explorer.exe gh repo view --web` |
| `gh repo list` | lists my repos | `gh repo list --limit 10` |
| `gh repo delete <owner/repo> --yes` | deletes a repo on GitHub, there is no undo | `gh repo delete saket-singh97/gh-cli-test --yes` |
| `gh issue create` | opens an issue with a title, body and label | `gh issue create --title "..." --body "..." --label documentation` |
| `gh issue list` | lists open issues, `--state closed` for closed ones | `gh issue list` |
| `gh issue view <n>` | shows one issue | `gh issue view 1` |
| `gh issue close <n>` | closes an issue, optionally with a comment | `gh issue close 1 --comment "Done"` |
| `gh pr create` | opens a pull request from the branch I'm on | `gh pr create --title "..." --body "Closes #2"` |
| `gh pr list` | lists open pull requests | `gh pr list` |
| `gh pr view` | shows a pull request, its status and checks | `gh pr view` |
| `gh pr merge --squash --delete-branch` | merges the pull request and deletes its branch | `gh pr merge --squash --delete-branch` |
| `gh run list --repo <owner/repo>` | GitHub Actions runs of a repo | `gh run list --repo argoproj/argo-cd --limit 5` |
| `gh workflow list --repo <owner/repo>` | the workflows a repo has | `gh workflow list --repo argoproj/argo-cd` |
| `gh api <path>` | calls the GitHub API directly | `gh api user --jq .login` |
| `gh search repos "<words>"` | searches GitHub repos from the terminal | `gh search repos "devops roadmap" --limit 3` |
| `gh alias set <name> '<command>'` | makes a shortcut for a gh command | `gh alias set prs 'pr list'` |
| `gh release create <tag>` | creates a release with a tag | `gh release create v1.0 --title "..." --notes "..."` |
| `gh gist create <file>` | uploads a file as a gist | `gh gist create --public welcome.txt` |
