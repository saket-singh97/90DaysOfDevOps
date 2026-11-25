#!/bin/bash
read -r -p "Enter a number: " NUM

# stop early if it's not a whole number, otherwise the -gt check below gives an error
if ! [[ "$NUM" =~ ^-?[0-9]+$ ]]; then
  echo "'$NUM' is not a whole number"
  exit 1
fi

if [ "$NUM" -gt 0 ]; then
  echo "$NUM is positive"
elif [ "$NUM" -lt 0 ]; then
  echo "$NUM is negative"
else
  echo "The number is zero"
fi
