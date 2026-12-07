# GitHub Profile Makeover (Day 27)

Today was about how my GitHub looks to someone who doesn't know me, a recruiter or a team lead opening my profile for the first time.

---

## Task 1: Audit, before changing anything

![before](Screenshot/01-before.png)

My profile as anyone saw it this morning. Name, location and my LinkedIn were there, but no bio, nothing on top, and no pins I had chosen. GitHub filled the space with "Popular repositories" on its own, and 2 of those 6 were forks (`90DaysOfDevOps` and `argo-cd`) that I didn't write.

I also checked my profile fields and repos from the terminal:

```bash
gh api user --jq '{name, bio, company, blog}'
gh repo list --limit 20
```

| Question | Before |
|---|---|
| Profile picture professional? | a real photo with my face clearly visible, but a casual outdoor one, not a work photo |
| Bio filled in, says what I do? | no, the bio was empty. LinkedIn was already linked in the profile fields |
| Pinned repos relevant, or random forks? | nothing was pinned. GitHub showed its own "Popular repositories", including the `argo-cd` fork from Day 25 and `devops-git-practice` with no description |
| Repos have descriptions? | 5 of my 7 public repos had none, only the 2 forks had one, copied from the original |
| Would a recruiter understand what I'm working on? | no. Nothing said I'm learning DevOps, and my real work was hidden between a test fork from Day 23 and repos without a word of description |

---

## Task 2: Profile README

A repo with the same name as my username, `saket-singh97/saket-singh97`, is special: its README shows on top of my profile. I kept it short: who I am, what I'm doing now, my tools, 4 repos to start with, and where to find me. No badge wall.

The text I used is in [profile-README.md](profile-README.md).

```bash
cd ~
gh repo create saket-singh97 --public --add-readme --description "My GitHub profile"
gh repo clone saket-singh97/saket-singh97
cd saket-singh97
cp "/mnt/s/Devops Training/90DaysOfDevOps/2026/day-27/profile-README.md" README.md
git add README.md
git commit -m "Add profile README"
git push
```

![profile readme](Screenshot/02-profile-readme.png)

`gh repo create ... --add-readme` made the special repo with GitHub's default README, so my commit shows `rewrite README.md (99%)`: my text replaced theirs. The first version still had a placeholder instead of my LinkedIn link, which I fixed in a second commit.

![linkedin fix](Screenshot/02b-linkedin-fix.png)

I copied the fixed file over and committed with `git commit -am`. I ran the commit twice by mistake: the first made `dfffeee`, the second only said `nothing to commit` and `ahead of 'origin/main' by 1 commit`, which is Git telling me the fix exists locally but isn't on GitHub yet. `git push` sent it, `0482376..dfffeee main -> main`.

---

## Task 3: Organize the repos

### shell-scripts

All my scripts from Days 16 to 20 in one repo, in 5 folders by topic, with a README that says what each script does: [shell-scripts-README.md](shell-scripts-README.md).

```bash
D="/mnt/s/Devops Training/90DaysOfDevOps/2026"
mkdir -p ~/shell-scripts && cd ~/shell-scripts
mkdir 01-basics 02-loops-and-arguments 03-functions-and-strict-mode 04-backup-and-log-rotation 05-log-analyzer
cp "$D"/day-16/*.sh 01-basics/
cp "$D"/day-17/*.sh 02-loops-and-arguments/
cp "$D"/day-18/*.sh 03-functions-and-strict-mode/
cp "$D"/day-19/*.sh 04-backup-and-log-rotation/
cp "$D"/day-20/log_analyzer.sh 05-log-analyzer/
cp "$D"/day-27/shell-scripts-README.md README.md
printf '*.log\n*.tmp\n*.tar.gz\n.env\n' > .gitignore
sed -i 's/\r$//' */*.sh
chmod +x */*.sh
git init -b main
git add .
git commit -m "Add my shell scripts from 90 Days of DevOps, Days 16 to 20"
gh repo create shell-scripts --public --description "Bash scripts from my 90 Days of DevOps challenge: loops, functions, backups, log rotation, log analysis" --source=. --remote=origin --push
```

- `sed -i 's/\r$//'` removes Windows line endings, the Day 20 `^M` lesson
- `chmod +x` before `git add`, so Git stores the scripts as runnable
- `.gitignore` keeps logs, test backups and `.env` files out
- I left out `sample_logs_generator.sh` from Day 20, it's part of the challenge, not my script

![shell scripts](Screenshot/03-shell-scripts.png)

`gh repo create ... --source=. --push` created the repo and pushed in one step. 23 scripts in 5 folders, plus the README and `.gitignore`. Git stored them as `100755`, runnable, because of the `chmod +x` before `git add`.

### devops-notes

My two cheat sheets that have no screenshots, plus links to the Linux and networking notes that do: [devops-notes-README.md](devops-notes-README.md).

```bash
mkdir -p ~/devops-notes/shell ~/devops-notes/git && cd ~/devops-notes
cp "$D"/day-21/shell_scripting_cheatsheet.md shell/
cp "$D"/day-26/git-commands.md git/
cp "$D"/day-27/devops-notes-README.md README.md
printf '.DS_Store\n*.tmp\n.env\n' > .gitignore
git init -b main
git add .
git commit -m "Add shell scripting and Git cheat sheets"
gh repo create devops-notes --public --description "My DevOps cheat sheets and notes: shell scripting, Git, GitHub CLI, Linux" --source=. --remote=origin --push
```

![devops notes](Screenshot/04-devops-notes.png)

The same in one go: `shell/shell_scripting_cheatsheet.md`, `git/git-commands.md`, the README and a `.gitignore`, with a description on GitHub from the first second.

### python-scripts

Not yet. The challenge hasn't had any Python so far, Days 1 to 26 were Linux, shell and Git. An empty repo would only be noise on my profile, so I'll create it when I write my first Python script.

### Descriptions for the rest

```bash
gh repo edit saket-singh97/devops-git-practice --description "Where I practise Git: branches, merges, rebase, stash, cherry-pick, reset, revert and pull requests"
```

```bash
gh repo edit saket-singh97/DOTNET-Core-CRUD-API-Dockerized-with-SQL-Server --description "CRUD REST API in .NET with SQL Server, running in Docker"
gh repo edit saket-singh97/ContactsAPI --description "Contacts REST API built with ASP.NET"
gh repo edit saket-singh97/E-Learning-System --description "E-learning platform built with Laravel"
```

### Bio

```bash
gh api -X PATCH user -f bio="Developer learning DevOps in public | .NET, Laravel, Linux, Bash, Git, Docker"
```

The first try failed with `HTTP 404` and `This API operation needs the "user" scope`. Same lesson as deleting a repo on Day 26: changing my profile needs its own permission. After `gh auth refresh -h github.com -s user` (device code typed in by hand again, WSL can't open a browser) the same command printed the new bio.

---

## Task 4: Pinned repos

Pinned from the profile page with "Customize your pins". I checked the result from the terminal:

```bash
gh api graphql -f query='{user(login:"saket-singh97"){pinnedItems(first:6){nodes{... on Repository{name}}}}}'
```

| Pin | Why |
|---|---|
| `90DaysOfDevOps` | the whole challenge, every day with notes and screenshots |
| `shell-scripts` | my Bash scripts in one place, the code someone can actually run |
| `devops-notes` | my cheat sheets, shows how I write things down |
| `devops-git-practice` | the real repo behind my Git days, branches, PRs and all |
| `E-Learning-System` | my Laravel project, the app work I did before DevOps |

I pinned 5, not 6. The free slot is for my next DevOps project, and my .NET APIs are still right there in the repo list.

---

## Task 5: Clean up

- Deleted `Hello-World`, my fork of `octocat/Hello-World` from Day 23. It was only there to practise clone vs fork, and on my profile it looked like my own "first repository".

```bash
gh repo delete saket-singh97/Hello-World --yes
```

### Secrets check

I searched the history of my public repos for anything that looks like a password or key:

```bash
git log --all -p | grep -iE "^\+.*(password|secret|api[_-]?key|token|BEGIN .*PRIVATE KEY)"
```

- `E-Learning-System` and `ContactsAPI`: only code that generates secrets and .NET config lines, no real values
- `DOTNET-Core-CRUD-API-Dockerized-with-SQL-Server`: a commented-out SQL Server connection string with the `sa` user and its password. It's a local development database, but the password is public in the history

What I learned from it:

- Deleting the line in a new commit doesn't hide it. The old commit still has it, and anyone can clone the repo and read the history
- The real fix is to change that password wherever it's used. Once a secret is public, treat it as burned
- Cleaning the history (`git filter-repo`) only matters after the password is changed, and it rewrites every commit hash
- From now on connection strings go in environment variables or .NET user secrets, never in a file I commit

---

## Task 6: Before and after

| | Before | After |
|---|---|---|
| Top of profile | nothing | profile README: who I am, what I'm doing, where to start |
| Bio | empty | "Developer learning DevOps in public \| .NET, Laravel, Linux, Bash, Git, Docker" |
| Pins | GitHub's "Popular repositories", 2 of them forks | 5 repos I chose |
| Descriptions | 5 of 7 repos had none | every public repo has one |
| Scripts and notes | spread over day folders | their own repos, `shell-scripts` and `devops-notes` |
| Test fork | `Hello-World` from Day 23 | deleted |

The 3 changes that matter most:

1. **Profile README.** It's the first thing anyone sees. Before, a visitor had to guess what I do from repo names. Now the first line says it.
2. **Pins I chose.** "Popular" only means most stars, and my most visible repos were forks of other people's work. Now the top of my profile is what I picked: my notes, my scripts, my projects.
3. **Descriptions and bio.** One line per repo is enough for someone to decide whether to click. Without it, `devops-git-practice` and `DOTNET-Core-CRUD-API-Dockerized-with-SQL-Server` were just names.

The biggest lesson wasn't about looks, though. A password sitting in the history of a public repo is something I would never have found if I hadn't looked at my profile the way a stranger would.
