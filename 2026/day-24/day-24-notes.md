# Advanced Git: Merge, Rebase, Stash & Cherry-pick (Day 24)

Git 2.34.1 on Ubuntu 22.04 (WSL2). Same practice repo, `~/devops-git-practice`, starting on `main`.

Two settings first, so Git never drops me into an editor I don't know:

```bash
cd ~/devops-git-practice
git config --global core.editor nano
git switch main
git status
```

Every file below is a small text file made with `echo`, the content doesn't matter, the history does.

---

## Task 1: Merge

### Fast-forward

```bash
git switch -c feature-login
echo "login page" > login.txt
git add login.txt
git commit -m "Add login page"
echo "login button" >> login.txt
git commit -am "Add login button"
git switch main
git merge feature-login
git log --oneline --graph -4
```

`git commit -am` stages the files Git already tracks and commits in one step. It doesn't pick up new files, that's why the first commit needs `git add`.

![fast-forward](Screenshot/01-fast-forward.png)

`git merge` said `Updating 7431fdd..90fdaf4` and `Fast-forward`. No new commit was made: in the graph `main` and `feature-login` both sit on `90fdaf4`, in one straight line.

### Merge commit

This time `main` also gets a commit before the merge:

```bash
git switch -c feature-signup
echo "signup page" > signup.txt
git add signup.txt
git commit -m "Add signup page"
git switch main
echo "notes on main" > main-notes.txt
git add main-notes.txt
git commit -m "Add main notes"
git merge feature-signup --no-edit
git log --oneline --graph -5
```

`--no-edit` keeps Git's default message `Merge branch 'feature-signup'` instead of opening an editor for it.

![merge commit](Screenshot/02-merge-commit.png)

`main` got `1ba3edf` while the branch had `2eaffa8`, so Git said `Merge made by the 'ort' strategy` (ort is Git's default way of merging) and made the new commit `c13e869`. The graph shows the 2 lines split (`|\`) and join again (`|/`).

### A merge conflict on purpose

The same line of the same file, changed differently on two branches:

```bash
echo "Welcome" > welcome.txt
git add welcome.txt
git commit -m "Add welcome file"
git switch -c conflict-demo
echo "Welcome from the feature branch" > welcome.txt
git commit -am "Change welcome on feature"
git switch main
echo "Welcome from main" > welcome.txt
git commit -am "Change welcome on main"
git merge conflict-demo
git status -s
cat welcome.txt
```

![conflict](Screenshot/03-conflict.png)

`CONFLICT (content): Merge conflict in welcome.txt`. `git status -s` shows `UU`: changed on both sides, not merged yet. In the file, the part between `<<<<<<< HEAD` and `=======` is main's version, the part between `=======` and `>>>>>>> conflict-demo` is the branch's.

Fixing it: I write the line I want, without the markers, then add and commit:

```bash
echo "Welcome from main and from the feature branch" > welcome.txt
git add welcome.txt
git commit --no-edit
git log --oneline --graph -5
```

![conflict fixed](Screenshot/03b-conflict-fixed.png)

After writing the line I wanted, `git add` marked the conflict as solved and `git commit --no-edit` made the merge commit `2b80a7c` with the default message `Merge branch 'conflict-demo'`.

**What is a fast-forward merge?**
`main` had no new commits since the branch was made, so Git only moves the `main` pointer forward to the branch's last commit. No new commit is made and the history stays one straight line.

**When does Git create a merge commit instead?**
When both branches got new commits after they split. Git can't just move a pointer, so it makes a new commit with two parents that joins the two lines.

**What is a merge conflict?**
Both branches changed the same line of the same file in different ways. Git can't choose, so it stops and writes both versions into the file between `<<<<<<<`, `=======` and `>>>>>>>`. I decide what the line should be, remove the markers, `git add` and commit. `git merge --abort` cancels the whole merge instead.

---

## Task 2: Rebase

```bash
git switch -c feature-dashboard
echo "dashboard" > dashboard.txt
git add dashboard.txt
git commit -m "Add dashboard"
echo "dashboard chart" >> dashboard.txt
git commit -am "Add dashboard chart"
git switch main
echo "main moves ahead" >> main-notes.txt
git commit -am "Update main notes"
git log --oneline --graph main feature-dashboard -5
```

`main feature-dashboard` in the log shows only those 2 branches, so the other test branches don't clutter the graph.

![before rebase](Screenshot/04-rebase-before.png)

Before the rebase the 2 lines split at `2b80a7c`: `main` has `52b5e17`, the branch has `bb6d3cc` and `fa00d96`.

```bash
git switch feature-dashboard
git rebase main
git log --oneline --graph main feature-dashboard -4
git switch main
git merge feature-dashboard
```

![after rebase](Screenshot/04b-rebase-after.png)

After `git rebase main` it's one straight line. My 2 commits now sit on top of `52b5e17` with new hashes: `bb6d3cc` became `9b606a2` and `fa00d96` became `0eba586`. Same changes, new commits. Because the branch was now directly ahead of `main`, the merge was a `Fast-forward`, no merge commit needed.

**What does rebase do to my commits?**
It takes my branch's commits and replays them one by one on top of the newest commit of `main`. They come out as new commits with new hashes, the old ones are dropped.

**How is the history different from a merge?**
A merge keeps the fork and adds a commit that joins it. A rebase gives one straight line, as if I had started the branch after `main`'s newest commit.

**Why never rebase commits that were pushed and shared?**
Rebase replaces commits with new ones. Anyone who already has the old commits now has a different history than mine, and to push my version I'd need `--force`, which can wipe out their work. My `commandscat` commit from Day 22 is a real example: I'd like to fix it, but it's on GitHub, so it stays.

**When rebase, when merge?**
Rebase my own branch that only I use, to bring it up to date with `main` and keep the history straight. Merge for branches other people work on too, and when the real history should stay visible.

---

## Task 3: Squash vs regular merge

### Squash

4 small commits on one branch:

```bash
git switch -c feature-profile
echo "profile" > profile.txt
git add profile.txt
git commit -m "Add profile page"
echo "profile photo" >> profile.txt
git commit -am "Add profile photo"
echo "profile bio" >> profile.txt
git commit -am "Add profile bio"
sed -i 's/photo/picture/' profile.txt
git commit -am "Fix wording"
git switch main
git merge --squash feature-profile
git status -s
git commit -m "Add profile page (squashed)"
git log --oneline -3
git branch -d feature-profile
```

![squash](Screenshot/05-squash.png)

`git merge --squash` said `Squash commit -- not updating HEAD`: `main` didn't move, the changes only landed in staging (`A  profile.txt`). My commit `c48837d` is the only one `main` got for the 4 branch commits.
`git branch -d feature-profile` then refused, `not fully merged`: Git doesn't see the 4 original commits in `main`, only a copy of their result. I deleted it with `-D`.

### Regular merge

```bash
git switch -c feature-settings
echo "settings" > settings.txt
git add settings.txt
git commit -m "Add settings page"
echo "dark mode" >> settings.txt
git commit -am "Add dark mode setting"
git switch main
git merge feature-settings
git log --oneline -4
```

![regular merge](Screenshot/05b-regular-merge.png)

The regular merge was a fast-forward, and both commits came over: `6ed3640` and `c688bde` are in `main`'s log. Squash gave `main` 1 commit for 4, the regular merge gave 2 for 2.

**What does squash merging do?**
It takes all the commits of a branch and turns them into one change in staging. I commit it myself, and `main` gets 1 commit instead of 4.

**When squash, when a regular merge?**
Squash when a branch has lots of small "fix typo" commits and only the end result matters: one feature, one commit on `main`. A regular merge when every commit means something and should stay in the history.

**What's the trade-off?**
The small steps are gone from `main`, so it's harder to find which step broke something. And Git doesn't count the branch as merged, so `git branch -d` refuses it and it has to be deleted with `-D`.

---

## Task 4: Stash

```bash
echo "half-done work" >> welcome.txt
git status -s
git switch feature-login
git stash push -m "half-done welcome change"
git status -s
git switch feature-login
echo "login fix" >> login.txt
git commit -am "Fix login"
git switch main
git stash list
git stash pop
git status -s
```

`feature-login` was made before `welcome.txt` existed, so switching there would delete my half-done file. That's why Git refuses the first switch.

![stash](Screenshot/06-stash.png)

With ` M welcome.txt` not committed, `git switch feature-login` refused: `Your local changes ... would be overwritten by checkout. Please commit your changes or stash them`. After `git stash push` the folder was clean and the switch worked. Back on `main`, `git stash list` showed `stash@{0}`, and `git stash pop` brought the change back and printed `Dropped refs/stash@{0}`.

More than one stash:

```bash
git stash push -m "stash one"
echo "second change" >> main-notes.txt
git stash push -m "stash two"
git stash list
git stash apply stash@{1}
git status -s
git stash list
git restore .
git stash clear
```

The last 2 lines clean up: `git restore .` throws away the test changes, `git stash clear` empties the list.

![stash list](Screenshot/06b-stash-list.png)

With 2 stashes, the newest is always `stash@{0}` (`stash two`). `git stash apply stash@{1}` brought back the older one, the `welcome.txt` change, and `git stash list` still shows both: apply doesn't remove anything.

**`git stash pop` vs `git stash apply`?**
Both put the stashed changes back. `pop` also removes the stash from the list, `apply` keeps it, for when I might need the same changes again.

**When would I use stash for real?**
I'm halfway through something and an urgent bug comes in on `main`: stash, switch, fix, switch back, `pop`. Also when `git pull` or a switch is blocked by changes I'm not ready to commit.

---

## Task 5: Cherry-pick

```bash
git switch -c feature-hotfix
echo "hotfix part 1" > hotfix1.txt
git add hotfix1.txt
git commit -m "Hotfix part 1"
echo "urgent fix" > hotfix2.txt
git add hotfix2.txt
git commit -m "Fix urgent bug"
echo "hotfix part 3" > hotfix3.txt
git add hotfix3.txt
git commit -m "Hotfix part 3"
git log --oneline -3
git switch main
git cherry-pick feature-hotfix~1
git log --oneline -3
ls hotfix*
```

`feature-hotfix~1` means "one commit before the last commit of `feature-hotfix`", the 2nd of 3 commits. Using its hash from `git log` does the same, if the branch really has 3 commits.

![cherry-pick](Screenshot/07-cherry-pick.png)

This went wrong. I ran the `echo` for part 3 but skipped its `git add` and `git commit`, so `feature-hotfix` had only 2 commits: `7ae36dc Hotfix part 1` and `ff459eb Fix urgent bug`. `feature-hotfix~1` counts back from the last commit, and with only 2 commits that was `Hotfix part 1`. So `main` got the wrong commit, `2397e0a Hotfix part 1`, and `ls` shows `hotfix1.txt` plus the untracked `hotfix3.txt`.
I only saw it after I had already pushed `main` (screenshot 08).

### Fixing it

The wrong commit was already on GitHub, so I didn't rewrite it, that's the same rule as for rebase. `git revert` makes a new commit that undoes an old one, and then I picked the right commit by its hash:

```bash
git switch feature-hotfix
git add hotfix3.txt
git commit -m "Hotfix part 3"
git log --oneline -3
git switch main
git revert --no-edit 2397e0a
git cherry-pick ff459eb
git log --oneline -4
ls hotfix*
git push
```

![cherry-pick fixed](Screenshot/07b-cherry-pick-fix.png)

Now `feature-hotfix` has all 3 commits, with `ff459eb Fix urgent bug` in the middle. `git revert` made `fc3e25c Revert "Hotfix part 1"`, which deleted `hotfix1.txt` again, and `git cherry-pick ff459eb` brought the right commit over as `9e9b498`, with a new hash but the same change. `ls` now shows only `hotfix2.txt`, and the push sent `e5793c3..9e9b498`.
The wrong commit `2397e0a` is still in the history, with its revert right after it. Nothing on GitHub had to be rewritten.

**What does cherry-pick do?**
It copies one commit from another branch onto the branch I'm on, as a new commit: same change, new hash.

**When would I use it in a real project?**
A bug fix was made on a feature branch, and `main` or a release branch needs that fix now, without the rest of the unfinished feature.

**What can go wrong?**
A conflict, if the code around the change is different on my branch. The same change then exists twice with different hashes, which can confuse a later merge. And if the commit depends on an earlier commit of its branch, it may not work on its own.

---

## git-commands.md

I added Merging, Rebase, Stash and Cherry-pick sections to the file in this folder and copied it into the practice repo:

```bash
cp "/mnt/s/Devops Training/90DaysOfDevOps/2026/day-24/git-commands.md" .
git diff --stat
git add git-commands.md
git commit -m "Add merge, rebase, stash and cherry-pick commands"
git push
```

![commands](Screenshot/08-commands.png)

38 new lines in `git-commands.md`, commit `e5793c3`. The push sent `7431fdd..e5793c3 main -> main`, all of today's commits on `main` at once.

---

## What I Learned

- A fast-forward only moves the pointer. A merge commit appears when both branches moved, and a conflict when both changed the same line
- Rebase gives a clean straight line, but it makes new commits with new hashes. So only on my own branches, never on something already pushed
- Squash gives `main` one tidy commit, but the small steps are gone and Git no longer sees the branch as merged
- Stash parks unfinished work so I can switch branches. `pop` takes it out of the list, `apply` leaves it there
- `feature-hotfix~1` counts back from the end of the branch, so one missing commit made it point to the wrong one. A hash always means exactly one commit
- A commit that is already pushed gets fixed with a new commit: `git revert` undoes it without rewriting anything
