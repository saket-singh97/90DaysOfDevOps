#!/bin/bash
set -euo pipefail

case "${1:-}" in
  u)
    echo "Using a variable that was never set..."
    echo "Value: $NOT_SET"
    ;;
  e)
    echo "Running a command that fails..."
    ls /does-not-exist
    ;;
  pipe)
    echo "Running a pipe where the first part fails..."
    ls /does-not-exist | wc -l
    ;;
  *)
    echo "Usage: ./strict_demo.sh u|e|pipe"
    exit 1
    ;;
esac

echo "This line only prints if nothing failed"
