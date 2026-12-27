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

# Optional company CA, see the playbook
files=(Brewfile)
if [ -f "$HERE/ca.pem" ]; then
  grep -q 'BEGIN CERTIFICATE' "$HERE/ca.pem" ||
    { echo "ca.pem is not a PEM certificate file" >&2; exit 1; }
  files+=(ca.pem)
  echo "==> Using the certificates in ca.pem"
fi

# The files go in through stdin, which avoids macOS file-sharing errors
COPYFILE_DISABLE=1 tar -C "$HERE" -cf - "${files[@]}" | docker run --rm -i --platform "linux/$arch" \
  -v "$volume:/home/linuxbrew/.linuxbrew" \
  "$IMAGE" bash -euc '
    mkdir /tmp/seed
    tar -xf - -C /tmp/seed
    if [ -f /tmp/seed/ca.pem ]; then
      { echo; tr -d "\r" < /tmp/seed/ca.pem; echo; } |
        sudo tee -a /etc/ssl/certs/ca-certificates.crt > /dev/null
      # Tools from an earlier run need the new certificates too
      if brew list --formula ca-certificates > /dev/null 2>&1; then
        brew postinstall ca-certificates
      fi
    fi

    brew update
    # First, so the tools do not depend on the glibc of each dev container
    brew install glibc
    # The brewed glibc ignores system libraries, so C++ tools such as
    # gitstatusd need libstdc++ from here
    brew install gcc
    brew bundle --file=/tmp/seed/Brewfile
    brew upgrade
    brew cleanup

    omz=/home/linuxbrew/.linuxbrew/share/oh-my-zsh
    if [ -d "$omz/.git" ]; then
      git -C "$omz" pull --ff-only
    else
      git clone --depth=1 https://github.com/ohmyzsh/ohmyzsh.git "$omz"
    fi

    echo "==> Checking for missing libraries"
    prefix=/home/linuxbrew/.linuxbrew
    failed=0
    for f in "$prefix"/bin/* \
      "$prefix"/share/powerlevel10k/gitstatus/usrbin/gitstatusd; do
      [ "$(head -c 4 "$f" 2>/dev/null | tail -c 3)" = ELF ] || continue
      if "$prefix/lib/ld.so" --list "$f" 2>&1 |
        grep -E "not found|cannot open shared object"; then
        echo "    needed by $f"
        failed=1
      fi
    done
    [ "$failed" = 0 ] || { echo "Some tools will not start" >&2; exit 1; }
    echo "All tools find their libraries"
  '