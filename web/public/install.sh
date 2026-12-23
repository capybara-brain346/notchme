#!/bin/sh
# Installs or updates Notchme. Served at https://notchme.xyz/install.sh
#
#   curl -fsSL https://notchme.xyz/install.sh | sh
#   curl -fsSL https://notchme.xyz/install.sh | sh -s v0.1.0-beta.1
set -eu

REPO_URL=https://github.com/capybara-brain346/notchme
MIN_MACOS=14
QUIT_WAIT_SECONDS=10

fail() {
  echo "Notchme: $1" >&2
  exit 1
}

# The shell reads this file from a pipe: nothing runs until the last line, so a cut-off download does nothing.
main() {
  version="${1:-}"

  [ "$(uname -s)" = Darwin ] || fail "this app needs macOS."
  [ "$(sysctl -n hw.optional.arm64 2>/dev/null)" = 1 ] || fail "this app needs a Mac with Apple Silicon."
  [ "$(sw_vers -productVersion | cut -d. -f1)" -ge "$MIN_MACOS" ] || fail "this app needs macOS $MIN_MACOS or later."

  if [ -n "$version" ]; then
    release="$REPO_URL/releases/download/$version"
  else
    release="$REPO_URL/releases/latest/download"
  fi

  if [ -w /Applications ]; then folder=/Applications; else folder="$HOME/Applications"; fi
  app="$folder/Notchme.app"
  staged="$folder/.Notchme-new.app"

  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp" "$staged"' EXIT

  echo "Downloading Notchme ${version:-(latest version)}..."
  curl -fsSL -o "$tmp/Notchme.zip" "$release/Notchme.zip" || fail "cannot download $release/Notchme.zip"
  curl -fsSL -o "$tmp/Notchme.zip.sha256" "$release/Notchme.zip.sha256" || fail "cannot download the checksum."
  (cd "$tmp" && shasum -a 256 -c Notchme.zip.sha256 >/dev/null 2>&1) || fail "the download is damaged. Try again."

  # Unpack next to the old app first, so a failure up to here leaves the old app in place.
  mkdir -p "$folder"
  rm -rf "$staged"
  ditto -x -k "$tmp/Notchme.zip" "$tmp/app"
  ditto "$tmp/app/Notchme.app" "$staged"
  codesign --verify --strict "$staged" || fail "the app signature is not valid."

  pkill -x -U "$(id -u)" Notchme || true
  waited=0
  while pgrep -x -U "$(id -u)" Notchme >/dev/null; do
    [ "$waited" -lt "$QUIT_WAIT_SECONDS" ] || fail "quit Notchme, then run this command again."
    sleep 1
    waited=$((waited + 1))
  done

  rm -rf "$app"
  mv "$staged" "$app"
  open "$app"

  echo "Installed $app"
}

main "$@"
