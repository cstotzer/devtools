#!/usr/bin/env bash
set -euo pipefail

IMAGE="${IMAGE:-ghcr.io/homebrew/brew:latest}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Usage: seed.sh          fill this machine's volume (devtools-brew)
#        seed.sh amd64    fill devtools-brew-amd64, only for moving elsewhere
native="$(docker version --format '{{.Server.Arch}}')"
arch="${1:-$native}"
case "$arch" in
  arm64|amd64) ;;
  *) echo "Unknown architecture: $arch" >&2; exit 1 ;;
esac
volume=devtools-brew
[ "$arch" = "$native" ] || volume="devtools-brew-$arch"
echo "==> Filling $volume with $arch tools"

# The Brewfile goes in through stdin, which avoids macOS file-sharing errors
docker run --rm -i --platform "linux/$arch" \
  -v "$volume:/home/linuxbrew/.linuxbrew" \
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