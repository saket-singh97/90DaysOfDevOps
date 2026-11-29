#!/bin/bash
# no -e here: if log rotation fails, the backup should still run
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
LOG_FILE="/var/log/maintenance.log"
LOG_DIR="/tmp/day19/logs"         # on a real server: /var/log/myapp
SOURCE_DIR="/tmp/day19/app"       # on a real server: /var/www/html
BACKUP_DIR="/tmp/day19/backups"   # on a real server: /backups

rotate_logs() {
  "$SCRIPT_DIR/log_rotate.sh" "$LOG_DIR"
}

run_backup() {
  "$SCRIPT_DIR/backup.sh" "$SOURCE_DIR" "$BACKUP_DIR"
}

# puts the date and time in front of every line
stamp() {
  while IFS= read -r line; do
    echo "$(date '+%Y-%m-%d %H:%M:%S') $line"
  done
}

if ! touch "$LOG_FILE" 2>/dev/null; then
  echo "Can't write to $LOG_FILE, run it with sudo"
  exit 1
fi

{
  echo "=== maintenance started ==="
  rotate_logs || echo "log rotation FAILED"
  run_backup || echo "backup FAILED"
  echo "=== maintenance finished ==="
} 2>&1 | stamp | tee -a "$LOG_FILE"
