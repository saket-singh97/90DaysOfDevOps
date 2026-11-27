#!/bin/bash
set -e

DIR="/tmp/devops-test"

mkdir "$DIR" || echo "Directory $DIR already exists"
cd "$DIR" || { echo "Could not go into $DIR"; exit 1; }
echo "created by safe_script.sh" > test.txt || { echo "Could not create the file"; exit 1; }

echo "Done: $DIR/test.txt"
ls -l "$DIR"
