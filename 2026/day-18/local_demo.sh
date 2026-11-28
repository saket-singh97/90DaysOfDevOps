#!/bin/bash
NAME="global"

with_local() {
  local NAME="inside with_local"
  echo "In with_local: $NAME"
}

without_local() {
  NAME="changed by without_local"
  echo "In without_local: $NAME"
}

echo "Start: $NAME"
with_local
echo "After with_local: $NAME"
without_local
echo "After without_local: $NAME"
