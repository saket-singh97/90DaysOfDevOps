#!/bin/bash
read -r -p "Enter a number: " NUM

if ! [[ "$NUM" =~ ^[0-9]+$ ]]; then
  echo "Please enter a positive whole number"
  exit 1
fi

while [ "$NUM" -ge 0 ]; do
  echo "$NUM"
  NUM=$((NUM - 1))
done
echo "Done!"
