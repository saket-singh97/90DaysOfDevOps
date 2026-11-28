# Shell Scripting: Functions & Strict Mode (Day 18)

Ubuntu 22.04 on WSL2. All scripts are in this folder. I ran them from here:

```bash
cd "/mnt/s/Devops Training/90DaysOfDevOps/2026/day-18"
chmod +x *.sh
```

---

## Task 1: Basic functions - `functions.sh`

```bash
#!/bin/bash
greet() {
  echo "Hello, $1!"
}

add() {
  echo "$1 + $2 = $(( $1 + $2 ))"
}

greet "Saket"
add 5 7
```

| Part | What it does |
|---|---|
| `greet() { ... }` | defines a function. Nothing runs yet, bash only remembers it |
| `greet "Saket"` | calls it. No brackets at the call, `greet("Saket")` is wrong in bash |
| `$1`, `$2` inside a function | the function's own arguments, not the script's |
| `$(( ))` | does the maths, same as Day 17 |

A function has to be defined above the line that calls it, bash reads the file top to bottom.

![functions](Screenshot/01-functions.png)

`greet "Saket"` printed `Hello, Saket!` and `add 5 7` printed `5 + 7 = 12`. Inside each function `$1` and `$2` were the values I passed in the call.

---

## Task 2: Functions with return values - `disk_check.sh`

```bash
#!/bin/bash
LIMIT="${1:-80}"

check_disk() {
  echo "=== Disk usage of / ==="
  df -h /
  local used
  used=$(df --output=pcent / | tail -n 1 | tr -dc '0-9')
  echo "Used: ${used}%, limit: ${LIMIT}%"
  if [ "$used" -ge "$LIMIT" ]; then
    return 1
  fi
  return 0
}

check_memory() {
  echo "=== Memory ==="
  free -h
}

# main
check_disk
DISK_STATUS=$?
echo
check_memory
echo

if [ "$DISK_STATUS" -eq 0 ]; then
  echo "Result: disk is OK (check_disk returned $DISK_STATUS)"
else
  echo "Result: disk is over the limit (check_disk returned $DISK_STATUS)"
fi
```

| Part | What it does |
|---|---|
| `LIMIT="${1:-80}"` | the limit comes from the first argument, 80 if I don't give one |
| `df --output=pcent /` | prints only the `Use%` column for `/` |
| `tr -dc '0-9'` | deletes everything that isn't a digit, so ` 1%` becomes `1` |
| `return 0` / `return 1` | the function's exit code, like a command: 0 = OK, anything else = problem |
| `DISK_STATUS=$?` | saves the code right after the call, the next command would overwrite `$?` |
| `free -h` | RAM and swap. The `available` column is what apps can still get, not `free` |

`return` only gives a number from 0 to 255. To get text out of a function I use `echo` and catch it with `$( )`.

I ran it twice, once normal and once with the limit at 1% so the "over the limit" part runs too:

```bash
./disk_check.sh
./disk_check.sh 1
```

![disk check](Screenshot/02-disk-check.png)

My WSL disk is 1007G with only 3.3G used, so `Use%` is 1%. With the normal limit of 80%, `check_disk` returned 0 and the result says OK. With `./disk_check.sh 1` the limit was 1%, 1 is `-ge` 1, so it returned 1 and the else part ran.
Memory: 7.6Gi total, 7.1Gi available. The script didn't change, only the argument did, and the return code decided which message printed.

---

## Task 3: Strict mode - `strict_demo.sh`

```bash
#!/bin/bash
set -euo pipefail

case "${1:-}" in
  u)
    echo "Using a variable that was never set..."
    echo "Value: $NOT_SET"
    ;;
  e)
    echo "Running a command that fails..."
    ls /does-not-exist
    ;;
  pipe)
    echo "Running a pipe where the first part fails..."
    ls /does-not-exist | wc -l
    ;;
  *)
    echo "Usage: ./strict_demo.sh u|e|pipe"
    exit 1
    ;;
esac

echo "This line only prints if nothing failed"
```

With `set -e` the script stops at the first error, so one run can only show one failure. That's why it takes an argument and shows one flag per run.

| Part | What it does |
|---|---|
| `case "$1" in ... esac` | picks a block based on the argument, a cleaner way to write many `if / elif` |
| `u)`, `e)`, `*)` | `*` matches anything else, here it prints the usage |
| `;;` | ends one block |
| `"${1:-}"` | `$1`, or empty if there is none. A plain `$1` without an argument would already crash under `set -u` |

### What each flag does

| Flag | What it does | Without it |
|---|---|---|
| `set -e` | stop the script when a command fails | the script keeps going after the error |
| `set -u` | stop when I use a variable that was never set | the variable is just empty, no error |
| `set -o pipefail` | a pipe fails if any part fails | only the last command of the pipe counts |

`set -e` still doesn't stop on a failure inside an `if` check or next to `||` / `&&`, because there I'm handling it (Day 17).

```bash
./strict_demo.sh
./strict_demo.sh u
echo $?
./strict_demo.sh e
echo $?
./strict_demo.sh pipe
echo $?
ls /does-not-exist | wc -l
echo $?
```

The last two lines run the same pipe straight in my terminal, where pipefail is off, to compare.

![strict mode](Screenshot/03-strict.png)

| Run | What happened | `$?` |
|---|---|---|
| no argument | `"${1:-}"` was empty, so `*)` printed the usage | |
| `u` | `NOT_SET: unbound variable`, stopped on line 7. Without `set -u` it would print `Value: ` and carry on | 1 |
| `e` | `ls` failed and the script stopped there, the last echo never printed | 2 |
| `pipe` | `ls` failed, `wc -l` still ran and printed `0`, but pipefail made the whole pipe fail and the script stopped | 2 |
| same pipe in my terminal | printed `0` and the pipe counted as a success, because `wc` (the last part) worked | 0 |

`2` is the exit code of the `ls` that failed, `1` is what bash uses for the unbound variable. The last two rows are the same pipe: the script said 2, my terminal said 0. That's the whole difference pipefail makes.

---

## Task 4: Local variables - `local_demo.sh`

```bash
#!/bin/bash
NAME="global"

with_local() {
  local NAME="inside with_local"
  echo "In with_local: $NAME"
}

without_local() {
  NAME="changed by without_local"
  echo "In without_local: $NAME"
}

echo "Start: $NAME"
with_local
echo "After with_local: $NAME"
without_local
echo "After without_local: $NAME"
```

| Part | What it does |
|---|---|
| `local NAME=...` | a new NAME that only exists inside this function. The outside NAME is not touched |
| `NAME=...` in a function | without `local` it changes the script's NAME for everyone |

`local` only works inside a function, outside one bash gives `local: can only be used in a function`.

![local](Screenshot/04-local.png)

After `with_local` NAME was still `global`, the `local` copy disappeared when the function ended. After `without_local` NAME stayed `changed by without_local`, the function overwrote the script's variable.
In a big script with many functions this is how bugs happen: two functions use a variable with the same name and one breaks the other. So every variable inside a function gets `local`.

---

## Task 5: System info reporter - `system_info.sh`

```bash
#!/bin/bash
set -euo pipefail

header() {
  echo
  echo "===== $1 ====="
}

host_info() {
  header "Host and OS"
  echo "Hostname: $(hostname)"
  echo "OS:       $(grep PRETTY_NAME /etc/os-release | cut -d '"' -f 2)"
  echo "Kernel:   $(uname -r)"
}

uptime_info() {
  header "Uptime"
  uptime
}

disk_info() {
  header "Disk usage (top 5 folders in /)"
  # du exits with 1 when it can't read a folder, and pipefail would stop the script, so only du is allowed to fail
  { du -xh --max-depth=1 / 2>/dev/null || true; } | sort -rh | head -n 6
}

memory_info() {
  header "Memory"
  free -h
}

cpu_info() {
  header "Top 5 processes by CPU"
  ps -eo pid,user,%cpu,%mem,comm --sort=-%cpu | head -n 6
}

main() {
  echo "System report, $(date '+%Y-%m-%d %H:%M')"
  host_info
  uptime_info
  disk_info
  memory_info
  cpu_info
}

main
```

| Part | What it does |
|---|---|
| `header` | one small function for the section titles, so every section looks the same |
| `grep PRETTY_NAME /etc/os-release \| cut -d '"' -f 2` | finds the OS name line and keeps only the text between the quotes |
| `du -xh --max-depth=1 /` | size of each folder in `/`. `-x` stays on the Linux disk, so it doesn't walk my Windows drives in `/mnt` |
| `sort -rh \| head -n 6` | biggest first (`-h` understands G and M), 6 lines = the total for `/` + top 5 |
| `{ du ... \|\| true; }` | as a normal user du can't read some folders and exits with 1. Under pipefail that would stop the whole script, so only du is allowed to fail |
| `ps -eo ... --sort=-%cpu` | every process with only the columns I want, highest CPU first |
| `main` | calls everything in order. The last line `main` starts the script |

```bash
./system_info.sh
```

![system info](Screenshot/05-system-info.png)

One command gave the whole report: Ubuntu 22.04.5 on a WSL2 kernel, up 8 minutes, 3.3G used on `/` with `/var` the biggest at 2.4G, 7.1Gi memory available. The top processes are all near 0% CPU because the machine was idle.
`init-systemd(Ub` is cut off because `comm` shows only the first 15 characters of a process name. The script finished without stopping, so the `|| true` on du did its job under pipefail.

---

## What I Learned

- A function is a named block I can call many times. It gets its own `$1`, `$2`, and `return` gives back only an exit code (0-255), text comes out with `echo`
- `set -euo pipefail` makes a script stop on a failed command, an unset variable, or a failed part of a pipe, instead of carrying on with bad data
- Strict mode needs care: `${1:-}` for an argument that may be missing, and `|| true` for a command that is allowed to fail
- Variables inside a function should be `local`, otherwise they change the rest of the script
- Small functions plus one `main` make a script easy to read, and each part can be fixed on its own
