# Shell Scripting Basics (Day 16)

Ubuntu 22.04 on WSL2. All 6 scripts are in this folder. I ran them from here:

```bash
cd "/mnt/s/Devops Training/90DaysOfDevOps/2026/day-16"
chmod +x *.sh
```

`chmod +x` gives the scripts execute permission (Day 10). This folder is on my Windows drive, where every file already shows `rwx`, so here it doesn't change anything, but on a normal Linux folder a script won't run without it.

---

## Task 1: My first script - `hello.sh`

```bash
#!/bin/bash
echo "Hello, DevOps!"
```

| Line | What it does |
|---|---|
| `#!/bin/bash` | the shebang. It tells Linux which program should run this file, here bash |
| `echo "Hello, DevOps!"` | prints the text on the screen |

Run it:

```bash
./hello.sh
```

`./` means "the file in this folder". Without it, Linux looks for `hello.sh` only in the system folders (`$PATH`) and says `command not found`.

### What happens without the shebang?

```bash
sed '1d' hello.sh > hello-noshebang.sh
chmod +x hello-noshebang.sh
head -n 1 hello-noshebang.sh
./hello-noshebang.sh
rm hello-noshebang.sh
```

- `sed '1d'` makes a copy of the script without line 1, the shebang
- `head -n 1` shows the first line is now the echo

![hello](Screenshot/01-hello.png)

`./hello.sh` printed `Hello, DevOps!`. The copy without the shebang printed it too, because when bash can't tell which program should run a file, it runs the file itself.
That only works when I start it from bash. If cron, another program or `sh` runs it, it can fail (`Exec format error`) or run in the wrong shell. So the shebang always goes on line 1.

---

## Task 2: Variables - `variables.sh`

```bash
#!/bin/bash
NAME="Saket"
ROLE="DevOps Engineer"

echo "Hello, I am $NAME and I am a $ROLE"
echo 'Single quotes: Hello, I am $NAME and I am a $ROLE'
echo "Double quotes: Hello, I am $NAME and I am a $ROLE"
```

| Line | What it does |
|---|---|
| `NAME="Saket"` | saves the text in a variable called NAME. No spaces around `=`, with spaces bash thinks NAME is a command |
| `$NAME` | puts the value of the variable there |
| `"double quotes"` | bash replaces `$NAME` with its value |
| `'single quotes'` | bash prints everything exactly as written, `$NAME` stays `$NAME` |

![variables](Screenshot/02-variables.png)

Double quotes replaced `$NAME` and `$ROLE` with `Saket` and `DevOps Engineer`. Single quotes printed `$NAME` and `$ROLE` exactly as written.
So I use double quotes when I want the value, and single quotes when I want the text as it is.

---

## Task 3: User input - `greet.sh`

```bash
#!/bin/bash
read -r -p "What is your name? " NAME
read -r -p "What is your favourite tool? " TOOL

echo "Hello $NAME, your favourite tool is $TOOL"
```

| Part | What it does |
|---|---|
| `read` | waits for me to type something and press Enter, then saves it in the variable |
| `-p "..."` | shows a question on the same line |
| `-r` | keeps a `\` as it is, without it bash eats backslashes |

![greet](Screenshot/03-greet.png)

The script waited for my answers and put them in the sentence: `Hello Saket Singh, your favourite tool is Linux`.
My name has a space in it and still stayed together, because `$NAME` is inside double quotes.

---

## Task 4: If-else

### `check_number.sh`

```bash
#!/bin/bash
read -r -p "Enter a number: " NUM

# stop early if it's not a whole number, otherwise the -gt check below gives an error
if ! [[ "$NUM" =~ ^-?[0-9]+$ ]]; then
  echo "'$NUM' is not a whole number"
  exit 1
fi

if [ "$NUM" -gt 0 ]; then
  echo "$NUM is positive"
elif [ "$NUM" -lt 0 ]; then
  echo "$NUM is negative"
else
  echo "The number is zero"
fi
```

| Part | What it does |
|---|---|
| `if [ ... ]; then` ... `fi` | runs the block only if the check is true. `fi` is `if` backwards and closes it |
| `-gt` / `-lt` | greater than / less than, for numbers |
| `elif` | "else if", the next check if the first one was false |
| `=~ ^-?[0-9]+$` | checks the input is a whole number: an optional minus, then only digits |
| `exit 1` | stops the script. 1 means it ended with an error, 0 means success |

![check number](Screenshot/04-check-number.png)

I ran it 4 times: `80` and `5` are positive, `-45` is negative, and `anjs` gave `'anjs' is not a whole number` instead of a bash error.
I didn't try `0` in the screenshot, the `else` part handles that case.

### `file_check.sh`

```bash
#!/bin/bash
read -r -p "Enter a file name: " FILE

if [ -f "$FILE" ]; then
  echo "$FILE exists"
elif [ -d "$FILE" ]; then
  echo "$FILE is a folder, not a file"
else
  echo "$FILE does not exist"
fi
```

| Test | True when |
|---|---|
| `-f` | it exists and is a normal file |
| `-d` | it exists and is a folder |
| `-e` | it exists at all, file or folder |
| `-x` | I can run it |

`"$FILE"` is in double quotes so a name with a space still works as one name.

![file check](Screenshot/05-file-check.png)

`hello.sh` and `greet.sh` exist, `nofile.txt` does not. `-f` only says yes for a real file.
I didn't try a folder in the screenshot, that would go to the `-d` part and print "is a folder, not a file".

---

## Task 5: Combine it all - `server_check.sh`

```bash
#!/bin/bash
SERVICE="nginx"

read -r -p "Do you want to check the status of $SERVICE? (y/n) " ANSWER

if [ "$ANSWER" = "y" ]; then
  systemctl status "$SERVICE" --no-pager | head -n 3
  if systemctl is-active --quiet "$SERVICE"; then
    echo "$SERVICE is active"
  else
    echo "$SERVICE is NOT active"
  fi
elif [ "$ANSWER" = "n" ]; then
  echo "Skipped."
else
  echo "Please answer y or n."
fi
```

| Part | What it does |
|---|---|
| `SERVICE="nginx"` | the service to check, in one place so it's easy to change |
| `[ "$ANSWER" = "y" ]` | compares text. `=` for text, `-eq` for numbers |
| `systemctl status ... \| head -n 3` | shows the first 3 lines of the status, `--no-pager` so it doesn't wait for `q` |
| `systemctl is-active --quiet` | prints nothing, just succeeds if the service is running. `if` uses that result |
| last `else` | for any answer that isn't y or n |

I ran it 3 times: `y`, `n`, and `y` again after stopping nginx:

```bash
./server_check.sh
./server_check.sh
sudo systemctl stop nginx
./server_check.sh
sudo systemctl start nginx
```

![server check](Screenshot/06-server-check.png)

With `y` it showed nginx `active (running)` and printed `nginx is active`. With `n` it printed `Skipped.` After `systemctl stop nginx` it showed `inactive (dead)` and `nginx is NOT active`.
When I first typed the code straight into the terminal I answered a capital `Y` and got `Please answer y or n.`, because `=` compares text exactly and `Y` is not `y`. `[[ "$ANSWER" == [Yy] ]]` would accept both.

---

## What I Learned

- The shebang on line 1 decides which program runs the script. Without it a script can run in the wrong shell or not run at all
- Variables have no spaces around `=`. Double quotes expand `$VAR`, single quotes keep the text exactly as written
- `read` takes input from the user, and `if / elif / else / fi` decides what to do with it. `-gt` and `-lt` compare numbers, `=` compares text, `-f` checks a file
- Always check the input. Bash compares text exactly, so `Y` is not `y`, and a word where a number should be breaks a `-gt` check
- Writing code straight into the terminal is not the same as running the `.sh` file. In my first try `exit 1` would have closed my whole terminal
