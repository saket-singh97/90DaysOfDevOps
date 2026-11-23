# Networking Concepts: DNS, IP, Subnets & Ports (Day 15)

Ubuntu 22.04 on WSL2. Today was more about understanding than running commands, so most of this is in my own words, with a few commands to check it on my machine.

---

## Task 1: DNS - how names become IPs

### What happens when I type `google.com` in the browser

1. The browser and my OS first check their own cache and `/etc/hosts`. If the IP is there, done.
2. If not, they ask a DNS resolver (my router, my ISP, or something like 8.8.8.8).
3. If the resolver doesn't know either, it asks a root server, which points to the `.com` servers, which point to Google's own DNS servers. Those give the real answer: the A record.
4. The resolver gives me the IP and keeps it for as many seconds as the TTL says. Then the browser connects to that IP on port 443.

### Record types

| Record | What it holds | Example |
|---|---|---|
| `A` | name → IPv4 address | `google.com → 142.251.223.238` |
| `AAAA` | name → IPv6 address | `google.com → 2404:6800:...` |
| `CNAME` | name → another name (an alias) | `www.github.com → github.com` |
| `MX` | which server gets the email for this domain | `google.com → smtp.google.com` |
| `NS` | which servers are in charge of this domain's DNS | `google.com → ns1.google.com` |

### On my machine

| Command | How it works | Why I use it |
|---|---|---|
| `dig google.com` | asks my DNS server and prints the full answer | to find the A record and the TTL |
| `dig @8.8.8.8 google.com` | asks Google's DNS directly | on WSL the normal answer comes from the WSL DNS proxy, this shows the real TTL |
| `dig google.com AAAA +short` | asks only for the IPv6 record | to see the AAAA record |
| `dig www.github.com CNAME +short` | asks only for the alias | to see a real CNAME |
| `dig github.com CNAME +short` | asks for an alias on the main name | to compare with www |
| `dig google.com MX +short` | asks only for the mail record | to see which server gets Google's email |
| `dig google.com NS +short` | asks only for the name server record | to see which servers are in charge of google.com's DNS |

![dig](Screenshot/01-dig.png)

Through the WSL proxy, google.com gave 6 A records (`192.178.158.x`) with TTL **0**. Asking 8.8.8.8 directly gave 6 different IPs (`142.250.118.x`) with TTL **227**, so the answer can be cached for 227 seconds.
AAAA gave 4 IPv6 addresses. `www.github.com` is a CNAME to `github.com`, and `github.com` itself has no CNAME because it's the real name. MX gave `10 smtp.google.com`, the 10 is the priority (lower is tried first).
(I first typed `MX +short/ NS +short` as one command and dig gave "Invalid option". MX and NS have to be two separate commands.)

Then I ran NS on its own:

![dig ns](Screenshot/01b-dig-ns.png)

google.com has 4 name servers, `ns1` to `ns4.google.com`. These are Google's own DNS servers that hold the real answer. There are 4 so that DNS still works if one of them goes down.

---

## Task 2: IP addressing

### What is an IPv4 address

An IPv4 address is 4 numbers from 0 to 255, separated by dots, like `192.168.1.10`. Each number is 8 bits, so the whole address is 32 bits.
One part of it is the network, the other part is the host (the machine inside that network). The CIDR (`/24`) says where the split is.

### Public vs private

| | Private | Public |
|---|---|---|
| Works on the internet? | no, only inside a network | yes |
| Unique? | no, every home and company reuses the same ones | yes, only one in the whole world |
| Example | `192.168.1.10` (home WiFi), `10.0.1.50` (AWS VPC) | `8.8.8.8` (Google DNS) |

A private machine reaches the internet through NAT: the router swaps the private IP for its own public one.

### Private ranges

| Range | CIDR |
|---|---|
| `10.0.0.0` - `10.255.255.255` | `10.0.0.0/8` |
| `172.16.0.0` - `172.31.255.255` | `172.16.0.0/12` |
| `192.168.0.0` - `192.168.255.255` | `192.168.0.0/16` |

A few other special ones:
- `127.0.0.1` - localhost, never leaves the machine
- `169.254.169.254` - on AWS, the address where an EC2 server asks about itself (instance metadata)
- `0.0.0.0` - when a service listens on it, it means "every address of this machine" (Day 14)

### On my machine

| Command | How it works | Why I use it |
|---|---|---|
| `ip -br addr show` | one short line per network card | quick view of all my IPs |
| `ip -4 addr show scope global` | only the IPv4 addresses that aren't loopback | to find my real IP fast |

![ip addresses](Screenshot/02-ip.png)

eth0 has `172.20.79.101/20`, which is inside `172.16.0.0/12`, so it's **private**. `lo` has `127.0.0.1`, the loopback. `fe80::...` is a local-only IPv6.
My machine has no public IP at all. When I go to the internet, my router swaps my private IP for its public one (NAT).

---

## Task 3: CIDR & subnetting

### What `/24` means

In `192.168.1.0/24` the first 24 bits (`192.168.1`) are the network part. The last 8 bits are for the machines, so the addresses go from `192.168.1.0` to `192.168.1.255`.
The bigger the number after the `/`, the smaller the network.

### Usable hosts

Usable hosts = total IPs - 2. The first IP is the network address and the last one is the broadcast address, so no machine can use them.

| CIDR | Subnet Mask | Total IPs | Usable Hosts |
|------|-------------|-----------|--------------|
| /24  | 255.255.255.0 | 256 | 254 |
| /16  | 255.255.0.0 | 65,536 | 65,534 |
| /28  | 255.255.255.240 | 16 | 14 |

A few more I'll see in real work:

| CIDR | Usable Hosts | Where I'll see it |
|------|--------------|-------------------|
| /20 | 4,094 | my WSL network, and the default subnets in AWS |
| /26 | 62 | a /24 split into 4 smaller subnets |
| /32 | 1 | exactly one IP, for example "allow only my IP" in a security group |

On AWS, every subnet loses 5 IPs instead of 2, because AWS keeps some for itself. So a /24 on AWS has 251 usable IPs.

### Why we subnet

- one big network gets messy and slow, smaller ones are easier to manage
- security: the database subnet can be private and the web subnet public, with rules between them
- so I don't waste IPs, every team or service gets only the size it needs

### Splitting a /24 into four /26

| Subnet | Usable IPs |
|---|---|
| `192.168.1.0/26` | `.1` - `.62` |
| `192.168.1.64/26` | `.65` - `.126` |
| `192.168.1.128/26` | `.129` - `.190` |
| `192.168.1.192/26` | `.193` - `.254` |

### On my machine

| Command | How it works | Why I use it |
|---|---|---|
| `sudo apt install -y ipcalc` | installs a small subnet calculator | so I don't do the math by hand |
| `ipcalc 192.168.1.0/24` | prints the mask, network, broadcast and host range | to check my table above |
| `ipcalc 192.168.1.0/28` | same for a /28 | to see how small a /28 is |

![ipcalc](Screenshot/03-ipcalc.png)

ipcalc matches my table: a /24 has 254 hosts (`.1` to `.254`, broadcast `.255`) and a /28 has 14 hosts (`.1` to `.14`, broadcast `.15`).
The binary view shows the idea of CIDR: the first 24 or 28 bits are the network (the 1s in the mask), the rest are for hosts.

---

## Task 4: Ports - the doors to services

### What is a port

An IP gets the data to the right machine, a port gets it to the right program on that machine. One server can run nginx, SSH and a database together, because each one listens on its own port.

| Port | Service |
|------|---------|
| 22   | SSH - remote login |
| 80   | HTTP - websites without encryption |
| 443  | HTTPS - websites with TLS |
| 53   | DNS - name to IP (mostly UDP) |
| 3306 | MySQL / MariaDB database |
| 6379 | Redis - in-memory cache |
| 27017| MongoDB database |

A few more that come up in DevOps: `5432` PostgreSQL, `8080` app servers and Jenkins, `3000` Grafana, `9090` Prometheus, `6443` Kubernetes API.

Port ranges:
- `0 - 1023` - well-known ports, on Linux only root can open them. That's why apps often use 8080 instead of 80
- `1024 - 49151` - registered ports, used by apps like MySQL and Redis
- above that - the OS picks a random high port for my side of every outgoing connection

### On my machine

| Command | How it works | Why I use it |
|---|---|---|
| `sudo ss -tulpn` | lists every listening port and the program behind it | to match ports to services |

![ss](Screenshot/04-ss.png)

Two ports matched to their services:
- **80** - nginx, on `0.0.0.0` and `[::]`, so every address of my machine
- **53** - systemd-resolved, the local DNS service, only on `127.0.0.53` so only my machine can use it

---

## Task 5: Putting it together

**`curl http://myapp.com:8080` - which concepts are involved?**

DNS turns `myapp.com` into an IP (the A record). That IP is public or private, and my machine sends the packets there through the gateway. Then TCP connects to port **8080** (not the default 80, that's why it's written in the URL), and HTTP sends the request.

**The app can't reach the database at `10.0.1.50:3306` - what do I check first?**

`10.0.1.50` is a private IP, so the app has to be in the same network (same VPC, or connected to it). First I test the port from the app server:

```bash
nc -zv -w 3 10.0.1.50 3306
systemctl status mysql
sudo ss -tulpn | grep 3306
```

- `Connection refused` - the server is reachable but MySQL isn't listening. On the DB server: `systemctl status mysql` and `sudo ss -tulpn | grep 3306`. If it shows `127.0.0.1:3306`, MySQL only accepts local connections
- a timeout - something drops the packets. Check the security group or firewall allows 3306 from the app's subnet, and that the route between the subnets exists

I tried the test from my laptop, where nothing exists at that IP:

![db check](Screenshot/05-db-check.png)

The connection **timed out** after 3 seconds: nothing answered, because no machine has that IP on my network. `systemctl status mysql` says the unit doesn't exist, and `ss` shows nothing on 3306, because my laptop isn't a database server.
On a real setup I'd run those two on the database server, not on the app server.

---

## What I Learned

- DNS turns a name into an IP, and TTL says how long that answer can be cached. Different DNS servers can give different IPs for the same name
- Private IPs (`10.x`, `172.16-31.x`, `192.168.x`) only work inside a network. My machine has no public IP, the router uses NAT
- The CIDR number decides the network size: `/24` = 254 hosts, `/28` = 14. On AWS every subnet loses 5 IPs
- An IP gets the data to the machine, a port gets it to the right program. A timeout and Connection refused point to different problems
