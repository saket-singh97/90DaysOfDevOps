# Networking Fundamentals (Day 14)

Ubuntu 22.04 on WSL2. Target for ping, traceroute, dig and curl: **google.com**. For the port check I used **nginx** on my own machine.

---

## Quick concepts

### OSI vs TCP/IP

| OSI layer | TCP/IP layer | What it does | Example |
|---|---|---|---|
| 7 Application | Application | what the app speaks | HTTP, DNS, SSH |
| 6 Presentation | Application | format and encryption | TLS |
| 5 Session | Application | keeps the conversation open | RPC |
| 4 Transport | Transport | gets data to the right port | TCP, UDP |
| 3 Network | Internet | gets data to the right machine | IP, ICMP (ping) |
| 2 Data Link | Link | moves data inside the local network | Ethernet, MAC address |
| 1 Physical | Link | cable, WiFi signal | network card |

- OSI has 7 layers and is used to explain and debug. TCP/IP has 4 and is what the internet really runs on.

### Where things sit

- **IP** - Internet layer, the address of the machine
- **TCP / UDP** - Transport layer. TCP checks that everything arrived, UDP just sends and is faster
- **DNS** - Application layer, turns a name into an IP. Mostly UDP port 53
- **HTTP / HTTPS** - Application layer, port 80 and 443. HTTPS is HTTP with TLS encryption

### One real example

`curl https://google.com` goes through the layers like this:

1. DNS finds the IP of google.com
2. TCP connects to that IP on port 443
3. TLS encrypts the connection
4. HTTP sends the request and gets a status code back

So it's the Application layer over TCP over IP.

---

## Setup

| Command | How it works | Why I use it |
|---|---|---|
| `sudo apt update` | downloads the latest package list | so apt knows the newest versions |
| `sudo apt install -y traceroute net-tools netcat-openbsd dnsutils` | installs the tools, `-y` says yes to the question | gives `traceroute`, `netstat`, `nc` and `dig` |

---

## 1. Identity: what is my IP

| Command | How it works | Why I use it |
|---|---|---|
| `ip route` | shows the routing table, which way packets leave my machine | to find my gateway, the first stop for all my traffic |
| `ip addr show eth0` | shows the details of one network card: IP, subnet, MAC, UP or DOWN | to know my IP and check that the card is up |

![identity](Screenshot/01-identity.png)

My IP is 172.20.79.101/20, eth0 is UP and my gateway is 172.20.64.1. These are private WSL addresses.
On Day 9 my IP was 172.17.235.224, so the WSL IP can change and I shouldn't hardcode it anywhere.

---

## 2. Reachability: ping

| Command | How it works | Why I use it |
|---|---|---|
| `ping -c 4 google.com` | finds the IP with DNS, sends 4 small ICMP packets and waits for the replies | to see if the host answers, how fast, and if packets get lost |
| `ping -c 4 8.8.8.8` | same thing straight to an IP, no DNS needed | if this works but the name doesn't, the problem is DNS and not the network |

![ping](Screenshot/02-ping.png)

google.com: 0% packet loss, average 92 ms. 8.8.8.8: 0% packet loss, average 43 ms.
Both work, so the network and DNS are fine. A failed ping doesn't always mean the server is down, some servers just block ping.

---

## 3. Path: traceroute

| Command | How it works | Why I use it |
|---|---|---|
| `traceroute -n google.com` | sends packets that expire after 1 hop, then 2, then 3. The router where a packet expires replies, so I see it | to find where the path gets slow or stops. `-n` skips the name lookup |
| `tracepath -n google.com` | same trick, and it also finds the biggest packet size (MTU) that fits | to spot MTU problems, for example with a VPN |

![traceroute](Screenshot/03-traceroute.png)

Hop 1 is my WSL gateway (0.3 ms), hop 2 is 192.168.134.39 on the local network (12.5 ms). After that only `* * *`, and I stopped it at hop 29.
Stars only mean that no reply came back. Ping to google.com worked, so the path is fine. tracepath also showed the packet size going from 1400 to 1372.

---

## 4. Ports: what is listening

| Command | How it works | Why I use it |
|---|---|---|
| `sudo ss -tulpn` | reads the open sockets from the kernel: `t` TCP, `u` UDP, `l` listening, `p` process, `n` numbers | to see which service is on which port. Without sudo it can't show the process of other users |

The address tells who can reach it: `127.0.0.1:80` means only this machine, `0.0.0.0:80` means any IPv4 address of the machine.

![ports](Screenshot/04-ports.png)

nginx listens on port 80, on `0.0.0.0` (IPv4) and `[::]` (IPv6), so it's open on all addresses of this machine.
systemd-resolve listens on 127.0.0.53:53, that's a local DNS service which only my own machine can use.

---

## 5. Name resolution: dig

| Command | How it works | Why I use it |
|---|---|---|
| `dig google.com` | sends a DNS question to my DNS server and prints the full answer | to see the IP, the TTL, the query time and which server answered |
| `dig +short google.com` | same question, prints only the IP | quick check, good in scripts |
| `dig @1.1.1.1 +short google.com` | asks the server 1.1.1.1 directly | if this works but the normal one doesn't, my own DNS server is the problem |

![dig](Screenshot/05-dig.png)

google.com resolved to 142.251.223.238 in 90 ms. The server that answered is 172.20.64.1, my WSL gateway.
1.1.1.1 gave a different IP (172.217.26.110). That's normal, Google has many servers and different DNS servers can return different ones.

---

## 6. HTTP check: curl

| Command | How it works | Why I use it |
|---|---|---|
| `curl -I google.com` | sends a HEAD request on port 80 and prints only the headers | to see the status code and any redirect |
| `curl -I https://www.google.com` | same, but on port 443 with TLS | to check that HTTPS works too |
| `curl -s -o /dev/null -w '...' https://www.google.com` | `-s` hides the progress, `-o /dev/null` throws the page away, `-w` prints the timings | to see which step is slow: DNS, TCP, TLS or the server |

The full timing command:

```bash
curl -s -o /dev/null -w 'code=%{http_code} dns=%{time_namelookup} tcp=%{time_connect} tls=%{time_appconnect} total=%{time_total}\n' https://www.google.com
```

| Code | Meaning |
|---|---|
| 200 | OK |
| 301 / 302 / 307 | redirect to another URL |
| 404 | page not found |
| 500 | error inside the app, the network is fine |
| 502 / 504 | the proxy can't get a good answer from the app, or it timed out |

![curl](Screenshot/06-curl.png)

google.com gave `301` to www.google.com, and https://www.google.com gave `HTTP/2 200`.
The times count from the start: DNS done at 0.001s, TCP at 0.051s, TLS at 0.130s, everything at 0.779s. So the connection was quick, and most of the time was the server answering and sending the page.

---

## 7. Connections snapshot: netstat

| Command | How it works | Why I use it |
|---|---|---|
| `netstat -an \| head` | lists all sockets (`-a`) with numbers (`-n`), head keeps the first 10 lines | quick look at what's open and connected |
| `netstat -ant \| grep -c ESTABLISHED` | `-t` keeps only TCP, `grep -c` counts the matching lines | how many active connections there are |
| `netstat -ant \| grep -c LISTEN` | same, counts the listening ones | how many ports are waiting for connections |
| `ss -s` | prints a summary of all sockets | the faster and newer way, ss replaces netstat |

![netstat](Screenshot/07-netstat.png)

0 ESTABLISHED and 3 LISTEN: nginx on IPv4, nginx on IPv6 and the local DNS on port 53. `ss -s` shows the same (TCP 3, estab 0).
0 ESTABLISHED because nothing was connected at that moment. On a busy server this number would be high.

---

## Mini task: port probe

| Command | How it works | Why I use it |
|---|---|---|
| `nc -zv localhost 80` | opens a TCP connection and closes it without sending data (`-z`), `-v` prints the result | fastest way to check if a port is open |
| `curl -I http://localhost` | sends a real HTTP request | open port is not enough, this shows the app really answers |
| `nc -zv localhost 81` | tries a port where nothing is listening | to see what a closed port looks like |

![port probe](Screenshot/08-port-probe.png)

**Is it reachable?** Yes, port 80 connected and nginx answered `200 OK`. Port 81 gave `Connection refused`, because nothing listens there.

- `Connection refused` - the machine answered, but nothing is listening on that port
- a timeout - no answer at all, often a firewall or security group dropping the packets

If a port is not reachable, I would check in this order:

1. `systemctl status nginx` - is the service running
2. `sudo ss -tulpn | grep :80` - is it listening, and on 0.0.0.0 or only 127.0.0.1
3. `sudo ufw status` - is the firewall blocking it
4. on AWS, the security group (Day 8)

---

## Reflection

**Which command gives the fastest signal when something is broken?**

`curl -I`. One command checks DNS, the network, the port and the app together. If it gives any status code, everything below the app is working.

**Which layer would I check next if DNS fails? And if I get HTTP 500?**

If DNS fails, I stay at the Application layer and compare `dig` with `dig @1.1.1.1`. If both fail, I go down to the Internet layer with `ping 8.8.8.8`.
If I get HTTP 500, the network is fine, because something answered. The problem is in the app, so I check its logs.

**Two follow-up checks in a real incident**

1. `journalctl -u <service> -n 50` - what the service said before it broke
2. `sudo ss -tulpn` - is it still listening on the right port and address

---

## What I Learned

- Go layer by layer: IP (`ping`), DNS (`dig`), port (`nc` or `ss`), then the app (`curl`). The first one that fails shows where the problem is
- `* * *` in traceroute doesn't mean the network is down, google.com answered ping while traceroute showed only stars
- `Connection refused` and a timeout are different problems: refused means nothing is listening, a timeout is often a firewall
- The curl timings count from the start, so I have to subtract to see how long one step took
