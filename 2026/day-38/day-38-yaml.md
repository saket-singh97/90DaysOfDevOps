# Day 38 – YAML Basics

YAML is a simple text format for settings. Docker Compose files are YAML, and CI/CD pipelines are YAML too. I've been using it since Day 33, but today I learned its rules properly.

**The basic rules:**

- write `name: value`, with a space after the `:`
- use spaces to show what is inside what. Never use the Tab key
- things on the same level must start in the same column

**My files today:**

| File | What's in it |
|---|---|
| [person.yaml](person.yaml) | details about me |
| [server.yaml](server.yaml) | details of a server for my Day 36 book-shelf app |
| [surprises.yaml](surprises.yaml) | values that change if I forget the quotes |
| [spot-the-difference/](spot-the-difference/) | the two blocks from Task 6 |
| [show.py](show.py) | a small script that shows how the computer reads my file |

`show.py` prints 3 things for each line: the name, the type, and the value. The types are:

| Type | Meaning | Example |
|---|---|---|
| `str` | text | `git` |
| `int` | whole number | `3` |
| `float` | number with a dot | `1.5` |
| `bool` | yes or no | `true` |
| `list` | many items | `[cricket, music]` |

---

## Task 1 and 2: Simple values and lists

I wrote `person.yaml` by hand in nano:

```yaml
---
name: Saket Singh
role: Infrastructure and deployments, learning DevOps
experience_years: 3
learning: true
tools:
  - git
  - docker
  - bash
  - aws
  - kubernetes
hobbies: [cricket, music]
```

Then I checked it:

```bash
D38="/mnt/s/Devops Training/90DaysOfDevOps/2026/day-38"
cd "$D38"
cat person.yaml
grep -nP '\t' person.yaml || echo "no tabs"    # look for tabs
python3 show.py person.yaml
```

![person](Screenshot/01-person.png)

- `no tabs`: good, I used only spaces
- `name` is text, `experience_years` is a number, `learning` is true/false, and `tools` and `hobbies` are lists
- my mistake: I first saved the file with the sample text `<number>` and `<hobby1>` still in it. You can see it in the first `cat`. I opened nano again and fixed it

**Two ways to write a list:**

```yaml
# way 1: one item per line, with a dash
tools:
  - git
  - docker

# way 2: all in one line
hobbies: [cricket, music]
```

Both give the same kind of list. Way 1 is easier to read when there are many items.

---

## Task 3: Values inside values

In `server.yaml`, `user` is inside `credentials`, and `credentials` is inside `database`. Each level gets 2 more spaces:

```yaml
database:
  host: shelf-db
  name: shelf
  credentials:
    user: shelf
    password: change-me
```

```bash
cat server.yaml
python3 show.py server.yaml
```

![server](Screenshot/02-server.png)

- `show.py` writes it as `database.credentials.user`, so I can see all 3 levels
- `port` is a number, but `ip` is text, because `192.0.2.10` has 3 dots

The IP and password here are only examples. Never put a real password in a file that goes to git.

---

## Task 4: Text with many lines, `|` and `>`

I wrote the same 3 commands two times in `server.yaml`, once with `|` and once with `>`. The last 2 lines of the screenshot above show the difference:

| Sign | What happens | Result |
|---|---|---|
| `\|` | keeps every line | 3 separate commands |
| `>` | joins all lines into one | 1 long line |

With `>` my script would not work, because `cd` would get all the other words too.

**When to use which:**

- `|` for scripts, where every line matters
- `>` for a long description

---

## Task 5: Check the file, break it, fix it

`yamllint` is a tool that checks YAML files for mistakes.

```bash
sudo apt update && sudo apt install -y yamllint
yamllint --version
yamllint person.yaml server.yaml && echo "both files are fine"
```

![yamllint](Screenshot/03-yamllint.png)

Both files passed. `yamllint` prints nothing when a file is fine, so I added the `echo`.

Then I made 2 broken copies. The original file didn't change:

```bash
sed 's/^  port/\tport/' server.yaml > ~/day38-tab.yaml       # a tab before port
yamllint ~/day38-tab.yaml
sed 's/^  port/   port/' server.yaml > ~/day38-space.yaml    # 3 spaces, not 2
yamllint ~/day38-space.yaml
```

![broken](Screenshot/04-broken.png)

| What I broke | Error |
|---|---|
| used a tab | `7:1 found character '\t' that cannot start any token` |
| 1 extra space | `7:8 mapping values are not allowed here` |

- `7:1` means line 7, character 1. So the error tells me where to look
- `\t` means a tab
- `mapping values are not allowed here` sounds confusing, but here it was only 1 extra space

Then I fixed it:

```bash
sed -i 's/^   port/  port/' ~/day38-space.yaml
yamllint ~/day38-space.yaml && echo "fixed"
rm ~/day38-tab.yaml ~/day38-space.yaml
```

![fixed](Screenshot/05-fixed.png)

---

## Task 6: Spot the difference

```yaml
# block 1, correct        # block 2, wrong
tools:                    tools:
  - docker                - docker
  - kubernetes              - kubernetes
```

In block 2 the two dashes are not in the same column.

```bash
cd spot-the-difference
python3 ../show.py block-1.yaml
python3 ../show.py block-2.yaml
yamllint block-2.yaml
cd ..
```

![difference](Screenshot/06-difference.png)

| Block | What the computer read | Items |
|---|---|---|
| 1 | `['docker', 'kubernetes']` | 2 |
| 2 | `['docker - kubernetes']` | **1** |

- Python gave no error for block 2. It just joined both tools into one item
- `yamllint` found the mistake: `wrong indentation` (wrong spaces)

This was the biggest lesson today. A wrong file doesn't always give an error.

---

## Extra: always use quotes when not sure

```bash
cat surprises.yaml
python3 show.py surprises.yaml
yamllint surprises.yaml
```

![surprises](Screenshot/07-surprises.png)

| I wrote | It became | With quotes |
|---|---|---|
| `1.10` | `1.1` | `"1.10"` stays the same |
| `no` | `False` | `"no"` stays the same |
| `22:22` | `1342` | `"22:22"` stays the same |

- `22:22` was read like hours and minutes: 22 x 60 + 22 = 1342
- `yamllint` gave a warning only for `no`, not for the other two
- not every tool does this. I tested with Python. But quotes are safe in every tool, and that's why the ports in my Compose files have quotes, like `"8036:3000"`

---

## 3 things I learned

1. **Spaces matter.** No tabs, and the same level starts in the same column. 1 extra space broke my file
2. **No error doesn't mean it's correct.** My 2 tools became 1 item, and Python said nothing. So I run `yamllint` first
3. **Use quotes when not sure.** `1.10`, `no` and `22:22` all changed without them
