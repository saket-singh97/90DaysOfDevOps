#!/bin/bash
set -euo pipefail

header() {
  echo
  echo "===== $1 ====="
}

host_info() {
  header "Host and OS"
  echo "Hostname: $(hostname)"
  echo "OS:       $(grep PRETTY_NAME /etc/os-release | cut -d '"' -f 2)"
  echo "Kernel:   $(uname -r)"
}

uptime_info() {
  header "Uptime"
  uptime
}

disk_info() {
  header "Disk usage (top 5 folders in /)"
  # du exits with 1 when it can't read a folder, and pipefail would stop the script, so only du is allowed to fail
  { du -xh --max-depth=1 / 2>/dev/null || true; } | sort -rh | head -n 6
}

memory_info() {
  header "Memory"
  free -h
}

cpu_info() {
  header "Top 5 processes by CPU"
  ps -eo pid,user,%cpu,%mem,comm --sort=-%cpu | head -n 6
}

main() {
  echo "System report, $(date '+%Y-%m-%d %H:%M')"
  host_info
  uptime_info
  disk_info
  memory_info
  cpu_info
}

main
