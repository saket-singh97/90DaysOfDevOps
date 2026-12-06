# GitHub CLI: Manage GitHub from the Terminal (Day 26)

Ubuntu 22.04 (WSL2). I already met `gh` on Day 23, when it fixed my "Repository not found" push. Today I used it properly.

---

## Task 1: Install and log in

Ubuntu's own `gh` was version 2.4.0 from 2022, too old for some commands of this day (`gh search`, `--add-readme`). So I added GitHub's own package source and installed the latest:

```bash
sudo mkdir -p -m 755 /etc/apt/keyrings
wget -qO- https://cli.github.com/packages/githubcli-archive-keyring.gpg | sudo tee /etc/apt/keyrings/githubcli-archive-keyring.gpg > /dev/null
sudo chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" | sudo tee /etc/apt/sources.list.d/github-cli.list > /dev/null
sudo apt update
sudo apt install -y gh
gh --version
gh auth status
```

| Line | What it does |
|---|---|
| `wget ... keyring.gpg` | downloads GitHub's signing key, so apt can check the package is really from GitHub |
| `echo "deb ..." \| sudo tee ...list` | adds GitHub's package source to apt |
| `sudo apt update` / `install` | reads the new source and installs the latest `gh` |
| `gh auth status` | shows which account is logged in. My Day 23 login was still there |

![install](Screenshot/01-install.png)

`Unpacking gh (2.106.1) over (2.4.0+dfsg1-2)`: the old version was replaced, not installed next to it. `gh auth status` shows I'm still logged in as `saket-singh97` with the scopes `gist`, `read:org`, `repo` and `workflow`. The token itself is hidden with stars.

**What login methods does `gh` support?**
- the browser: `gh auth login` shows a one-time code, I enter it on `github.com/login/device`. That's what I did on Day 23
- a token: `gh auth login --with-token` reads a personal access token, or the `GH_TOKEN` variable is set. That's the way for scripts and CI, where nobody can click
- for Git itself `gh` can use HTTPS or SSH, and `gh auth setup-git` lets normal `git push` use the `gh` login

---

## Task 2: Repositories

```bash
cd ~
gh repo create gh-cli-test --public --add-readme --description "Day 26 gh test"
gh repo list --limit 5
gh repo view saket-singh97/gh-cli-test
gh repo clone saket-singh97/gh-cli-test
ls gh-cli-test
BROWSER=explorer.exe gh repo view saket-singh97/gh-cli-test --web
```

WSL has no browser of its own. `BROWSER=explorer.exe` tells `gh` to hand the link to Windows, which opens it in my normal browser.

![repo](Screenshot/02-repo.png)

`gh repo create` made the repo with a README in one line, and `gh repo list` shows it on top of my list. `gh repo view` prints the description and the README right in the terminal, `gh repo clone` needed only `owner/name`, and the clone has the `README.md`.
With `--web`, `gh` printed `Opening ... in your browser`, then `exit status 1`. `explorer.exe` ends with code 1 even when it does its job, and `gh` just passes that on.

Deleting needs one extra permission, `delete_repo`, that a normal login doesn't have:

```bash
gh auth refresh -h github.com -s delete_repo
gh repo delete saket-singh97/gh-cli-test --yes
rm -rf ~/gh-cli-test
gh repo list --limit 5
```

![repo delete](Screenshot/03-repo-delete.png)

`gh auth refresh` showed a one-time code. Opening the browser from WSL failed (`xdg-open ... not found`), so I entered the code on `github.com/login/device` myself, and it said `Authentication complete`. With the new `delete_repo` scope, `gh repo delete` worked: `Deleted repository saket-singh97/gh-cli-test`. My repo count went from 10 to 9.

---

## Task 3: Issues

On my practice repo from Days 22 to 25:

```bash
cd ~/devops-git-practice
gh issue create --title "Test issue for Day 26" --body "Opened from the terminal, will close it from the terminal." --label documentation
gh issue create --title "Add gh commands to git-commands.md" --body "Day 26: add the GitHub CLI commands I used." --label documentation
gh issue list
gh issue view 1
gh issue close 1 --comment "Closing from the terminal"
gh issue list
```

![issues](Screenshot/04-issues.png)

Both issues were created with the `documentation` label and a link each, `/issues/1` and `/issues/2`. `gh issue view 1` shows the issue in the terminal: open, by me, 0 comments. After `gh issue close 1 --comment ...`, `gh issue list` only shows #2.

**How could `gh issue` be used in a script?**
A nightly job checks disk space or a backup and, if it fails, runs `gh issue create --title "Backup failed on server1" --body "$(tail -20 backup.log)" --label bug`. Then the problem lands in the team's issue list instead of a log nobody reads. `gh issue list --json number,title` gives JSON a script can read, for example to count open bugs.

---

## Task 4: Pull requests

The change for this pull request is the new GitHub CLI section of `git-commands.md`. Its body says `Closes #2`, so merging it also closes issue 2.

```bash
git switch main
git pull
git switch -c add-gh-commands
cp "/mnt/s/Devops Training/90DaysOfDevOps/2026/day-26/git-commands.md" .
git add git-commands.md
git commit -m "Add GitHub CLI commands"
git push -u origin add-gh-commands
gh pr create --title "Add GitHub CLI commands" --body "Day 26: the gh commands I used today. Closes #2"
gh pr list
gh pr view
```

![pr create](Screenshot/05-pr-create.png)

The pull request got number `#3`, not `#1`: issues and pull requests share the same numbers in a repo. `gh pr view` shows it's open, wants to merge 1 commit from `add-gh-commands` into `main`, `+29 -0`, and `No checks`, because this repo has no GitHub Actions yet.

```bash
gh pr merge --squash --delete-branch
git log --oneline -3
gh issue list --state closed
```

![pr merge](Screenshot/06-pr-merge.png)

`Squashed and merged pull request #3`. `gh` then pulled `main` (`Fast-forward`), deleted the branch both on my machine and on GitHub, and switched me back to `main`. The commit on `main` is `6890501 Add GitHub CLI commands (#3)`, and `gh issue list --state closed` now shows #2 as well: `Closes #2` closed it.

**Which merge methods does `gh pr merge` support?**
The same 3 as GitHub's button: `--merge` (a merge commit), `--squash` (all commits as one, Day 24) and `--rebase` (the commits put on top of main one by one). `--delete-branch` also deletes the branch afterwards, and `--auto` merges by itself once the required checks pass.

**How would I review someone else's pull request with `gh`?**
`gh pr checkout <number>` puts their branch on my machine so I can run it, `gh pr diff <number>` shows the changes, and `gh pr review <number>` with `--approve`, `--request-changes -b "..."` or `--comment -b "..."` sends the review.

---

## Task 5: GitHub Actions, a first look

My practice repo has no workflows yet, so I looked at Argo CD again:

```bash
gh workflow list --repo argoproj/argo-cd
gh run list --repo argoproj/argo-cd --limit 5
gh run view $(gh run list --repo argoproj/argo-cd --limit 1 --json databaseId --jq '.[0].databaseId') --repo argoproj/argo-cd
```

The last line takes the id of the newest run from `gh run list` and shows that run.

![runs](Screenshot/07-runs.png)

Argo CD has around 30 workflows. Two of them are called `Cherry Pick` and `Cherry Pick Single`, the automation behind the `temp-cherry-pick` branches I found on Day 25. `gh run list` shows Renovate, a bot that updates dependencies, running on `master` every hour on a `schedule`. `gh run view` shows that run's single job, `Run Renovate`, which took 3m11s.

**How are `gh run` and `gh workflow` useful in CI/CD?**
`gh workflow run deploy.yml` starts a workflow from the terminal or from another pipeline. `gh run watch` follows a run live until it finishes, and `gh run view --log-failed` shows only the logs of the failed step, without clicking through the website.

---

## Task 6: Useful gh tricks

```bash
cd ~/devops-git-practice
gh api user --jq .login
gh search repos "devops roadmap" --limit 3
gh alias set prs 'pr list --state all'
gh prs
gh release create v1.0 --title "Day 26 release" --notes "First release of my Git practice repo"
gh release list
gh gist create --public --desc "Day 26 test gist" welcome.txt
```

| Command | What I got out of it |
|---|---|
| `gh api user --jq .login` | any GitHub API call with my login already attached, `--jq` picks one field |
| `gh search repos` | GitHub search without the website |
| `gh alias set prs ...` | my own shortcut: `gh prs` now lists all my pull requests |
| `gh release create` | a release with a tag, `v1.0` of my practice repo |
| `gh gist create` | a file shared as a gist, gives back a link |

![tricks](Screenshot/08-tricks.png)

`gh api user --jq .login` printed `saket-singh97`. The search found 652 repos for "devops roadmap". `gh prs` worked as my own command, `v1.0` is now the latest release of my practice repo, and the gist got its own link on `gist.github.com`.

All of these are in [git-commands.md](git-commands.md), in the new GitHub CLI section.

---

## What I Learned

- `gh` does in the terminal what I used to click on GitHub: repos, issues, pull requests, releases, gists
- Ubuntu's own `gh` was 4 years old. GitHub's package source gave me the current version
- Some actions need an extra permission: deleting a repo only worked after `gh auth refresh -s delete_repo`
- Issues and pull requests share their numbers, and `Closes #2` in a pull request closes that issue when it's merged
- `gh pr merge --squash --delete-branch` merges, deletes the branch on both sides and updates my `main` in one command
- `--json` and `--jq` turn `gh` output into data a script can use, that's what makes it useful for automation
