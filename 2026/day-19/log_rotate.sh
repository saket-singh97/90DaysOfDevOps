#!/bin/bash
set -euo pipefail

if [ $# -ne 1 ]; then
  echo "Usage: ./log_rotate.sh <log-directory>"
  exit 1
fi

LOG_DIR="$1"

if [ ! -d "$LOG_DIR" ]; then
  echo "Error: $LOG_DIR does not exist"
  exit 1
fi

# -print shows each file, wc -l counts the lines = how many files
compressed=$(find "$LOG_DIR" -type f -name "*.log" -mtime +7 -print -exec gzip {} \; | wc -l)
deleted=$(find "$LOG_DIR" -type f -name "*.gz" -mtime +30 -print -delete | wc -l)

echo "$LOG_DIR: compressed $compressed file(s), deleted $deleted file(s)"
