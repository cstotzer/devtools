#!/bin/sh
# The tools come from the mounted volume. This only prepares the folder for the
# shell history. Docker copies its permissions to each new history volume, and
# 1777 lets any container user write there. zsh keeps the file itself private.
set -e
mkdir -p /var/lib/devtools-history
chmod 1777 /var/lib/devtools-history