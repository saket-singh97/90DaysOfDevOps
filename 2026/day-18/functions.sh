#!/bin/bash
greet() {
  echo "Hello, $1!"
}

add() {
  echo "$1 + $2 = $(( $1 + $2 ))"
}

greet "Saket"
add 5 7
