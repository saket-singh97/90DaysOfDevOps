# Shell Scripting Project: Log Rotation, Backup & Crontab (Day 19)

Ubuntu 22.04 on WSL2. The scripts are in this folder. I ran them from here:

```bash
cd "/mnt/s/Devops Training/90DaysOfDevOps/2026/day-19"
chmod +x *.sh
```

---

## Test setup

I don't have a real app with old logs, so I made fake ones in `/tmp/day19`. `touch -d "10 days ago"` creates a file with an old date, that's how I test "older than 7 days" without waiting a week.

```bash
mkdir -p /tmp/day19/logs /tmp/day19/app /tmp/day19/backups
echo "<h1>my app</h1>" > /tmp/day19/app/index.html
cd /tmp/day19/logs
touch today.log
touch -d "10 days ago" app.log
touch -d "40 days ago" old.log
touch -d "40 days ago" archive.log.gz
touch -d "20 days ago" /tmp/day19/backups/backup-2026-11-01-000000.tar.gz
ls -l /tmp/day19/logs /tmp/day19/backups
cd -
```

| File | Age | What should happen |
|---|---|---|
| `today.log` | today | nothing, it's new |
| `app.log` | 10 days | gets compressed (older than 7 days) |
| `old.log` | 40 days | gets compressed |
| `archive.log.gz` | 40 days | gets deleted (older than 30 days) |
| `backup-2026-11-01-000000.tar.gz` | 20 days | gets deleted by `backup.sh` (older than 14 days) |

![setup](Screenshot/01-setup.png)

`ls -l` shows the fake dates worked: `today.log` is Nov 29, `app.log` Nov 19, `old.log` and `archive.log.gz` Oct 20, and the old backup Nov 9. All files are empty (size 0), only the date matters for this test.

---

## Task 1: Log rotation - `log_rotate.sh`

```bash
#!/bin/bash
set -euo pipefail

if [ $# -ne 1 ]; then
  echo "Usage: ./log_rotate.sh <log-directory>"
  exit 1
fi

LOG_DIR="$1"

if [ ! -d "$LOG_DIR" ]; then
  echo "Error: $LOG_DIR does not exist"
  exit 1
fi

# -print shows each file, wc -l counts the lines = how many files
compressed=$(find "$LOG_DIR" -type f -name "*.log" -mtime +7 -print -exec gzip {} \; | wc -l)
deleted=$(find "$LOG_DIR" -type f -name "*.gz" -mtime +30 -print -delete | wc -l)

echo "$LOG_DIR: compressed $compressed file(s), deleted $deleted file(s)"
```

| Part | What it does |
|---|---|
| `find "$LOG_DIR" -type f -name "*.log"` | every normal file ending in `.log` in that folder |
| `-mtime +7` | last changed more than 7 days ago |
| `-exec gzip {} \;` | runs `gzip` on each file found, `{}` is the file name. `gzip` replaces `app.log` with `app.log.gz` |
| `-delete` | deletes each file found |
| `-print ... \| wc -l` | prints one line per file and counts them, that's my counter |
| `$( )` | saves the count in a variable |

```bash
./log_rotate.sh
./log_rotate.sh /nope
./log_rotate.sh /tmp/day19/logs
ls -l /tmp/day19/logs
./log_rotate.sh /tmp/day19/logs
```

![log rotate](Screenshot/02-log-rotate.png)

Without an argument it printed the usage, with `/nope` the error, both stopped with exit 1.
The real run said `compressed 2, deleted 2`: `app.log` and `old.log` got compressed, `archive.log.gz` got deleted. The 2nd deleted file was `old.log.gz`, the one it had just made. `gzip` keeps the original date, so the new `.gz` was still 40 days old and the delete step caught it in the same run.
Left over: `app.log.gz` with its old date (Nov 19) and `today.log`, untouched. Running it again found nothing to do: `0` and `0`, so it's safe to run every day.

---

## Task 2: Backup - `backup.sh`

```bash
#!/bin/bash
set -euo pipefail

if [ $# -ne 2 ]; then
  echo "Usage: ./backup.sh <source-dir> <backup-dir>"
  exit 1
fi

SOURCE="$1"
DEST="$2"

if [ ! -d "$SOURCE" ]; then
  echo "Error: source $SOURCE does not exist"
  exit 1
fi

mkdir -p "$DEST"
ARCHIVE="$DEST/backup-$(date +%Y-%m-%d-%H%M%S).tar.gz"

tar -czf "$ARCHIVE" -C "$(dirname "$SOURCE")" "$(basename "$SOURCE")"

# reading the archive back is a better check than only "does the file exist"
if ! tar -tzf "$ARCHIVE" > /dev/null; then
  echo "Error: $ARCHIVE is broken"
  exit 1
fi

echo "Created: $ARCHIVE ($(du -h "$ARCHIVE" | cut -f1))"

deleted=$(find "$DEST" -type f -name "backup-*.tar.gz" -mtime +14 -print -delete | wc -l)
echo "Deleted $deleted backup(s) older than 14 days"
```

| Part | What it does |
|---|---|
| `date +%Y-%m-%d-%H%M%S` | today's date and time, like `2026-11-29-110209`. With only the date, a second run on the same day would overwrite the first backup |
| `tar -czf` | `c` create, `z` gzip it, `f` the file name |
| `-C "$(dirname ...)" "$(basename ...)"` | go into `/tmp/day19` and pack `app`, so the archive has `app/...` and not the full `/tmp/day19/app/...` path |
| `tar -tzf` | lists what's inside. If the archive is broken this fails, so I know the backup is really usable |
| `du -h ... \| cut -f1` | the size, only the first column |
| `-name "backup-*.tar.gz" -mtime +14 -delete` | removes only my own old backups, nothing else in that folder |

```bash
./backup.sh /nope /tmp/day19/backups
./backup.sh /tmp/day19/app /tmp/day19/backups
ls -l /tmp/day19/backups
tar -tzf /tmp/day19/backups/backup-*.tar.gz
```

![backup](Screenshot/03-backup.png)

With `/nope` it stopped with the error, and without arguments it printed the usage.
The real run created `backup-2026-11-29-120318.tar.gz` and deleted the 20 day old fake backup, so only the new one is left. `tar -tzf` shows `app/` and `app/index.html`, the archive opens and has my app inside.
The script says `4.0K` but `ls -l` says `175` bytes. `du` shows the space used on disk, and the disk works in 4K blocks, so even a tiny file takes 4K. `ls -l` shows the real size.

---

## Task 4: Maintenance script - `maintenance.sh`

(Task 4 before Task 3, because the cron test in Task 3 runs this script.)

```bash
#!/bin/bash
# no -e here: if log rotation fails, the backup should still run
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
LOG_FILE="/var/log/maintenance.log"
LOG_DIR="/tmp/day19/logs"         # on a real server: /var/log/myapp
SOURCE_DIR="/tmp/day19/app"       # on a real server: /var/www/html
BACKUP_DIR="/tmp/day19/backups"   # on a real server: /backups

rotate_logs() {
  "$SCRIPT_DIR/log_rotate.sh" "$LOG_DIR"
}

run_backup() {
  "$SCRIPT_DIR/backup.sh" "$SOURCE_DIR" "$BACKUP_DIR"
}

# puts the date and time in front of every line
stamp() {
  while IFS= read -r line; do
    echo "$(date '+%Y-%m-%d %H:%M:%S') $line"
  done
}

if ! touch "$LOG_FILE" 2>/dev/null; then
  echo "Can't write to $LOG_FILE, run it with sudo"
  exit 1
fi

{
  echo "=== maintenance started ==="
  rotate_logs || echo "log rotation FAILED"
  run_backup || echo "backup FAILED"
  echo "=== maintenance finished ==="
} 2>&1 | stamp | tee -a "$LOG_FILE"
```

| Part | What it does |
|---|---|
| `set -uo pipefail` (no `-e`) | one failed job shouldn't stop the other. `\|\| echo "... FAILED"` writes it in the log instead |
| `SCRIPT_DIR=...` | the folder this script is in. Cron doesn't start in my folder, so `./log_rotate.sh` would not be found there |
| `rotate_logs` / `run_backup` | the two jobs as functions (Day 18), they call the scripts from Task 1 and 2 |
| `stamp` | reads every line and puts the date and time in front |
| `{ ... } 2>&1` | everything inside, normal output and errors together |
| `tee -a "$LOG_FILE"` | shows it on screen and adds it to the log file (`-a` = append, don't overwrite) |
| `touch "$LOG_FILE"` check | `/var/log` belongs to root. Better to stop with a clear message than run without a log |

To let my normal user write that one log file, I created it once with sudo and gave it to my user:

```bash
./maintenance.sh
sudo touch /var/log/maintenance.log
sudo chown "$USER": /var/log/maintenance.log
./maintenance.sh
cat /var/log/maintenance.log
```

![maintenance](Screenshot/04-maintenance.png)

First run: `Can't write to /var/log/maintenance.log`, the script stopped before doing anything. After `touch` and `chown`, `ls -l` shows the file belongs to `rax-linux`, and the next run worked. Every line has the date and time in front, and `cat` shows the same lines are in the log file.
Rotation found nothing (`0` and `0`) because I had already rotated in Task 1, and the backup made a new archive.

My first try failed for a silly reason: I typed `sudo touch /var/logs/maintenance.logs`. There is no `/var/logs` folder (it's `/var/log`), so the file was never created, `chown` said `No such file or directory`, and the script kept refusing to run. One wrong letter in a path and nothing works, so I copy paths now instead of typing them.

---

## Task 3: Crontab

### Cron syntax

```
* * * * *  command
│ │ │ │ │
│ │ │ │ └── Day of week (0-7, 0 and 7 are both Sunday)
│ │ │ └──── Month (1-12)
│ │ └────── Day of month (1-31)
│ └──────── Hour (0-23)
└────────── Minute (0-59)
```

| Symbol | Meaning | Example |
|---|---|---|
| `*` | every value | `* * * * *` = every minute |
| `*/5` | every 5th | `*/5 * * * *` = every 5 minutes |
| `1,15` | a list | `0 0 1,15 * *` = 1st and 15th of the month |
| `1-5` | a range | `0 9 * * 1-5` = 9 AM, Monday to Friday |

### My cron entries

On a real server the scripts would live in one fixed place like `/opt/scripts`:

```cron
# log rotation, every day at 2 AM
0 2 * * * /opt/scripts/log_rotate.sh /var/log/myapp >> /var/log/cron-jobs.log 2>&1

# backup, every Sunday at 3 AM
0 3 * * 0 /opt/scripts/backup.sh /var/www/html /backups >> /var/log/cron-jobs.log 2>&1

# health check, every 5 minutes
*/5 * * * * /opt/scripts/health_check.sh >> /var/log/cron-jobs.log 2>&1

# maintenance (rotation + backup), every day at 1 AM
0 1 * * * /opt/scripts/maintenance.sh
```

| Entry | Read it as |
|---|---|
| `0 2 * * *` | minute 0, hour 2, every day |
| `0 3 * * 0` | minute 0, hour 3, only on day-of-week 0 = Sunday |
| `*/5 * * * *` | every 5 minutes, all day |
| `0 1 * * *` | minute 0, hour 1, every day |

Things I have to remember with cron:
- cron runs with almost no `PATH` and doesn't start in my folder, so I always use full paths
- `>> file 2>&1` saves the output, otherwise it's lost. `maintenance.sh` doesn't need it, it writes its own log
- `%` means a new line in a crontab, so `date +%F` inside a cron line has to be written `date +\%F`
- on WSL, cron only runs while WSL is running

### Testing it for real

First what's already scheduled, and whether cron is running:

```bash
crontab -l
systemctl is-active cron
```

Then a test entry that runs `maintenance.sh` every minute. My crontab was empty, so I could add it with `crontab -` and remove everything after with `crontab -r`:

```bash
echo '* * * * * "/mnt/s/Devops Training/90DaysOfDevOps/2026/day-19/maintenance.sh"' | crontab -
crontab -l
```

After 2 minutes:

```bash
cat /var/log/maintenance.log
crontab -r
crontab -l
```

![cron](Screenshot/05-cron.png)

`crontab -l` said `no crontab for rax-linux`, so nothing was scheduled, and `cron` was `active`. After adding the test entry `crontab -l` showed it.
The log has my manual run at `12:06:24` and then a run at `12:08:01` that I didn't start, that one was cron. Cron starts jobs at the start of the minute, that's why it's `:01`. Cron doesn't start in my folder, and it still found `log_rotate.sh` and `backup.sh`, so `SCRIPT_DIR` worked.
Then `crontab -r` removed the test entry and `crontab -l` was empty again, and `rm -rf /tmp/day19` cleaned up the test files.

Clean up:

```bash
rm -rf /tmp/day19
```

---

## What I Learned

- `find` with `-mtime +7` picks files by age, and `-exec gzip` / `-delete` acts on them. `touch -d "10 days ago"` let me test that in a minute instead of a week
- A backup is only a backup if it opens. `tar -tzf` checks that, and a time in the file name stops two backups on the same day from overwriting each other
- Cron starts with almost no `PATH` and not in my folder, so scripts called from cron need full paths. `SCRIPT_DIR` made my maintenance script work from anywhere
- A maintenance script should log every line with a time, and one failed job shouldn't stop the others
- Running a script twice should be safe. My rotation found `0` and `0` the second time, nothing broke
