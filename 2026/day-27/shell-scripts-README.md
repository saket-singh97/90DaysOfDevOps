# shell-scripts

My Bash scripts from the 90 Days of DevOps challenge (Days 16 to 20), from my first script to a log analyzer. Written and run on Ubuntu 22.04 (WSL2). The daily notes with the output of every script are in [90DaysOfDevOps](https://github.com/saket-singh97/90DaysOfDevOps/tree/master/2026).

## 01-basics (Day 16)

| Script | What it does |
|---|---|
| `hello.sh` | my first script: shebang and one echo |
| `variables.sh` | variables, and double vs single quotes |
| `greet.sh` | asks for a name and a tool with `read` |
| `check_number.sh` | positive, negative or zero, and refuses anything that isn't a number |
| `file_check.sh` | tells a file from a folder from something that doesn't exist |
| `server_check.sh` | checks if nginx is running with `systemctl is-active` |

## 02-loops-and-arguments (Day 17)

| Script | What it does |
|---|---|
| `for_loop.sh`, `count.sh` | `for` loops over a list and over `{1..10}` |
| `countdown.sh` | a `while` loop that counts down to 0 |
| `greet.sh` | takes the name as `$1`, prints the usage if it's missing |
| `args_demo.sh` | shows `$0`, `$#` and `"$@"` |
| `install_packages.sh` | installs nginx, curl, wget only if missing, refuses to run without root |
| `safe_script.sh`, `set_e_demo.sh` | `set -e` and `\|\|` for error handling |

## 03-functions-and-strict-mode (Day 18)

| Script | What it does |
|---|---|
| `functions.sh` | first functions, `greet` and `add` |
| `disk_check.sh` | a function that returns 0 or 1 depending on disk usage |
| `strict_demo.sh` | `set -euo pipefail`, one flag per run |
| `local_demo.sh` | `local` vs a normal variable inside a function |
| `system_info.sh` | host, uptime, top folders, memory and top processes in one report |

## 04-backup-and-log-rotation (Day 19)

| Script | What it does |
|---|---|
| `log_rotate.sh` | gzips logs older than 7 days, deletes `.gz` older than 30 |
| `backup.sh` | timestamped `.tar.gz` backup, checks it opens, deletes backups older than 14 days |
| `maintenance.sh` | runs both and logs every line with a timestamp, made to run from cron |

## 05-log-analyzer (Day 20)

| Script | What it does |
|---|---|
| `log_analyzer.sh` | error count, critical events and top 5 errors of a log, saved as a dated report |

## Run one

```bash
chmod +x 01-basics/hello.sh
./01-basics/hello.sh
```

Scripts that install packages or write to `/var/log` need `sudo`. Read a script before running it with `sudo`.
