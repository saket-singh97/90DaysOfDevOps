# Revision Day: Day 1 to Day 27 (Day 28)

No new topic today. I went back through 27 days of my own notes and checked which things I can really do and which ones I only wrote down once.

---

## Task 1: Self-assessment

I didn't rate from memory alone. I searched my own day folders for each item to see if I had ever actually run it, not just written about it.

### Linux

| Skill | Rating | Where I did it |
|---|---|---|
| Navigate, create, move, delete files and folders | Can do confidently | Days 3, 4, 6 |
| Processes: list, kill, background/foreground | Need to revisit | `ps` and `top` on Day 4, but I had never used `jobs`, `fg` or `bg` |
| systemd: start, stop, enable, status | Can do confidently | Days 4, 5, 8 |
| Edit files with vim or nano | Can do confidently | nano everywhere, vim on Day 10 |
| CPU, memory, disk with top, free, df, du | Can do confidently | Day 5 runbook, Day 18 `system_info.sh` |
| Linux file system hierarchy | Can do confidently | Day 7 |
| Users, groups, passwords | Can do confidently | Day 9 |
| chmod, numeric and symbolic | Can do confidently | Day 10 |
| chown and chgrp | Can do confidently | Day 11 |
| LVM | Need to revisit | done once on Day 13 on a loop device, I'd need my notes for the order |
| ping, curl, netstat, ss, dig, nslookup | Can do confidently | Day 14. Never used `lsof` to find what's on a port |
| DNS, IP, subnets, ports | Can do confidently | Day 15 |

### Shell scripting

| Skill | Rating | Where I did it |
|---|---|---|
| Variables, arguments, user input | Can do confidently | `read -r -p` on Day 16, `$1 $# $@` on Day 17 |
| if/elif/else and case | Can do confidently | Day 16, `case` in Day 18 `strict_demo.sh` |
| for, while, until loops | Need to revisit | `for` and `while` on Day 17. `until` was only in my cheat sheet, never in a script |
| Functions with arguments and return values | Can do confidently | Day 18 |
| grep, awk, sed, sort, uniq | Can do confidently | Day 20 log analyzer |
| set -e, set -u, set -o pipefail, trap | Need to revisit | the three `set` flags on Days 17 and 18. `trap` only in my cheat sheet |
| crontab | Can do confidently | Day 19, with a real cron run |

### Git & GitHub

| Skill | Rating | Where I did it |
|---|---|---|
| init, add, commit, log | Can do confidently | Day 22 |
| Create and switch branches | Can do confidently | Day 23 |
| Push and pull | Can do confidently | every day since Day 23 |
| Clone vs fork | Can do confidently | Day 23 |
| Fast-forward vs merge commit | Can do confidently | Day 24 |
| Rebase, and when to use it vs merge | Can do confidently | Day 24 |
| stash and stash pop | Can do confidently | Day 24 |
| Cherry-pick | Need to revisit | Day 24: `feature-hotfix~1` picked the wrong commit and I pushed it |
| Squash merge vs regular merge | Can do confidently | Day 24, and PR #3 on Day 26 |
| reset soft/mixed/hard and revert | Can do confidently | Day 25 |
| GitFlow, GitHub Flow, trunk-based | Can do confidently | Day 25 |
| GitHub CLI: repos, PRs, issues | Can do confidently | Day 26 |

Nothing in "Haven't done yet". The gaps are things I had written down but never run, which is easy to miss when you only reread notes.

---

## Task 2: Weak spots, done again

### 1. `until` and `trap` (Days 17 and 18)

[revisit_until_trap.sh](revisit_until_trap.sh) asks for a name and a number, counts down with `until`, and uses a temp file. `trap cleanup EXIT` deletes the temp file however the script ends.

```bash
chmod +x revisit_until_trap.sh
./revisit_until_trap.sh          # normal run
./revisit_until_trap.sh          # type abc as the number
./revisit_until_trap.sh          # type 10, press Ctrl+C in the middle
```

![until and trap](Screenshot/01-until-trap.png)

Four runs. Three of them counted down to `0`, printed `finished` and then `cleanup: removed /tmp/tmp...`. In the last one I pressed Ctrl+C after `3`: the `INT` trap printed `Ctrl+C pressed, stopping early`, and the `EXIT` trap still removed the temp file.

In two runs I typed `abc` and `10` into the name field by mistake, and the script happily said `Hi abc`. Only the number is checked, the name isn't. So I ran it once more with a bad number:

![bad input](Screenshot/01b-bad-input.png)

`Error: 'abc' is not a number`, then `cleanup: removed /tmp/tmp...`. The script ended with `exit 1` and the `EXIT` trap still ran. Without `trap`, every early `exit` in a script is a place where temp files get left behind.

- `until` runs while the check is **false**, the opposite of `while`. `until [ "$n" -lt 0 ]` means "keep going until n drops below 0"
- `trap cleanup EXIT` runs on every exit: normal end, `exit 1` from bad input, and Ctrl+C
- the `INT` trap catches Ctrl+C, prints a message and calls `exit 130` (128 + signal 2), and that exit fires the `EXIT` trap too

### 2. Background jobs and who's on a port (Day 4)

```bash
sleep 300 &
sleep 400 &
jobs
fg %1            # sleep 300 takes over the terminal, press Ctrl+Z
jobs
bg %1
jobs
kill %1 %2
jobs
```

![jobs](Screenshot/02-jobs.png)

`&` gives a job number and a PID: `[1] 778`. `fg %1` brought `sleep 300` to the front and the terminal waited for it. Ctrl+Z (`^Z`) paused it, `Stopped`. A stopped job doesn't run in the background, it's frozen. `bg %1` let it continue in the background, `sleep 300 &` again. `kill %1 %2` works with job numbers instead of PIDs, and the next `jobs` showed both as `Terminated`.

The `+` in `jobs` is the job that `fg` picks when I don't give a number, the `-` is the one before it.

```bash
python3 -m http.server 8080 > /dev/null 2>&1 &
ss -ltnp | grep 8080
lsof -i :8080
curl -sI http://localhost:8080 | head -1
kill %1
ss -ltnp | grep 8080 || echo "nothing on 8080 now"
```

![port 8080](Screenshot/03-port-8080.png)

- `ss` showed `0.0.0.0:8080` and `users:(("python3",pid=787,fd=3))`
- `lsof` showed the same PID `787` and my user. It calls the port `http-alt`, the name for 8080 in `/etc/services`
- no `sudo` needed, because the process is mine
- `curl` got `HTTP/1.0 200 OK` from it
- after `kill %1` the port was free: `nothing on 8080 now`

### 3. Cherry-pick (Day 24)

On Day 24 I used `feature-hotfix~1` and got the commit before the one I wanted. This time I check what a relative name points to before picking it. The goal: bring only `Fix A` from `hotfix` to `main`. In a throwaway repo, so nothing gets pushed:

```bash
mkdir ~/cherry-pick-redo && cd ~/cherry-pick-redo
git init -q -b main
echo "v1" > app.txt && git add . && git commit -qm "First version"
git switch -qc hotfix
echo "fix A" >> app.txt && git commit -qam "Fix A"
echo "fix B" >> app.txt && git commit -qam "Fix B"
git log --oneline hotfix
git log --oneline -1 hotfix       # the tip
git log --oneline -1 hotfix~1     # one before the tip
git switch -q main
git cherry-pick hotfix~1
git log --oneline
cat app.txt
```

![cherry-pick](Screenshot/04-cherry-pick.png)

`hotfix` is `f5fb09e Fix B`, `hotfix~1` is `aefbd90 Fix A`. `~1` means one commit before the tip. On Day 24 I didn't check, and got the wrong one. Checking with `git log --oneline -1` first takes one second.

The picked commit got a new hash on main, `4bfbd80`, not `aefbd90`. Cherry-pick copies the change into a new commit, it doesn't move the old one. `app.txt` has `v1` and `fix A`, no `fix B`, exactly what I wanted.

---

## Task 3: Quick-fire questions

My answers, and the ones I could check with a command, checked:

```bash
cd ~ && touch q1.sh && chmod 755 q1.sh && stat -c "%a %A" q1.sh && rm q1.sh
bash -c 'set -euo pipefail; false | true; echo "never printed"'; echo "exit code: $?"
bash -c 'set -u; echo "$NOT_SET"'; echo "exit code: $?"
```

![quick fire](Screenshot/05-quick-fire.png)

- `755 -rwxr-xr-x`: owner rwx, group and others r-x
- the pipefail line never printed `never printed`, exit code `1`. Without `pipefail`, `false | true` counts as success because `true` is the last command
- `set -u` stopped at `NOT_SET: unbound variable`, exit code `127`

1. **`chmod 755 script.sh`**: owner gets read, write, execute (7 = 4+2+1). Group and others get read and execute (5 = 4+1). `stat` shows it as `rwxr-xr-x`.
2. **Process vs service**: a process is any running program with a PID. A service is a process that systemd manages: it can start at boot, restart when it crashes, and you control it with `systemctl`.
3. **What's using port 8080**: `ss -ltnp | grep 8080` or `lsof -i :8080`. Both give the PID. Add `sudo` for processes of other users. Done for real in Task 2.
4. **`set -euo pipefail`**: `-e` stops the script when a command fails, `-u` stops it when I use a variable that was never set, `-o pipefail` makes a pipe fail if any part fails, not only the last one.
5. **`git reset --hard` vs `git revert`**: reset moves the branch back and throws away the commits and my changes, it rewrites history, so only for things I haven't pushed. Revert adds a new commit that undoes an old one, history stays, safe on a shared branch.
6. **5 developers shipping weekly**: GitHub Flow. One `main`, short branches, a pull request for each change, merge when it's reviewed. GitFlow's release and develop branches are too heavy for a small team.
7. **`git stash`**: puts my uncommitted changes aside so the working tree is clean. I use it when I need to switch branches in the middle of something, then `git stash pop` brings them back.
8. **Every day at 3 AM**: `crontab -e` and add `0 3 * * * /full/path/script.sh >> /full/path/script.log 2>&1`. Full paths, because cron doesn't load my shell setup.
9. **`git fetch` vs `git pull`**: fetch downloads what's new and updates `origin/main`, but doesn't touch my branch. Pull is fetch plus merge into my current branch.
10. **LVM**: a layer between disks and file systems. Disks become one pool (volume group), and I cut volumes from it that I can grow later without repartitioning, even across several disks. That's what I did on Day 13 with `lvextend` and `resize2fs`.

---

## Task 4: Organize my work

```bash
cd "/mnt/s/Devops Training/90DaysOfDevOps"
git status -sb
```

I expected a few untracked LinkedIn images. Instead WSL showed **every file in the repo** as `M`, even the READMEs of day-70 to day-90 and `LICENSE`, files I never opened. The same `git status` in Git for Windows was clean.

The reason: two Gits, one folder. Git for Windows has `core.autocrlf=true`, so it writes files to disk with Windows line endings (CRLF). Git in WSL expects Linux line endings (LF), sees a `\r` at the end of every line and thinks every file changed. The same `^M` from Day 20, this time on 711 files.

```bash
git config --global core.autocrlf input
echo '/2026/day-*/*.png' >> .git/info/exclude
git restore 2026/day-20/sample_logs_generator.sh
git status -sb
for d in 2026/day-{01..27}; do echo "$d $(git ls-files "$d" | grep -vc README.md)"; done | paste - - -
```

- `core.autocrlf input`: WSL Git now ignores the `\r` when comparing and turns CRLF into LF when committing. Only set in WSL, Git for Windows keeps its own setting
- `.git/info/exclude`: a local ignore list that never gets pushed. My LinkedIn images stay on my disk, out of `git status` and out of my commits
- `git restore`: put the Day 20 challenge file back as it was, I had removed its `^M` to run it

![clean status](Screenshot/06-clean-status.png)

`Refresh index: 100% (711/711), done.` and then only my 3 new Day 28 files as `??`, on `master...origin/master` with nothing ahead or behind. The loop over the day folders showed every day from 01 to 27 with at least 1 file next to its README: 1 for Day 1 and Day 21 (one notes file each), 15 for Day 17 and Day 24.

- `git-commands.md`: the Day 26 one is the latest, with Git basics, branching, merge, rebase, stash, cherry-pick, reset, revert and the GitHub CLI. The same file is in my `devops-notes` repo
- `shell_scripting_cheatsheet.md` from Day 21 is complete, `until` and `trap` in it are now tested too
- GitHub profile from Day 27: profile README, bio, descriptions and 5 pins are in place

---

## Task 5: Teach it back

**Git branches, for someone who has never written code**

Think of a project as a notebook the whole team writes in. When I want to try an idea, I don't write in the main notebook. I take a copy and try it there. That copy is a branch. If the idea doesn't work, I throw the copy away and the main notebook never changed. If it works, I add my new pages back into the main notebook, and that's a merge. Everyone on the team can have their own copy at the same time, so nobody waits for anybody. Git remembers which lines changed in which copy, so putting them together is mostly automatic. It only stops and asks when two people changed the same line, and that's a merge conflict.

---

## What I learned

- Rereading notes isn't revision. Searching my own folders showed `until`, `trap`, `fg`, `bg` and `lsof` were only ever written down, never run
- `trap cleanup EXIT` runs on every way out of a script: normal end, `exit 1` and Ctrl+C
- Ctrl+Z doesn't send a job to the background, it freezes it. `bg` makes it run again
- "Who is on port 8080" is one command: `ss -ltnp` or `lsof -i :8080`, both give the PID
- Before cherry-picking `branch~1`, look at what it points to with `git log --oneline -1`
- Two Gits on one folder need to agree on line endings. `core.autocrlf input` in WSL turned 711 "modified" files back into a clean tree
