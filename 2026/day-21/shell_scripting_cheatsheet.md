# Shell Scripting Cheat Sheet

My own quick reference from Days 16 to 20 of #90DaysOfDevOps. Bash on Ubuntu 22.04 (WSL2). I ran every example here on my machine. Where something went wrong for me during the challenge, I wrote down the day.

---

## Quick reference

| Topic | Key Syntax | Example |
|-------|-----------|---------|
| Shebang | `#!/bin/bash` | first line of every script |
| Variable | `VAR="value"` | `NAME="DevOps"` |
| Default value | `${VAR:-default}` | `LIMIT="${1:-80}"` |
| Argument | `$1`, `$#`, `"$@"` | `./greet.sh Saket` |
| Exit code | `$?`, `exit 1` | `ls /nope; echo $?` |
| If | `if [ condition ]; then` | `if [ -f file ]; then` |
| Case | `case "$x" in ... esac` | `case "$1" in start) ... ;; esac` |
| For loop | `for i in list; do` | `for i in {1..10}; do` |
| While loop | `while [ cond ]; do` | `while read -r line; do` |
| Function | `name() { ... }` | `greet() { echo "Hi $1"; }` |
| Local variable | `local VAR=value` | `local used` |
| Grep | `grep pattern file` | `grep -c "ERROR" app.log` |
| Awk | `awk '{print $1}' file` | `awk -F: '{print $1}' /etc/passwd` |
| Sed | `sed 's/old/new/g' file` | `sed -i 's/\r$//' script.sh` |
| Count repeats | `sort \| uniq -c \| sort -rn` | most common lines first |
| Strict mode | `set -euo pipefail` | line 2 of a script |
| Cleanup | `trap cleanup EXIT` | `trap 'rm -rf "$TMP"' EXIT` |

---

## 1. Basics

### Shebang

```bash
#!/bin/bash
```

Always line 1. It tells Linux which program runs the file. Without it the script can end up in `sh` and break on bash-only syntax (Day 16).

### Running a script

```bash
chmod +x script.sh    # give it execute permission, once
./script.sh           # run it, the shebang picks bash
bash script.sh        # run it with bash directly, no chmod needed
bash -n script.sh     # only check the syntax, don't run anything
```

`./` means "in this folder". A plain `script.sh` is only looked for in `$PATH`, so you get `command not found`.

### Comments

```bash
# a comment on its own line
echo "hi"    # a comment after a command
```

### Variables and quotes

```bash
NAME="Saket"             # no spaces around =
echo "Hello $NAME"       # double quotes: Hello Saket
echo 'Hello $NAME'       # single quotes: Hello $NAME, printed as written
echo "${NAME}_backup"    # braces when text follows the name
TODAY=$(date +%F)        # save a command's output
```

Quote variables: `"$FILE"`. Without quotes a name with a space becomes two words.

### Reading input

```bash
read -r -p "Enter a number: " NUM
```

`-p` shows the question on the same line, `-r` keeps backslashes as they are.

### Command-line arguments

| Variable | Meaning |
|---|---|
| `$0` | the script, as it was called (`./args_demo.sh`) |
| `$1`, `$2` ... | 1st, 2nd ... argument |
| `$#` | how many arguments |
| `"$@"` | all arguments, each one separate. `"two words"` stays one |
| `$?` | exit code of the last command, 0 = success |
| `${1:-}` | `$1`, or empty if it's missing. Safe under `set -u` |

```bash
if [ $# -eq 0 ]; then
  echo "Usage: ./greet.sh <name>"
  exit 1
fi
echo "Hello, $1!"
```

---

## 2. Operators and conditionals

### Strings

```bash
[ "$A" = "$B" ]     # equal
[ "$A" != "$B" ]    # not equal
[ -z "$A" ]         # empty
[ -n "$A" ]         # not empty
```

`=` compares exactly, so `Y` is not `y` (Day 16). `[[ "$A" == [Yy] ]]` accepts both.

### Numbers

```bash
[ "$N" -eq 5 ]    # equal
[ "$N" -ne 5 ]    # not equal
[ "$N" -lt 5 ]    # less than
[ "$N" -le 5 ]    # less or equal
[ "$N" -gt 5 ]    # greater than
[ "$N" -ge 5 ]    # greater or equal
```

A word where a number should be gives `integer expression expected`. Check first: `[[ "$N" =~ ^-?[0-9]+$ ]]`.

### Files

| Test | True when |
|---|---|
| `-e` | it exists |
| `-f` | it's a normal file |
| `-d` | it's a folder |
| `-r` / `-w` / `-x` | I can read / write / run it |
| `-s` | it exists and isn't empty |

```bash
[ -d "$LOG_DIR" ] || { echo "Error: $LOG_DIR does not exist"; exit 1; }
```

### if / elif / else

```bash
if [ "$NUM" -gt 0 ]; then
  echo "positive"
elif [ "$NUM" -lt 0 ]; then
  echo "negative"
else
  echo "zero"
fi
```

Spaces inside the brackets matter: `[ "$A" = "$B" ]`, not `["$A"="$B"]`.

### && || !

```bash
mkdir -p backups && echo "ready"            # 2nd runs only if the 1st worked
cd /nope || { echo "no folder"; exit 1; }    # 2nd runs only if the 1st failed
if ! systemctl is-active --quiet nginx; then
  echo "nginx is down"
fi
```

### case

```bash
case "${1:-}" in
  start) echo "starting" ;;
  stop)  echo "stopping" ;;
  *)     echo "Usage: $0 start|stop"; exit 1 ;;
esac
```

`*)` catches everything else, `;;` ends each block. Cleaner than a long `if / elif`.

### [ ] or [[ ]]

`[ ]` works in every shell. `[[ ]]` is bash only, but understands `&&`, `||`, patterns like `*.log` and regex with `=~`, and is safer with empty variables.

---

## 3. Loops

### for

```bash
for fruit in apple banana mango; do
  echo "Fruit: $fruit"
done

for i in {1..10}; do echo "$i"; done             # a range

for ((i = 1; i <= 5; i++)); do echo "$i"; done   # C-style
```

### while

```bash
NUM=5
while [ "$NUM" -ge 0 ]; do
  echo "$NUM"
  NUM=$((NUM - 1))    # without this line the loop never ends
done
```

### until

```bash
COUNT=1
until [ "$COUNT" -gt 3 ]; do
  echo "try $COUNT"
  COUNT=$((COUNT + 1))
done
```

The opposite of `while`: it runs as long as the check is false.

### break and continue

```bash
for i in {1..10}; do
  [ "$i" -eq 3 ] && continue    # skip 3
  [ "$i" -eq 6 ] && break       # stop at 6
  echo "$i"
done
# 1 2 4 5
```

### Looping over files

```bash
for file in /var/log/*.log; do
  [ -e "$file" ] || continue    # if nothing matches, $file is the text "*.log" itself
  echo "$file: $(wc -l < "$file") lines"
done
```

### Looping over a file or command output

```bash
while IFS= read -r line; do
  echo "server: $line"
done < servers.txt

grep "ERROR" app.log | while IFS= read -r line; do
  echo "$line"
done
```

`IFS=` keeps spaces at the start of a line, `-r` keeps backslashes. A loop after `|` runs in a separate shell, so a counter changed inside is lost after `done`. If I need it later: `done < file` or `done < <(cmd)`.

---

## 4. Functions

```bash
greet() {
  echo "Hello, $1!"    # $1 here is the function's own argument
}

greet "Saket"          # call it without brackets
```

The function has to be above the line that calls it, bash reads top to bottom.

### return vs echo

```bash
is_big() {
  if [ "$1" -gt 100 ]; then
    return 0    # yes
  fi
  return 1      # no
}

get_date() {
  date +%F
}

is_big 150 && echo "big"    # return = a yes/no exit code, 0 to 255
TODAY=$(get_date)           # echo = text, caught with $( )
```

### local

```bash
NAME="global"

change() {
  local NAME="inside"
  echo "$NAME"
}

change          # inside
echo "$NAME"    # global, not touched
```

Without `local` the function changes the script's variable too (Day 18).

---

## 5. Text processing

### grep

```bash
grep "ERROR" app.log              # lines with ERROR
grep -i "error" app.log           # ignore upper/lower case
grep -n "CRITICAL" app.log        # with line numbers: 14:...
grep -c "ERROR" app.log           # how many lines match
grep -v "DEBUG" app.log           # lines WITHOUT DEBUG
grep -E "ERROR|Failed" app.log    # either word
grep -r "TODO" ./scripts          # every file in a folder
grep -q "ERROR" app.log && echo "has errors"    # no output, just yes or no
```

grep exits with 1 when it finds nothing. Under `set -e` that stops the script, so add `|| true` (Day 20).

### awk

```bash
awk '{print $1}' file                       # 1st column, split on spaces
awk -F: '{print $1}' /etc/passwd            # -F sets the separator
awk '{print $NF}' file                      # last column
awk '$3 > 100 {print $1}' file              # only rows where column 3 > 100
awk '/ERROR/ {n++} END {print n+0}' app.log # count, END runs after the last line
awk -F, 'NR > 1 {sum += $2} END {print sum}' data.csv    # skip the header, add up column 2
awk -F: 'BEGIN {print "Users:"} {print $1}' /etc/passwd   # BEGIN runs once before the first line
```

`NR` = line number, `NF` = number of columns. `n+0` prints `0` instead of an empty line when nothing matched.

### sed

```bash
sed 's/old/new/' file         # first match on each line
sed 's/old/new/g' file        # every match
sed -n '5,10p' file           # print only lines 5 to 10
sed '/^#/d' file              # delete comment lines
sed '/^$/d' file              # delete empty lines
sed -i 's/old/new/g' file     # change the file itself
sed -i.bak 's/old/new/g' file # same, and keep the original as file.bak
sed -i 's/\r$//' script.sh    # remove Windows line endings (Day 20)
sed -E 's/^([0-9]+):/Line \1: /' # ( ) remembers a part, \1 puts it back
```

Run it without `-i` first and look at the output. `-i` has no undo.

### cut

```bash
cut -d: -f1 /etc/passwd    # 1st field, : separated
cut -d, -f2,4 data.csv     # fields 2 and 4
cut -c1-10 file            # characters 1 to 10
```

`cut` splits on one exact character. For "any number of spaces" use `awk`.

### sort

```bash
sort file            # A to Z
sort -n file         # as numbers
sort -rn file        # numbers, biggest first
sort -u file         # and remove duplicates
sort -h sizes.txt    # understands 4K, 512M, 2G (du -h output)
sort -t, -k2 file    # by column 2, comma separated
```

### uniq

```bash
sort file | uniq       # remove duplicates
sort file | uniq -c    # count each line
sort file | uniq -d    # only lines that repeat
```

`uniq` only compares neighbours, so `sort` first. And the lines have to be exactly the same: clean out dates and IDs before counting (Day 20).

### tr

```bash
echo "hello" | tr 'a-z' 'A-Z'       # HELLO
tr -d '\r' < win.txt > linux.txt    # delete a character
echo " 12% " | tr -dc '0-9'         # keep only digits: 12
echo "a  b   c" | tr -s ' '         # squeeze repeated spaces: a b c
```

### wc

```bash
wc -l file      # lines
wc -w file      # words
wc -c file      # bytes
wc -l < file    # only the number, without the file name
```

### head and tail

```bash
head -n 5 file         # first 5 lines
tail -n 20 file        # last 20 lines
tail -n +2 data.csv    # from line 2 on, skips the header
tail -f app.log        # keep showing new lines, Ctrl+C to stop
tail -F app.log        # same, but keeps going after the log is rotated
```

---

## 6. One-liners I'd actually use

```bash
# delete .log files older than 7 days (run with -print first, then -delete)
find /var/log/myapp -name "*.log" -mtime +7 -print
find /var/log/myapp -name "*.log" -mtime +7 -delete

# lines in every .log file, plus a total
wc -l /var/log/myapp/*.log

# replace a string in every .conf file, keeping .bak copies
sed -i.bak 's/old.example.com/new.example.com/g' /etc/myapp/*.conf

# is nginx running?
systemctl is-active --quiet nginx && echo "nginx up" || echo "nginx DOWN"

# alert when / is 80% full or more
USED=$(df --output=pcent / | tail -n 1 | tr -dc '0-9'); [ "$USED" -ge 80 ] && echo "ALERT: / is ${USED}% full"

# top 5 most common error messages (fit the sed to your log format)
grep "ERROR" app.log | sed -E 's/^.*\[ERROR\] *//; s/ - [0-9]+$//' | sort | uniq -c | sort -rn | head -5

# CSV: column 1 where column 3 is over 100, skipping the header
awk -F, 'NR > 1 && $3 > 100 {print $1}' data.csv

# follow a log live and show only errors
tail -F app.log | grep --line-buffered -iE "error|critical"

# 10 biggest folders in /var
sudo du -xh --max-depth=1 /var | sort -rh | head -10

# top 5 processes by CPU
ps -eo pid,user,%cpu,%mem,comm --sort=-%cpu | head -n 6

# HTTP status code of a website
curl -s -o /dev/null -w "%{http_code}\n" https://example.com
```

---

## 7. Error handling and debugging

### Exit codes

```bash
ls /nope
echo $?    # 2, ls failed
exit 0     # success
exit 1     # something went wrong
```

`$?` changes after every command, even after an `echo`. Save it straight away: `STATUS=$?` (Day 18).

### Strict mode

```bash
#!/bin/bash
set -euo pipefail
```

| Flag | What it does |
|---|---|
| `set -e` | stop at the first command that fails |
| `set -u` | stop when a variable was never set |
| `set -o pipefail` | a pipe fails if any part fails, not only the last one |

`set -e` doesn't stop on a failure inside an `if` check or next to `||` / `&&`, because there it's handled.
`ls /nope | wc -l` exits with 0 without pipefail and 2 with it (Day 18).

### set -x

```bash
bash -x script.sh    # print every command before it runs
set -x               # turn it on inside a script
set +x               # and off again
```

Each traced line starts with `+` and shows the variables already filled in. The first thing to try when a script does something I didn't expect.

### trap

```bash
TMP=$(mktemp -d)
cleanup() {
  rm -rf "$TMP"
  echo "cleaned up"
}
trap cleanup EXIT
```

`EXIT` runs whenever the script ends: normally, after `exit 1`, or when `set -e` stops it. So temp files never get left behind.

---

## 8. Mistakes and gotchas

The ones with a day are mistakes I made myself.

| What happened | Why | Fix |
|---|---|---|
| `./variable.sh: No such file or directory` | typo, the file was `variables.sh` | Tab to complete names (Day 16) |
| `Please answer y or n.` when I typed `Y` | `=` compares exactly | `[[ "$A" == [Yy] ]]` (Day 16) |
| code typed into the terminal instead of running the file | an `exit 1` there closes the whole terminal | always run `./script.sh` (Day 17) |
| `git add` added no screenshots | folder was `screenshot`, my links said `Screenshot`. Windows doesn't care about case, Git does | same name everywhere (Day 18) |
| `touch: cannot touch '/var/logs/...'` | the folder is `/var/log` | copy paths instead of typing them (Day 19) |
| `/bin/bash^M: bad interpreter` | Windows line endings `\r\n` from Git | `sed -i 's/\r$//' file` (Day 20) |
| every `uniq -c` count was 1 | each line ended with a random number | clean the lines before counting (Day 20) |
| works by hand, not from cron | cron has almost no `PATH` and doesn't start in my folder | full paths, `SCRIPT_DIR` (Day 19) |
| `((i++))` stopped a `set -e` script | `i++` on 0 counts as false | `i=$((i + 1))` |
| `local x=$(cmd)` didn't stop when cmd failed | `local` hides the exit code | `local x` on one line, `x=$(cmd)` on the next |
| `cmd && A \|\| B` ran B although cmd worked | `B` also runs when `A` fails, it's not a real if/else | use `if / else` when it matters |
