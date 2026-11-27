#!/bin/bash
if [ "$EUID" -ne 0 ]; then
  echo "Please run as root: sudo ./install_packages.sh"
  exit 1
fi

PACKAGES=("nginx" "curl" "wget" "tree")

echo "Updating the package list..."
apt-get update -qq

for pkg in "${PACKAGES[@]}"; do
  if dpkg -s "$pkg" 2>/dev/null | grep -q "Status: install ok installed"; then
    echo "$pkg is already installed, skipping"
  else
    echo "$pkg is missing, installing..."
    if apt-get install -y -qq "$pkg" > /dev/null; then
      echo "$pkg installed"
    else
      echo "Failed to install $pkg"
    fi
  fi
done
