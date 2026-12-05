# Git Reset vs Revert & Branching Strategies (Day 25)

Git 2.34.1 on Ubuntu 22.04 (WSL2), same practice repo `~/devops-git-practice`.

`main` is already on GitHub, so I did the reset and revert labs on their own branches, `reset-lab` and `revert-lab`. Same rule as Day 24: don't rewrite what's pushed.

---

## Task 1: git reset

### 3 commits to play with

```bash
cd ~/devops-git-practice
git switch main
git switch -c reset-lab
echo "A" > a.txt
git add a.txt
git commit -m "Commit A"
echo "B" > b.txt
git add b.txt
git commit -m "Commit B"
echo "C" > c.txt
git add c.txt
git commit -m "Commit C"
git log --oneline -3
```

![a b c](Screenshot/01-abc.png)

3 commits on `reset-lab`: `4a11174 Commit A`, `f241ff2 Commit B`, `2e266ad Commit C`. For B I first forgot `git add`, so `git commit` said `nothing added to commit but untracked files present`. A new file has to be added before its first commit.

### --soft

```bash
git reset --soft HEAD~1
git status -s
git log --oneline -2
git commit -m "Commit C"
```

`HEAD~1` means one commit back from where I am.

![soft](Screenshot/02-soft.png)

After `--soft` the branch is back on `Commit B`, and `git status -s` shows `A  c.txt`: the file is still there and still staged. A plain `git commit` made Commit C again, as `570c238`, a new hash because it's a new commit.

### --mixed

```bash
git reset --mixed HEAD~1
git status -s
git log --oneline -2
git add c.txt
git commit -m "Commit C"
```

![mixed](Screenshot/03-mixed.png)

After `--mixed` the branch is again on `Commit B`, but now `c.txt` shows as `??`, untracked. It was a new file, so unstaging it means Git doesn't track it at all anymore. The file itself is still on disk. I had to `git add` it before committing again (`3166b46`).

### --hard, and getting it back

```bash
git reset --hard HEAD~1
git status -s
ls a.txt b.txt c.txt
git log --oneline -2
```

![hard](Screenshot/04-hard.png)

`HEAD is now at f241ff2 Commit B`. `git status -s` is empty and `ls` says `c.txt: No such file or directory`: the commit and the file are both gone from my folder.

```bash
git reflog -4
git reset --hard HEAD@{1}
ls a.txt b.txt c.txt
git log --oneline -3
```

`HEAD@{1}` is where `HEAD` was one step before, the line right under the newest one in `git reflog`.

![reflog](Screenshot/04b-reflog.png)

`git reflog` still knows every step: `HEAD@{1}: commit: Commit C` is `3166b46`, the commit the hard reset dropped. `git reset --hard HEAD@{1}` went back to it, and `c.txt` came back with it. Even the earlier `570c238` from the `--soft` round is still listed at `HEAD@{3}`.

| | moves the branch back | the commit's changes | my files |
|---|---|---|---|
| `--soft` | yes | stay staged | unchanged |
| `--mixed` (default) | yes | unstaged, still in my files | unchanged |
| `--hard` | yes | gone | changed back to the older commit |

**What's the difference between `--soft`, `--mixed` and `--hard`?**
All three move the branch back. `--soft` keeps the changes staged, ready to commit again. `--mixed` keeps them in my files but not staged. `--hard` throws them away and makes my files look like the older commit.

**Which one is destructive, and why?**
`--hard`. It changes my files on disk. Work that was never committed is gone for good. The commit itself can still be found with `git reflog` for a while, but uncommitted changes never were in a commit, so nothing can bring them back.

**When would I use each one?**
- `--soft`: redo the last commit, for a better message or one more file
- `--mixed`: undo a commit and choose again what goes into it
- `--hard`: throw away a local experiment completely

**Should I ever reset commits that are already pushed?**
Not on a branch other people use. Reset takes commits out of the branch, but they are already in other people's copies and on GitHub. Pushing my version would need `--force`, and their history would no longer match. For pushed commits I use `git revert`, like I did for the wrong cherry-pick on Day 24.

---

## Task 2: git revert

```bash
git switch main
git switch -c revert-lab
echo "X" > x.txt
git add x.txt
git commit -m "Commit X"
echo "Y" > y.txt
git add y.txt
git commit -m "Commit Y"
echo "Z" > z.txt
git add z.txt
git commit -m "Commit Z"
git log --oneline -3
```

Then revert the middle one, with the hash of `Commit Y` copied from `git log`:

```bash
git revert --no-edit <hash of Commit Y>
git log --oneline -4
ls x.txt y.txt z.txt
```

Each commit has its own file. If X, Y and Z all wrote to the same file, reverting the middle one would end in a conflict, because Z's line sits right next to Y's.

![revert](Screenshot/05-revert.png)

The 3 commits are there (`93bf70f X`, `6fde500 Y`, `77c8eed Z`), but I typed the word `HASH` itself instead of pasting the hash, so Git said `fatal: bad revision 'HASH'` and nothing was reverted. `ls` still shows all 3 files. Second try, with the real hash of Commit Y:

```bash
git switch revert-lab
git log --oneline -3
git revert --no-edit 6fde500
git log --oneline -4
ls x.txt y.txt z.txt
```

![revert done](Screenshot/05b-revert.png)

`git revert` made a new commit, `08a9a3e Revert "Commit Y"`, which deleted `y.txt`. `git log` still shows all 4: X, Y, Z and the revert on top. Commit Y is still in the history, its change is just undone. `ls` finds `x.txt` and `z.txt`, and `y.txt` is gone.

**How is `git revert` different from `git reset`?**
Reset moves the branch back and the commits drop out of it. Revert leaves every commit where it is and adds a new commit that does the opposite of the one I picked.

**Why is revert safer for shared branches?**
The history only grows. Nobody's copy breaks, a normal `git push` is enough, and anyone can see both the mistake and the fix.

**When revert, when reset?**
Reset for my own commits that aren't pushed yet. Revert for anything already pushed or shared.

---

## Task 3: Reset vs revert

| | `git reset` | `git revert` |
|---|---|---|
| What it does | moves the branch back to an older commit | makes a new commit that undoes an older one |
| Removes the commit from history? | yes, from the branch (`git reflog` can still find it for a while) | no, the old commit stays, the undo is added on top |
| Safe for shared / pushed branches? | no, it needs `--force` and breaks other people's copies | yes, it's a normal new commit |
| When to use | cleaning up my own local commits | undoing something that's already pushed |

---

## Task 4: Branching strategies

### GitFlow

Two branches live forever: `main` only has released versions, `develop` collects finished work. Features branch off `develop`. For a release, a `release/` branch is cut from `develop`, tested and merged into `main`. An urgent fix in production gets a `hotfix/` branch from `main`, which is merged back into both.

```
feature/login   ●──●──┐
                      ▼
develop      ●────────●─────────●──┐
                                   ▼
release/1.2                        ●──●──┐   (only fixes, then release)
                                         ▼
main         ●───────────────────────────●  v1.2
                                          \
hotfix/1.2.1                               ●──► back into main and develop
```

- **Used for:** software with planned versions, like apps that ship v1.2, v1.3, and where older versions still get fixes
- **Pros:** a clear job for every branch, a quiet branch to test a release, a fast lane for production fixes
- **Cons:** many branches and many merges, work waits a long time before it reaches users, too heavy for deploying several times a day

### GitHub Flow

One long-lived branch, `main`, that can always be deployed. Every change is a short branch with a pull request: review, tests pass, merge, deploy.

```
main      ●──────────●───────────●──►   (deploy after every merge)
           \        /  \        /
feature     ●──●──●     ●──●──●
          (pull request, review, tests)
```

- **Used for:** websites and web apps that deploy often, GitHub itself works this way
- **Pros:** simple, small changes, every change is reviewed and tested before it reaches `main`
- **Cons:** only one live version, so no separate lane to fix an old one, and it needs good automated tests

### Trunk-based development

Everyone puts small changes into `main` (the trunk) at least once a day. Branches, if any, live for hours or a day or two. Unfinished features are merged too, but hidden behind feature flags (a switch in the code).

```
main      ●──●──●──●──●──●──●──●──●──►   (many small merges every day)
            \/     \/       \/
         short branches, hours to 1-2 days
```

- **Used for:** big tech companies and teams that release continuously
- **Pros:** tiny merges and few conflicts, everyone works on the latest code
- **Cons:** needs strong automated tests and CI, plus discipline and feature flags for bigger work

### My answers

**A startup that ships fast?** GitHub Flow. One `main`, short branches, a pull request for every change, deploy after every merge. Very little process to slow a small team down. Once the tests are good, it can move closer to trunk-based.

**A large team with scheduled releases?** GitFlow. The release branch gives the testers a stable version while everyone else keeps working on `develop`, and the hotfix lane fixes production without waiting for the next release.

**What does an open-source project I use do?** I have a fork of Argo CD, so I checked its branches:

```bash
git ls-remote --symref https://github.com/argoproj/argo-cd.git HEAD
git ls-remote --heads https://github.com/argoproj/argo-cd.git | grep release | tail -5
```

![argo cd branches](Screenshot/06-argo-branches.png)

The first line shows `ref: refs/heads/master`, so Argo CD's main branch is `master`. My `grep release` caught branches I didn't expect: `temp-cherry-pick-fd1b34-release-2.9`, `temp-cherry-pick-fe2430-release-3.0` and more. Those are short-lived branches for copying a fix from `master` into a release branch with cherry-pick. So the Day 24 command is how a big project ships fixes to older versions.
To see the release branches themselves I narrowed the search:

```bash
git ls-remote --heads https://github.com/argoproj/argo-cd.git | grep 'refs/heads/release-[0-9]' | tail -5
```

![argo cd release branches](Screenshot/06b-argo-release.png)

`release-3.2` to `release-3.6`: one branch for every minor version, next to `master`.

Its main branch is `master`, and there's a `release-3.x` branch for every version. So all work goes into `master` and each version gets its own release branch, trunk-based with release branches. The usual way to get a fix from `master` into a release branch is cherry-pick, the command from Day 24.

And this 90DaysOfDevOps repo? I'm the only one in my fork and I commit straight to `master`, which is trunk-based with a team of one.

---

## Task 5: git-commands.md, Days 22 to 25

The file now has every section the task asks for: Setup & Config, Basic Workflow, Viewing Changes, Undoing Changes, Branching, Remotes, Merging, Rebase, Stash, Cherry-pick, and the new Reset & Revert. I also added `git remote set-url`, `gh repo create` and `gh repo fork` from Day 23.

```bash
git switch main
cp "/mnt/s/Devops Training/90DaysOfDevOps/2026/day-25/git-commands.md" .
git diff --stat
git add git-commands.md
git commit -m "Add reset and revert commands"
git push
```

![commands](Screenshot/07-commands.png)

14 new lines in `git-commands.md` (the 3 Remotes rows and the Reset & Revert section). Commit `b407dae`, pushed as `9e9b498..b407dae`. `main` itself was never reset, only `reset-lab`.

---

## What I Learned

- `--soft`, `--mixed` and `--hard` all move the branch back. They only differ in what happens to the changes: staged, unstaged, or gone
- `git reflog` is the safety net. My "deleted" Commit C came back with `git reset --hard HEAD@{1}`
- Reset rewrites history, revert adds to it. Pushed or shared means revert, only my own local commits get reset
- `git revert` kept Commit Y in the history and only undid its change, so anyone can see what happened
- GitHub Flow for small teams that ship fast, GitFlow for planned releases, trunk-based when the tests are strong. Argo CD works in `master`, cuts a `release-3.x` branch per version and cherry-picks fixes into them
- Read the command before pressing Enter: I typed the word `HASH` instead of the actual hash
