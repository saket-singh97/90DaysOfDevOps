#!/bin/bash
LIMIT="${1:-80}"

check_disk() {
  echo "=== Disk usage of / ==="
  df -h /
  local used
  used=$(df --output=pcent / | tail -n 1 | tr -dc '0-9')
  echo "Used: ${used}%, limit: ${LIMIT}%"
  if [ "$used" -ge "$LIMIT" ]; then
    return 1
  fi
  return 0
}

check_memory() {
  echo "=== Memory ==="
  free -h
}

# main
check_disk
DISK_STATUS=$?
echo
check_memory
echo

if [ "$DISK_STATUS" -eq 0 ]; then
  echo "Result: disk is OK (check_disk returned $DISK_STATUS)"
else
  echo "Result: disk is over the limit (check_disk returned $DISK_STATUS)"
fi
