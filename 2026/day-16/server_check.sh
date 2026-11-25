#!/bin/bash
SERVICE="nginx"

read -r -p "Do you want to check the status of $SERVICE? (y/n) " ANSWER

if [ "$ANSWER" = "y" ]; then
  systemctl status "$SERVICE" --no-pager | head -n 3
  if systemctl is-active --quiet "$SERVICE"; then
    echo "$SERVICE is active"
  else
    echo "$SERVICE is NOT active"
  fi
elif [ "$ANSWER" = "n" ]; then
  echo "Skipped."
else
  echo "Please answer y or n."
fi
