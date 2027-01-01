#!/bin/sh
# Installs or updates Notchme. Served at https://notchme.xyz/install.sh
#
#   curl -fsSL https://notchme.xyz/install.sh | sh
#   curl -fsSL https://notchme.xyz/install.sh | sh -s v0.1.0-beta.1
set -eu

REPO_URL=https://github.com/capybara-brain346/notchme
MIN_MACOS=14
QUIT_WAIT_SECONDS=10
INSTALL_WAIT_SECONDS=5

# What the app writes, below HOME. The same paths and markers as Config.swift: change both together.
APP_ID=dev.notchme.app
SUPPORT_DIR='Library/Application Support/Notchme'
THEME_DIR=.config/notchme
SKILL_FILE=.agents/skills/notchme-theme/SKILL.md
CLAUDE_SKILL_FILE=.claude/skills/notchme-theme/SKILL.md
THEME_PROMPT='make my Notchme look like Gruvbox'
HOOK_MARKER='notch-hook --source'
STATUSLINE_MARKER='notch-hook --statusline'
FILE_MARKER='Managed by Notchme.'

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

warn() {
  echo "  ${red}!${reset} $1"
}

# $1: path below HOME. $2: what it is.
item() {
  step "~/$1"
  echo "      ${dim}$2${reset}"
}

# Returns 1, and prints nothing, when the path is not there.
list_file() {
  [ -e "$HOME/$1" ] || return 1
  item "$1" "$2"
}

# $1: skill file below HOME, $2: what it is. Prints nothing when it is not there or is not ours: the app asks first.
list_skill() {
  grep -qF -e "$FILE_MARKER" "$HOME/$1" 2>/dev/null || return 0
  item "$1" "$2"
}

has_agent() {
  for agent_dir in .claude .codex .gemini .pi .grok .config/opencode; do
    if [ -d "$HOME/$agent_dir" ]; then return 0; fi
  done
  return 1
}

# The app writes the backup next to the real file, also when the path is a symlink.
list_backup() {
  [ -f "$HOME/$1" ] || return 0
  backup="$(readlink -f "$HOME/$1").notchme-backup"
  [ -f "$backup" ] || return 0

  if [ ! -L "$HOME/$1" ]; then backup="~/$1.notchme-backup"; fi
  step "$backup"
  echo "      ${dim}a copy of your file from before Notchme changed it${reset}"
}

# $1: file below HOME, $2: marker of our content, $3: what it is. Returns 1 when the marker is not in the file.
list_entry() {
  if grep -qF -e "$2" "$HOME/$1" 2>/dev/null; then
    item "$1" "$3"
    return 0
  fi

  warn "~/$1: no $3. In the menu bar item, choose Reinstall hooks."
  return 1
}

# $1: folder of the agent, then as list_entry. Prints nothing when the agent is not on this Mac.
list_agent() {
  [ -d "$HOME/$1" ] || return 0

  if list_entry "$2" "$3" "$4"; then found=0; else found=1; fi
  list_backup "$2"
  return "$found"
}

# $1: the app. Prints what is on disk now. Returns 1 when a file that the app writes at its start is not there.
list_installed() {
  complete=0

  if [ -d "$1" ]; then
    step "$1"
    echo "      ${dim}the app${reset}"
  fi

  if ! list_file "$SUPPORT_DIR/bin/notch-hook" "notch-hook, the program that your agents call"; then
    warn "~/$SUPPORT_DIR/bin/notch-hook is not there. Open Notchme again."
    complete=1
  fi

  list_file "$SUPPORT_DIR/notch.sock" "the local socket from notch-hook to the app" || true
  list_file "$SUPPORT_DIR/statusline.json" "your Claude Code status line from before Notchme, if you had one" || true

  list_agent .claude .claude/settings.json "$HOOK_MARKER" "Claude Code hooks" || complete=1

  if [ -d "$HOME/.claude" ]; then
    list_entry .claude/settings.json "$STATUSLINE_MARKER" "Notchme status line (it runs yours)" || complete=1
    list_skill "$CLAUDE_SKILL_FILE" "the theme skill for Claude Code"
  fi

  list_agent .codex .codex/hooks.json "$HOOK_MARKER" "Codex hooks" || complete=1
  list_agent .gemini .gemini/settings.json "$HOOK_MARKER" "Gemini CLI hooks" || complete=1
  list_agent .gemini/antigravity-cli .gemini/config/hooks.json "$HOOK_MARKER" "Antigravity CLI hooks" || complete=1
  list_agent .pi .pi/agent/extensions/notchme/index.ts "$FILE_MARKER" "Notchme extension for Pi" || complete=1
  list_agent .grok .grok/hooks/notchme.json "$HOOK_MARKER" "Grok Build hooks" || complete=1

  list_skill "$SKILL_FILE" "the theme skill for your other agents"
  list_file "$THEME_DIR/theme.json" "your theme" || true
  list_file "$THEME_DIR/theme-status.txt" "the result of the last read of your theme" || true
  list_file "Library/Preferences/$APP_ID.plist" "your choices in Notchme, such as the edge of the panel" || true

  if [ -d "$HOME/.config/opencode" ]; then
    echo "  OpenCode: no hooks. Notchme reads the OpenCode service on this Mac."
  fi

  return "$complete"
}

# $1: the app.
report() {
  # The app writes its files when it starts.
  waited=0
  until listing="$(list_installed "$1")"; do
    [ "$waited" -lt "$INSTALL_WAIT_SECONDS" ] || break
    sleep 1
    waited=$((waited + 1))
  done

  cat <<EOF

  ${bold}Installed on this Mac${reset}
$listing

  Not installed: no login item, no background service, nothing that needs sudo.
  Your shell and your PATH do not change.

  ${bold}To remove it all${reset}
  1. In the menu bar item, choose Uninstall hooks. It removes the Notchme hooks,
     the Pi extension and the theme skill, and puts your status line back.
  2. In the menu bar item, choose Quit.
  3. Move $1 to the Trash.
  4. Uninstall hooks keeps these. Delete them if you want:
     ~/$SUPPORT_DIR/
     ~/$THEME_DIR/
     ~/Library/Preferences/$APP_ID.plist
     each *.notchme-backup file next to your agent settings
EOF

  if has_agent; then
    cat <<EOF

  ${bold}Theme skill:${reset} Notchme asks if you want it, then you select the agents that get it.
  Answer in the Notchme dialogs.

  ${bold}Try it:${reset} after you add the theme skill, start a new agent session and ask:
  "$THEME_PROMPT"
EOF
  fi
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
  report "$app"

  cat <<EOF

  ${bold}Look at your notch.${reset}
  Start an agent session, and it shows there.

  ${dim}To update, run the same command again.${reset}
  ${blue}https://notchme.xyz${reset}

EOF
}

main "$@"
