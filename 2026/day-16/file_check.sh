#!/bin/bash
read -r -p "Enter a file name: " FILE

if [ -f "$FILE" ]; then
  echo "$FILE exists"
elif [ -d "$FILE" ]; then
  echo "$FILE is a folder, not a file"
else
  echo "$FILE does not exist"
fi
