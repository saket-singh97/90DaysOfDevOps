#!/bin/bash
set -euo pipefail

if [ $# -ne 2 ]; then
  echo "Usage: ./backup.sh <source-dir> <backup-dir>"
  exit 1
fi

SOURCE="$1"
DEST="$2"

if [ ! -d "$SOURCE" ]; then
  echo "Error: source $SOURCE does not exist"
  exit 1
fi

mkdir -p "$DEST"
ARCHIVE="$DEST/backup-$(date +%Y-%m-%d-%H%M%S).tar.gz"

tar -czf "$ARCHIVE" -C "$(dirname "$SOURCE")" "$(basename "$SOURCE")"

# reading the archive back is a better check than only "does the file exist"
if ! tar -tzf "$ARCHIVE" > /dev/null; then
  echo "Error: $ARCHIVE is broken"
  exit 1
fi

echo "Created: $ARCHIVE ($(du -h "$ARCHIVE" | cut -f1))"

deleted=$(find "$DEST" -type f -name "backup-*.tar.gz" -mtime +14 -print -delete | wc -l)
echo "Deleted $deleted backup(s) older than 14 days"
