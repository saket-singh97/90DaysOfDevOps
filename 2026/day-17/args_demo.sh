#!/bin/bash
echo "Script name: $0"
echo "Total arguments: $#"
echo "All arguments: $@"

for arg in "$@"; do
  echo "- $arg"
done
