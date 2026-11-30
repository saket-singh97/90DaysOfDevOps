# Bash Scripting Challenge: Log Analyzer and Report Generator (Day 20)

Ubuntu 22.04 on WSL2. One script, `log_analyzer.sh`, does all 6 tasks. I ran everything from here:

```bash
cd "/mnt/s/Devops Training/90DaysOfDevOps/2026/day-20"
chmod +x *.sh
```

---

## My approach

1. Check the input first (argument given, file exists), and stop with a clear message if not
2. One small function per question: `error_count`, `critical_events`, `top_errors` (Day 18)
3. `build_report` puts their answers together, and `tee` shows it on screen and saves it to `log_report_<date>.txt` at the same time
4. With `--archive` the log is moved to `archive/` at the end

---

## Making the sample log

The README says `sample_log.log` is in this folder, but only the generator is. It makes random log lines:

```
2026-11-30 23:09:53 [ERROR] Invalid input - 10656
2026-11-30 23:09:53 [CRITICAL]  - 10531
2026-11-30 23:09:53 [DEBUG]  - 20835
```

The first try didn't run:

```bash
./sample_logs_generator.sh sample_log.log 200
```

The file came from Git on Windows, and my Git setting (`core.autocrlf=true`) turns line endings into Windows ones (`\r\n`) on checkout. Bash reads the `\r` as part of the command, so line 1 becomes `/bin/bash\r`, which doesn't exist. `git ls-files --eol` shows it: `i/lf w/crlf`, LF in the repo, CRLF on my disk.

The fix is to remove the `\r` at the end of every line:

```bash
sed -i 's/\r$//' sample_logs_generator.sh
./sample_logs_generator.sh sample_log.log 200
head -5 sample_log.log
```

![generate](Screenshot/01-generate.png)

The first run failed with `/bin/bash^M: bad interpreter`. `^M` is how the terminal shows `\r`, so Linux was looking for a program called `/bin/bash\r`. After the `sed` the same command worked: `Log file created at: sample_log.log with 200 lines.`
`head -5` shows the format: date, time, `[LEVEL]`, a message only on ERROR lines, and a random number at the end.

---

## The script - `log_analyzer.sh`

```bash
#!/bin/bash
set -euo pipefail

if [ $# -lt 1 ] || [ $# -gt 2 ]; then
  echo "Usage: ./log_analyzer.sh <log-file> [--archive]"
  exit 1
fi

LOG_FILE="$1"
ARCHIVE="${2:-}"

if [ ! -f "$LOG_FILE" ]; then
  echo "Error: $LOG_FILE does not exist"
  exit 1
fi

if [ -n "$ARCHIVE" ] && [ "$ARCHIVE" != "--archive" ]; then
  echo "Error: unknown option $ARCHIVE"
  exit 1
fi

TODAY=$(date +%Y-%m-%d)
REPORT="log_report_${TODAY}.txt"

# grep exits with 1 when nothing matches, || true keeps set -e from stopping the script

error_count() {
  grep -cE "ERROR|Failed" "$LOG_FILE" || true
}

critical_events() {
  grep -n "CRITICAL" "$LOG_FILE" | sed -E 's/^([0-9]+):/Line \1: /' || true
}

top_errors() {
  # keep only the message: cut everything up to "[ERROR] " and the " - 12345" at the end
  grep "ERROR" "$LOG_FILE" \
    | sed -E 's/^.*\[ERROR\] *//; s/ - [0-9]+$//' \
    | sort | uniq -c | sort -rn | head -n 5 | sed -E 's/^ +//' || true
}

build_report() {
  local top critical
  top=$(top_errors)
  critical=$(critical_events)

  echo "===== Log Analysis Report ====="
  echo "Date of analysis: $TODAY"
  echo "Log file:         $(basename "$LOG_FILE")"
  echo "Lines processed:  $(wc -l < "$LOG_FILE")"
  echo "Total errors:     $(error_count)"
  echo
  echo "--- Top 5 Error Messages ---"
  echo "${top:-(none)}"
  echo
  echo "--- Critical Events ---"
  echo "${critical:-(none)}"
}

build_report | tee "$REPORT"
echo
echo "Report saved to $REPORT"

if [ "$ARCHIVE" = "--archive" ]; then
  mkdir -p archive
  mv "$LOG_FILE" archive/
  echo "Moved $LOG_FILE to archive/"
fi
```

---

## Task 1: Input and validation

| Check | What happens |
|---|---|
| no argument, or more than 2 | prints the usage and exits with 1 |
| the file doesn't exist | `Error: ... does not exist`, exit 1 |
| a 2nd argument that isn't `--archive` | `Error: unknown option`, exit 1 |

```bash
./log_analyzer.sh
./log_analyzer.sh nope.log
./log_analyzer.sh sample_log.log --x
```

![validation](Screenshot/02-validation.png)

All 3 wrong inputs stopped with a clear message before the script touched any file: the usage line, `Error: nope.log does not exist`, and `Error: unknown option --x`. A script that runs from cron has nobody watching it, so it has to say exactly what's wrong.

---

## Task 2, 3, 4: Error count, critical events, top errors

| Function | Command | What it does |
|---|---|---|
| `error_count` | `grep -cE "ERROR\|Failed"` | `-E` lets me use `\|` for "or", `-c` counts matching lines. A line with both words still counts once |
| `critical_events` | `grep -n "CRITICAL"` | `-n` puts the line number in front, like `14:2026-...` |
| | `sed -E 's/^([0-9]+):/Line \1: /'` | turns `14:` into `Line 14: `. `( )` remembers the number, `\1` puts it back |
| `top_errors` | `grep "ERROR"` | only the error lines |
| | `sed -E 's/^.*\[ERROR\] *//; s/ - [0-9]+$//'` | cuts the date, time and `[ERROR]` from the front and the random ` - 12345` from the end, so only the message is left |
| | `sort \| uniq -c` | `uniq -c` counts lines that are the same, but only when they are next to each other, so `sort` comes first |
| | `sort -rn \| head -n 5` | biggest count first (`-n` numbers, `-r` reverse), keep 5 |
| | `sed -E 's/^ +//'` | `uniq -c` puts spaces in front of the count, this removes them |

### Why I didn't use the README hint for the top errors

The hint is `grep "ERROR" | awk '{$1=$2=$3=""; print}' | sort | uniq -c | sort -rn | head -5`. It removes the first 3 words, but every line in this log ends with a random number, so no two lines are the same:

```bash
grep "ERROR" sample_log.log | awk '{$1=$2=$3=""; print}' | sort | uniq -c | sort -rn | head -5
```

![readme hint](Screenshot/03-hint.png)

Every count is `1`: `Segmentation fault - 9541`, `Segmentation fault - 26841` and so on are 5 different lines to `uniq`, because of the number at the end. When all counts are the same, the "top 5" is just whatever sorts last, here 5 Segmentation fault lines. So before counting, everything that changes per line (date, time, random ID) has to go.

---

## Task 6 (optional): Archive

`mkdir -p archive` makes the folder only if it's not there yet, then `mv` moves the log in. I tested it on a copy so my sample log stays where it is:

```bash
cp sample_log.log copy.log
./log_analyzer.sh copy.log --archive
ls archive
rm -rf archive
```

![archive](Screenshot/04-archive.png)

The report ran on `copy.log`, then the script printed `Moved copy.log to archive/` and `ls archive` shows `copy.log` inside. After that I removed `archive/` so the test copy doesn't end up in my repo.
The report name has only the date, so a 2nd run on the same day overwrites it. That's why I ran this test first and the real run last.

---

## Task 5: Summary report

I ran this last, so today's report is for `sample_log.log` and not for the copy:

```bash
./log_analyzer.sh sample_log.log
```

![report run](Screenshot/05-report.png)

200 lines processed, 34 errors, 42 critical events. The top 5 add up to 34 too (10 + 8 + 7 + 6 + 3): in this log "Failed" only shows up on ERROR lines ("Failed to connect"), and `grep -c` counts a line once even if both words are in it.
The generator has exactly 5 error messages, so the top 5 is all of them, sorted from 10 `Out of memory` down to 3 `Disk full`. The critical events go from `Line 4` to `Line 200`, each with its line number.

The saved report: [log_report_2026-11-30.txt](log_report_2026-11-30.txt)

```bash
head -n 20 log_report_$(date +%F).txt
```

![report file](Screenshot/05b-report-file.png)

The file has the same text the screen showed, because `tee` wrote both at once: date, file name, lines, error count, top 5 and the critical events. All 6 things the README asks for are in it.

---

## Commands and tools I used

| Tool | Used for |
|---|---|
| `grep -c`, `grep -n`, `grep -E` | count lines, show line numbers, match "ERROR or Failed" |
| `sed -E 's/.../.../'` | cut parts of a line, change `14:` to `Line 14:`, remove `\r` |
| `sort`, `uniq -c` | put the same messages together and count them |
| `sort -rn`, `head -n 5` | biggest first, keep the top 5 |
| `wc -l < file` | number of lines, without the file name |
| `tee` | show the report and save it to a file at the same time |
| `date +%Y-%m-%d` | today's date for the report name |
| `mkdir -p`, `mv` | create `archive/` and move the log into it |

---

## What I Learned

- Files from Git on Windows can get `\r\n` line endings. Bash then fails with `^M` in the error. `git ls-files --eol` shows it, `sed -i 's/\r$//'` fixes it
- `sort | uniq -c | sort -rn | head` finds the most common lines, but only if the lines are exactly the same. Cleaning out dates and random IDs first is the real work, the README hint skipped that and gave all 1s
- `grep` exits with 1 when it finds nothing. Under `set -e` that stops the script, so a search that may find nothing needs `|| true`
- `tee` shows the output and saves it in one step. Piping it into `head` would cut the saved file too
- One function per question (`error_count`, `top_errors`, `critical_events`) keeps the script easy to read, and the report just puts the answers together
