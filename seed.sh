#!/usr/bin/env bash
set -euo pipefail

IMAGE="${IMAGE:-ghcr.io/homebrew/brew:latest}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Usage: seed.sh [arm64] [amd64]   (default: both)
[ "$#" -gt 0 ] || set -- arm64 amd64

for arch in "$@"; do
  case "$arch" in
    arm64|amd64) ;;
    *) echo "Unknown architecture: $arch" >&2; exit 1 ;;
  esac
  echo "==> Seeding devtools-brew-$arch"

  # The Brewfile goes in through stdin, which avoids macOS file-sharing errors
  docker run --rm -i --platform "linux/$arch" \
    -v "devtools-brew-$arch:/home/linuxbrew/.linuxbrew" \
    "$IMAGE" bash -euc '
      cat > /tmp/Brewfile
      brew update
      # First, so the tools do not depend on the glibc of each dev container
      brew install glibc
      brew bundle --file=/tmp/Brewfile
      brew upgrade
      brew cleanup

      omz=/home/linuxbrew/.linuxbrew/share/oh-my-zsh
      if [ -d "$omz/.git" ]; then
        git -C "$omz" pull --ff-only
      else
        git clone --depth=1 https://github.com/ohmyzsh/ohmyzsh.git "$omz"
      fi
    ' < "$HERE/Brewfile"
done