#!/bin/bash
set -euo pipefail

if [ $# -lt 1 ] || [ $# -gt 2 ]; then
  echo "Usage: ./log_analyzer.sh <log-file> [--archive]"
  exit 1
fi

LOG_FILE="$1"
ARCHIVE="${2:-}"

if [ ! -f "$LOG_FILE" ]; then
  echo "Error: $LOG_FILE does not exist"
  exit 1
fi

if [ -n "$ARCHIVE" ] && [ "$ARCHIVE" != "--archive" ]; then
  echo "Error: unknown option $ARCHIVE"
  exit 1
fi

TODAY=$(date +%Y-%m-%d)
REPORT="log_report_${TODAY}.txt"

# grep exits with 1 when nothing matches, || true keeps set -e from stopping the script

error_count() {
  grep -cE "ERROR|Failed" "$LOG_FILE" || true
}

critical_events() {
  grep -n "CRITICAL" "$LOG_FILE" | sed -E 's/^([0-9]+):/Line \1: /' || true
}

top_errors() {
  # keep only the message: cut everything up to "[ERROR] " and the " - 12345" at the end
  grep "ERROR" "$LOG_FILE" \
    | sed -E 's/^.*\[ERROR\] *//; s/ - [0-9]+$//' \
    | sort | uniq -c | sort -rn | head -n 5 | sed -E 's/^ +//' || true
}

build_report() {
  local top critical
  top=$(top_errors)
  critical=$(critical_events)

  echo "===== Log Analysis Report ====="
  echo "Date of analysis: $TODAY"
  echo "Log file:         $(basename "$LOG_FILE")"
  echo "Lines processed:  $(wc -l < "$LOG_FILE")"
  echo "Total errors:     $(error_count)"
  echo
  echo "--- Top 5 Error Messages ---"
  echo "${top:-(none)}"
  echo
  echo "--- Critical Events ---"
  echo "${critical:-(none)}"
}

build_report | tee "$REPORT"
echo
echo "Report saved to $REPORT"

if [ "$ARCHIVE" = "--archive" ]; then
  mkdir -p archive
  mv "$LOG_FILE" archive/
  echo "Moved $LOG_FILE to archive/"
fi
