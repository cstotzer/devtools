#!/bin/sh
# Runs as root while the image is built, on the container's architecture.
# Links Homebrew's fixed path to the matching volume.
set -eu
case "$(uname -m)" in
  aarch64|arm64) arch=arm64 ;;
  x86_64|amd64)  arch=amd64 ;;
  *) echo "Unsupported architecture: $(uname -m)" >&2; exit 1 ;;
esac

target=/home/linuxbrew/.linuxbrew
if [ -e "$target" ] && [ ! -L "$target" ]; then
  echo "$target already exists in this image" >&2
  exit 1
fi
mkdir -p /home/linuxbrew
chmod 755 /home/linuxbrew
ln -sfn "/opt/devtools/$arch" "$target"