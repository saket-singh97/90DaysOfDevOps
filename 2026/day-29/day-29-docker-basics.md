# Introduction to Docker (Day 29)

Docker is the first new topic after the revision day. I used it once before, on Day 8, on an AWS server with `sudo docker run`. Today I installed it properly on my own machine and went through the basics one by one.

Setup: Ubuntu 22.04 on WSL2, Docker Engine installed inside Ubuntu.

---

## Task 1: What is Docker?

### What is a container, and why do we need them?

A container is my app packed together with everything it needs to run: the code, the runtime, the libraries and the config. It runs as a normal process on the host, but it can only see its own files, its own processes and its own network.

Why it matters: "it works on my machine" stops being a problem. The same image runs the same way on my laptop, in a CI pipeline and on a production server, because everything the app needs is inside it.

### Containers vs virtual machines

| | Container | Virtual machine |
|---|---|---|
| What's inside | the app and its libraries | a full operating system with its own kernel |
| Kernel | shares the host's kernel | has its own |
| Size | usually MBs | usually GBs |
| Start time | about a second, it's just a process | a minute or more, a whole OS boots |
| Isolation | good, but the kernel is shared | stronger, hardware is virtualised |
| How many on one machine | many | a few |

The difference in one line: a VM pretends to be a whole computer, a container is an isolated process on a computer that already exists.

I saw this for real in Task 3: my WSL is Ubuntu 22.04 and the container was Ubuntu 26.04, but `uname -r` printed the same kernel in both, `6.18.58.1-microsoft-standard-WSL2`. A different OS on top, the same kernel underneath. A VM would have its own.

### Docker architecture

```text
  me
  |  docker run nginx
  v
docker client (CLI) ----REST API----> dockerd (Docker daemon)
                                        |        |
                       not on my machine?        | creates and runs
                       docker pull               v
                                        |     containers
                                        v     (running images)
                              registry (Docker Hub)
                              stores images: nginx, ubuntu, hello-world
```

- **Client**: the `docker` command I type. It doesn't run anything itself, it only sends my request to the daemon
- **Daemon** (`dockerd`): the background service that does the real work: pulls images, creates and runs containers, handles networks and volumes
- **Image**: a read-only template, like a class in programming. `nginx` is an image
- **Container**: a running copy of an image, like an object made from that class. I can run many containers from one image
- **Registry**: where images are stored. Docker Hub is the default, `docker pull nginx` downloads from there

---

## Task 2: Install Docker

### Before: which `docker` was I running?

```bash
which -a docker
docker version
```

![before](Screenshot/01-before.png)

Docker Desktop is installed on my Windows side, and its folder is in the Windows `PATH` that WSL inherits. So `docker` in Ubuntu was the **Windows** CLI: `OS/Arch: windows/amd64`, `Context: desktop-linux`. It tried to reach Docker Desktop through a Windows pipe and failed with `failed to connect to the docker API at npipe:////./pipe/dockerDesktopLinuxEngine`, because Desktop wasn't running. There was no `Server:` part at all.

I didn't want two Dockers on one machine, so I left Desktop off and installed Docker Engine inside Ubuntu, the way it runs on a Linux server.

### Install Docker Engine inside Ubuntu

Docker's own apt repository, the same way as on a Linux server:

```bash
sudo apt-get update
sudo apt-get install -y ca-certificates curl
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
sudo apt-get update
sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
sudo usermod -aG docker $USER
```

- the GPG key lets apt check that the packages really come from Docker
- `usermod -aG docker` adds me to the `docker` group, so I don't need `sudo` for every command. It only works after a new login, so I closed the Ubuntu window and opened a new one

```bash
hash -r
which -a docker
docker version
systemctl is-active docker
```

![docker version](Screenshot/02-docker-version.png)

- `which -a docker` now finds `/usr/bin/docker` first (`/bin/docker` is the same file, `/bin` points to `/usr/bin` on Ubuntu). The Windows one is still in the list, but it comes after, so it never runs
- `docker version` has both parts now: `Client: Docker Engine - Community` and `Server: Docker Engine - Community`, both `29.10.1`, `linux/amd64`. The server part only shows when the client can talk to the daemon
- the server also lists `containerd v2.4.2` and `runc 1.5.3`. dockerd hands the actual container work to containerd, and runc is what starts the process
- no `sudo` needed, so the `docker` group worked after the new login
- `systemctl is-active docker` says `active`, systemd starts the daemon for me

### hello-world

```bash
docker run hello-world
```

![hello world](Screenshot/03-hello-world.png)

First run: `Unable to find image 'hello-world:latest' locally`, then `Pulling from library/hello-world`, then the message. The 4 steps it prints are the architecture from Task 1: the client contacted the daemon, the daemon pulled the image from Docker Hub, created a container from it, and streamed the output back to my terminal.

I ran it a second time and there was no pull at all, the image was already on my machine. The message came instantly.

---

## Task 3: Run real containers

### Nginx

```bash
docker run -d -p 8080:80 --name my-nginx nginx
docker ps
curl -s http://localhost:8080 | grep title
```

![nginx](Screenshot/04-nginx.png)

- `-d` gave me back my terminal and printed only the container ID
- the pull came in several layers, each `Pull complete`. An image is a stack of layers, not one file
- `docker ps`: `Up`, and `PORTS` says `0.0.0.0:8080->80/tcp`. Port 8080 on my machine goes to port 80 inside the container
- `curl` got `<title>Welcome to nginx!</title>`

Then `http://localhost:8080` in my Windows browser:

![nginx in browser](Screenshot/04b-nginx-browser.png)

Nginx runs in a container, inside WSL, inside Windows, and the Windows browser still reached it on `localhost:8080`. WSL2 forwards `localhost` ports to Windows, so the `-p 8080:80` port was enough.

### Ubuntu, interactive

```bash
uname -r
docker run -it --name my-ubuntu ubuntu bash
```

Inside the container:

```bash
cat /etc/os-release | head -2
uname -r
hostname
whoami
echo $$
ls /
exit
```

![ubuntu](Screenshot/05-ubuntu.png)

- the prompt changed to `root@57122c65288e`: I'm root inside, and the hostname is the container ID
- `/etc/os-release` says **Ubuntu 26.04.1 LTS**, my WSL is 22.04
- `uname -r` is `6.18.58.1-microsoft-standard-WSL2` both outside and inside. Same kernel, that's the container vs VM difference in one command
- `echo $$` printed `1`. bash is process number 1 in the container, there's no systemd, no boot, only the one process I asked for
- `ls /` shows a normal Linux tree. I typed `ks /` first by mistake
- `exit` ended bash, and with it the container

### List, stop, remove

```bash
docker ps
docker ps -a
docker stop my-nginx
docker rm my-nginx my-ubuntu
docker ps -a
```

![ps stop rm](Screenshot/06-ps-stop-rm.png)

- `docker ps` showed only `my-nginx`, the only one still running
- `docker ps -a` showed all 4: `my-ubuntu` `Exited (0)` after my `exit`, `my-nginx` `Up`, and two `hello-world` containers `Exited (0)`. Every `docker run` makes a new container, and it stays after it stops until I remove it
- `docker stop my-nginx`, then `docker rm my-nginx my-ubuntu`. A running container can't be removed without stopping it first, or `rm -f`
- the last `docker ps -a` shows names I never gave: `funny_leakey` and `nice_pare`. Without `--name`, Docker makes one up

---

## Task 4: Explore

### Detached vs attached

```bash
docker run --name attached nginx
```

The terminal stays stuck on nginx's log. Ctrl+C, then:

```bash
docker ps -a
docker run -d nginx
docker ps
```

![detached](Screenshot/07-detached.png)

Without `-d`, nginx took over my terminal and printed its log there. Ctrl+C didn't just give the terminal back, it stopped nginx: the log shows every worker process exiting and then `1#1: exit`. `docker ps -a` shows `attached` as `Exited (0)`.

With `-d`, I got only the ID back and the container kept running: `Up 4 seconds`, name `zealous_edison` (made up again), and `PORTS` is just `80/tcp`. No `-p`, so nothing on my machine points to it.

| | attached (`docker run nginx`) | detached (`docker run -d nginx`) |
|---|---|---|
| my terminal | shows the container's log, blocked | free right away |
| Ctrl+C | stops the container | nothing to stop, it's in the background |
| good for | a quick look at the output | servers like nginx |

### Name, port, logs, exec

```bash
docker run -d --name web -p 8081:80 nginx
curl -s -o /dev/null -w "%{http_code}\n" http://localhost:8081
docker logs --tail 3 web
docker exec web nginx -v
docker exec -it web bash
```

Inside:

```bash
cat /etc/os-release | head -1
ls /usr/share/nginx/html
exit
```

![name port logs exec](Screenshot/08-name-port-logs-exec.png)

- `--name web` let me use `web` in every command after, no IDs to copy
- `-p 8081:80` and `curl` got `200`
- `docker logs --tail 3 web`: nginx's last lines, including my curl: `172.17.0.1 ... "GET / HTTP/1.1" 200 ... "curl/7.81.0"`. `172.17.0.1` is my WSL as the container sees it, the gateway of Docker's network
- `docker exec web nginx -v` ran one command inside the running container: `nginx/1.31.10`
- `docker exec -it web bash` opened a shell inside. The nginx image is built on **Debian 13 (trixie)**, not Ubuntu. Every image picks its own base
- `/usr/share/nginx/html` has `index.html`, the welcome page I saw in the browser, and `50x.html`
- `exit` left only my shell. Unlike in Task 3, the container kept running, because bash wasn't its main process, nginx is

### Clean up

```bash
docker rm -f $(docker ps -aq)
docker ps -a
docker images
docker rmi $(docker images -q)
docker images
```

![clean up](Screenshot/09-cleanup.png)

- `docker ps -aq` lists only the IDs of all containers, `rm -f` stops and removes them in one go: 5 containers
- `docker images` before removing: `hello-world` 25.9 kB, `nginx` 243 MB, `ubuntu` 163 MB on disk. The content size is much smaller, 66.8 MB for nginx: that's the compressed download, on disk the layers are unpacked
- `docker rmi $(docker images -q)`: `Untagged` and `Deleted: sha256:...` for each. Images can only go once no container uses them, that's why containers first
- both lists are empty, the machine is clean again

---

## What I learned

- A container is a process, not a small computer. bash was PID 1, and the kernel was the host's kernel even with a different Ubuntu on top
- `docker version` tells you if the daemon is really there. No `Server:` part means the client is talking to nobody
- Check which `docker` you run. In WSL it was the Windows one from Docker Desktop until I installed Docker Engine in Ubuntu
- Image vs container: one `nginx` image, many containers from it. Every `docker run` makes a new container that stays until `docker rm`
- `-d` for anything that should keep running, `-it` to look around, `--name` so I don't need IDs, `-p host:container` to reach it from outside
- `docker logs` and `docker exec` let me look inside a running container without stopping it
- Cleanup order: containers first (`docker rm -f`), then images (`docker rmi`)
