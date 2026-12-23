#!/bin/sh
# Installs or updates Notchme. Served at https://notchme.xyz/install.sh
#
#   curl -fsSL https://notchme.xyz/install.sh | sh
#   curl -fsSL https://notchme.xyz/install.sh | sh -s v0.1.0-beta.1
set -eu

REPO_URL=https://github.com/capybara-brain346/notchme
MIN_MACOS=14
QUIT_WAIT_SECONDS=10

# Colors and the progress bar show only in a terminal, not in a log file.
set_style() {
  terminal='' bold='' dim='' red='' green='' blue='' reset=''

  if [ ! -t 1 ] || [ ! -t 2 ] || [ "${TERM:-dumb}" = dumb ]; then return; fi
  terminal=1

  if [ -n "${NO_COLOR:-}" ]; then return; fi
  bold="$(printf '\033[1m')"
  dim="$(printf '\033[2m')"
  red="$(printf '\033[31m')"
  green="$(printf '\033[32m')"
  blue="$(printf '\033[94m')"
  reset="$(printf '\033[0m')"
}

# The same pixels as logo.svg, two rows in each line.
banner() {
  cat <<EOF

       ▄█▀▀▀▀▀▀▀▀▀█████▀▀▀▀▀▀▀▀▀█▄
       █                         █
       █                         █
       █     ▄▄▄         ▄▄▄     █
       █    █   █   ${blue}▄${reset}   █   █    █
       █    ▀▄▄▄▀       ▀▄▄▄▀    █
       █                         █
       █                         █
       █▄                       ▄█
        ▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀
     ▄▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▄
   ▄▀         ▄▄▄▄▄▄▄▄▄▄▄▄▄         ▀▄
  █          █             █          █
  █████████████████████████████████████
   ▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀

  ${bold}Notchme${reset}
  ${dim}Answer your coding agents from the notch of your Mac.${reset}

EOF
}

step() {
  echo "  ${green}✓${reset} $1"
}

fail() {
  echo "  ${red}✗${reset} Notchme: $1" >&2
  exit 1
}

download_app() {
  if [ -z "$terminal" ]; then
    curl -fsSL -o "$2" "$1"
    return
  fi

  curl -fL --progress-bar -o "$2" "$1" || return 1
  printf '\033[1A\033[2K' # The next step line replaces the finished progress bar.
}

# The shell reads this file from a pipe: nothing runs until the last line, so a cut-off download does nothing.
main() {
  version="${1:-}"

  set_style
  banner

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

  echo "  Downloading Notchme ${version:-(latest version)}..."
  download_app "$release/Notchme.zip" "$tmp/Notchme.zip" || fail "cannot download $release/Notchme.zip"
  step "Downloaded"

  curl -fsSL -o "$tmp/Notchme.zip.sha256" "$release/Notchme.zip.sha256" || fail "cannot download the checksum."
  (cd "$tmp" && shasum -a 256 -c Notchme.zip.sha256 >/dev/null 2>&1) || fail "the download is damaged. Try again."
  step "Checksum is correct"

  # Unpack next to the old app first, so a failure up to here leaves the old app in place.
  mkdir -p "$folder"
  rm -rf "$staged"
  ditto -x -k "$tmp/Notchme.zip" "$tmp/app"
  ditto "$tmp/app/Notchme.app" "$staged"
  codesign --verify --strict "$staged" || fail "the app signature is not valid."
  step "App signature is valid"

  pkill -x -U "$(id -u)" Notchme || true
  waited=0
  while pgrep -x -U "$(id -u)" Notchme >/dev/null; do
    [ "$waited" -lt "$QUIT_WAIT_SECONDS" ] || fail "quit Notchme, then run this command again."
    sleep 1
    waited=$((waited + 1))
  done

  rm -rf "$app"
  mv "$staged" "$app"
  step "Installed $app"
  open "$app"
  step "Opened Notchme"

  cat <<EOF

  ${bold}Look at your notch.${reset}
  Start an agent session, and it shows there.

  ${dim}To update, run the same command again.${reset}
  ${blue}https://notchme.xyz${reset}

EOF
}

main "$@"
