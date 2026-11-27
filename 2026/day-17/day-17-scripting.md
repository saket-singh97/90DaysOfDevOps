# Shell Scripting: Loops, Arguments & Error Handling (Day 17)

Ubuntu 22.04 on WSL2. All scripts are in this folder. I ran them from here:

```bash
cd "/mnt/s/Devops Training/90DaysOfDevOps/2026/day-17"
chmod +x *.sh
```

---

## Task 1: For loop

### `for_loop.sh`

```bash
#!/bin/bash
for fruit in apple banana mango orange grapes; do
  echo "Fruit: $fruit"
done
```

### `count.sh`

```bash
#!/bin/bash
for i in {1..10}; do
  echo "$i"
done
```

| Part | What it does |
|---|---|
| `for x in a b c; do ... done` | runs the block once for every item, `x` holds the current item |
| `{1..10}` | bash turns this into `1 2 3 ... 10` before the loop starts |

![for loops](Screenshot/01-for-loops.png)

`for_loop.sh` printed one line per fruit, 5 lines for 5 items. `count.sh` printed 1 to 10, because bash turned `{1..10}` into the 10 numbers before the loop started.
I first typed the loop straight into the terminal and then ran the script, the output was the same. The `#!/bin/bash` I typed at the prompt did nothing, because a line that starts with `#` is a comment for bash.

---

## Task 2: While loop - `countdown.sh`

```bash
#!/bin/bash
read -r -p "Enter a number: " NUM

if ! [[ "$NUM" =~ ^[0-9]+$ ]]; then
  echo "Please enter a positive whole number"
  exit 1
fi

while [ "$NUM" -ge 0 ]; do
  echo "$NUM"
  NUM=$((NUM - 1))
done
echo "Done!"
```

| Part | What it does |
|---|---|
| `while [ ... ]; do ... done` | keeps running the block as long as the check is true |
| `-ge 0` | greater than or equal to 0, so 0 also gets printed |
| `NUM=$((NUM - 1))` | `$(( ))` does maths. Without this line NUM never changes and the loop never ends |

A `for` loop is for a known list, a `while` loop is for "keep going until something changes".

![countdown](Screenshot/02-countdown.png)

I entered `30`. The loop printed 30 down to 0, then stopped because -1 is not `-ge 0`, and printed `Done!`.
My first try I typed the code straight into the terminal instead of running `./countdown.sh`. That's risky, the `exit 1` inside would close the whole terminal. I didn't try a word in the screenshot, the check at the top stops it before the loop.

---

## Task 3: Command-line arguments

### `greet.sh`

```bash
#!/bin/bash
if [ $# -eq 0 ]; then
  echo "Usage: ./greet.sh <name>"
  exit 1
fi

echo "Hello, $1!"
```

### `args_demo.sh`

```bash
#!/bin/bash
echo "Script name: $0"
echo "Total arguments: $#"
echo "All arguments: $@"

for arg in "$@"; do
  echo "- $arg"
done
```

| Variable | What it holds |
|---|---|
| `$0` | the script, exactly as I called it, here `./args_demo.sh` |
| `$1`, `$2` ... | the 1st, 2nd ... argument after the script name |
| `$#` | how many arguments were given |
| `"$@"` | all arguments, each one kept separate. Always in double quotes, so `"two words"` stays one argument |
| `$?` | the exit code of the last command, 0 = success |

Arguments are better than `read` for automation: `./deploy.sh staging` works in a pipeline, a question waiting for typing doesn't.

```bash
./greet.sh
./greet.sh Saket
echo $?
./args_demo.sh one "two words" three
```

![greet and args](Screenshot/03-greet-args.png)

Without a name, `greet.sh` printed the usage line and stopped with `exit 1`. With `Saket` it printed `Hello, Saket!` and `echo $?` gave `0`, so it ended fine.
`args_demo.sh` counted 3 arguments, not 4. `"two words"` stayed one argument because of the quotes, and the loop over `"$@"` printed it on one line.

---

## Task 4: Install packages - `install_packages.sh`

```bash
#!/bin/bash
if [ "$EUID" -ne 0 ]; then
  echo "Please run as root: sudo ./install_packages.sh"
  exit 1
fi

PACKAGES=("nginx" "curl" "wget" "tree")

echo "Updating the package list..."
apt-get update -qq

for pkg in "${PACKAGES[@]}"; do
  if dpkg -s "$pkg" 2>/dev/null | grep -q "Status: install ok installed"; then
    echo "$pkg is already installed, skipping"
  else
    echo "$pkg is missing, installing..."
    if apt-get install -y -qq "$pkg" > /dev/null; then
      echo "$pkg installed"
    else
      echo "Failed to install $pkg"
    fi
  fi
done
```

| Part | What it does |
|---|---|
| `"$EUID" -ne 0` | `EUID` is my user id, root is 0. If I'm not root, stop before touching apt |
| `PACKAGES=(...)` | an array, a list in one variable. `"${PACKAGES[@]}"` gives every item |
| `apt-get update -qq` | gets the latest package list once, otherwise an install can fail with "Unable to locate package". `-qq` keeps it quiet |
| `dpkg -s ... \| grep -q "install ok installed"` | `dpkg -s` shows a package's status. Checking the exact line also catches packages that were removed but left config behind |
| `-y` | says yes to the install question, a script can't type it |

`tree` is not in the task, I added it because the other 3 were already installed, so I could also see the install path.

I ran it 3 times: without sudo, with sudo, and with sudo again:

```bash
./install_packages.sh
sudo ./install_packages.sh
sudo ./install_packages.sh
```

![install packages](Screenshot/04-install.png)

Without sudo the root check stopped the script on the first line with my message, before apt was touched. With sudo it asked for my password, updated the package list, skipped nginx, curl and wget because `dpkg -s` showed them as installed, and installed only `tree`.

![install again](Screenshot/04b-install.png)

Third run: all 4 packages were already there, so it skipped every one and installed nothing. Because of the `dpkg -s` check, running the script again is safe, it only installs what's missing.

---

## Task 5: Error handling

### `safe_script.sh`

```bash
#!/bin/bash
set -e

DIR="/tmp/devops-test"

mkdir "$DIR" || echo "Directory $DIR already exists"
cd "$DIR" || { echo "Could not go into $DIR"; exit 1; }
echo "created by safe_script.sh" > test.txt || { echo "Could not create the file"; exit 1; }

echo "Done: $DIR/test.txt"
ls -l "$DIR"
```

### `set_e_demo.sh`

A tiny extra script to see what `set -e` really does:

```bash
#!/bin/bash
set -e

echo "before the error"
ls /does-not-exist
echo "after the error (this never prints)"
```

| Part | What it does |
|---|---|
| `set -e` | stop the whole script as soon as a command fails |
| `cmd \|\| echo "..."` | run the echo only if `cmd` failed. A failure on the left of `\|\|` does not stop the script, because I handled it |
| `{ echo "..."; exit 1; }` | print a message and stop on purpose |
| `set -u` | (not used here) stop if I use a variable that was never set |
| `set -o pipefail` | (not used here) a pipe fails if any part fails, not only the last one |

```bash
./safe_script.sh
./safe_script.sh
./set_e_demo.sh
echo $?
```

![safe script](Screenshot/05-safe-script.png)

First run: `mkdir` made the folder, the script wrote `test.txt` (26 bytes) and printed `Done`.
Second run: `mkdir` failed with `File exists`, but the script did not stop. The failure was on the left of `||`, so `set -e` let it go, my message printed, and the rest ran.
`set_e_demo.sh` printed `before the error`, then `ls` failed and the script stopped right there, so the last echo never printed. `echo $?` gave `2`, the exit code of the `ls` that failed. The script ends with the code of the command that broke it.

Clean up after:

```bash
rm -rf /tmp/devops-test
```

---

## What I Learned

- A `for` loop goes over a known list. A `while` loop keeps going until the check is false, and I have to change the variable myself or it never ends
- `$1`, `$#`, `$@` and `$0` let a script take input from the command line, which works in automation where nobody is there to type. `"$@"` in quotes keeps `"two words"` as one argument
- A script that installs things should check first: `$EUID` for root, `dpkg -s` before installing. Then running it again is safe
- `set -e` stops the script at the first failed command, but not when I handle the failure with `||`. The script then exits with the code of the command that failed
- Run the `.sh` file, don't type the code into the terminal. An `exit` typed there closes the terminal, not a script
