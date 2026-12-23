#!/bin/bash
# Black-box check of notch-hook against a fake Socket in a temp home, so the real app can run.
set -u
cd "$(dirname "$0")/.."
swift build --product notch-hook 2>&1 | tail -3
HOOK="$(swift build --show-bin-path)/notch-hook"
FIX='{"session_id":"s1","hook_event_name":"PreToolUse","tool_name":"Bash"}'
fail() { echo "FAIL: $1"; exit 1; }

# Under /tmp: a socket path must stay under 104 bytes, and $TMPDIR is too long for that.
TMP=$(mktemp -d /tmp/nm.XXXXXX) || exit 1
TMP=$(cd "$TMP" && pwd -P)
trap '{ kill $(jobs -p); wait; } 2>/dev/null; rm -rf "$TMP"' EXIT
export CFFIXED_USER_HOME="$TMP"
SOCK="$TMP/Library/Application Support/Notchme/notch.sock"
CAPTURE="$TMP/capture"
mkdir -p "$(dirname "$SOCK")" "$TMP/work"

# serve <reply>: one connection; keeps the request line in $CAPTURE. An empty reply closes without a line.
serve() {
  rm -f "$SOCK" "$CAPTURE"
  python3 -I - "$SOCK" "$CAPTURE" "$1" <<'PY' &
import socket, sys
s = socket.socket(socket.AF_UNIX); s.bind(sys.argv[1]); s.listen(1)
s.settimeout(20)
c, _ = s.accept()
data = b""
while not data.endswith(b"\n"):
    chunk = c.recv(65536)
    if not chunk: break
    data += chunk
open(sys.argv[2], "wb").write(data)
if sys.argv[3]: c.sendall(sys.argv[3].encode() + b"\n")
c.close()
PY
  SRV=$!
  for _ in $(seq 50); do [ -S "$SOCK" ] && break; sleep 0.1; done
}

# field <key>: a value of the captured request line, "-" when absent.
field() { python3 -I -c 'import json,sys;v=json.load(open(sys.argv[1]))
for k in sys.argv[2].split("."): v=v.get(k,"-") if isinstance(v,dict) else "-"
print(v)' "$CAPTURE" "$1"; }

# (a) no socket
START=$(python3 -c 'import time;print(time.time())')
OUT=$(echo "$FIX" | "$HOOK" --source claude --block 2>"$TMP/err"); CODE=$?
END=$(python3 -c 'import time;print(time.time())')
[ -z "$OUT" ] && [ $CODE -eq 0 ] || fail "(a) expected empty output and exit 0, got '$OUT' / $CODE"
[ ! -s "$TMP/err" ] || fail "(a) expected silence when the app is not running, got '$(cat "$TMP/err")'"
python3 -c "import sys;sys.exit(0 if $END-$START<0.5 else 1)" || fail "(a) too slow"
echo "ok (a) no socket"

# (b) reply printed, request well formed, --pid taken as the agent
serve '{"stdout":{"ok":true}}'
OUT=$(echo "$FIX" | "$HOOK" --source pi --pid $$ --block 2>"$TMP/err"); CODE=$?
wait $SRV
[ "$OUT" = '{"ok":true}' ] && [ $CODE -eq 0 ] || fail "(b) expected {\"ok\":true} exit 0, got '$OUT' / $CODE"
[ ! -s "$TMP/err" ] || fail "(b) stderr: $(cat "$TMP/err")"
[ "$(field source) $(field v) $(field payload.hook_event_name) $(field pid)" = "pi 1 PreToolUse $$" ] \
  || fail "(b) request line: $(cat "$CAPTURE")"
echo "ok (b) reply and --pid"

# (c) the app dies before the reply: "no reply" on stderr, only for a blocking event
serve ''
OUT=$(echo "$FIX" | "$HOOK" --source pi --block 2>"$TMP/err"); CODE=$?
wait $SRV
[ -z "$OUT" ] && [ $CODE -eq 0 ] && [ "$(cat "$TMP/err")" = "no reply" ] || fail "(c) got '$OUT' / $CODE / '$(cat "$TMP/err")'"
serve ''
echo "$FIX" | "$HOOK" --source pi 2>"$TMP/err"
wait $SRV
[ ! -s "$TMP/err" ] || fail "(c) non-blocking stderr: $(cat "$TMP/err")"
serve '{}'
printf '%s' '{"session_id":"s1","x":"\ud800"}' | "$HOOK" --source pi --block 2>"$TMP/err"
wait $SRV
[ "$(cat "$TMP/err")" = "no reply" ] || fail "(c) a payload that does not parse passed as no opinion"
echo "ok (c) no reply"

# A fake agent: skips its flags, "app-server" and script names, then runs the rest as a child and waits.
cat > "$TMP/agent.c" <<'C'
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>
int main(int argc, char **argv) {
    int i = 1;
    while (i < argc && (argv[i][0] == '-' || !strcmp(argv[i], "app-server") || strstr(argv[i], "gemini.js"))) i++;
    if (i == argc) return 1;
    pid_t child = fork();
    if (child == 0) { execvp(argv[i], argv + i); _exit(127); }
    waitpid(child, 0, 0);
    return 0;
}
C
mkdir -p "$TMP/bin"
/usr/bin/cc "$TMP/agent.c" -o "$TMP/bin/codex" || fail "cannot compile the fake agent"
cp "$TMP/bin/codex" "$TMP/bin/node"

# (d) Gemini starts itself again: the topmost node is the agent
serve '{}'
echo "$FIX" | "$TMP/bin/node" --flag /x/gemini.js "$TMP/bin/node" /x/gemini.js "$HOOK" --source gemini &
OUTER=$!
wait $SRV; wait $OUTER
[ "$(field pid)" = "$OUTER" ] || fail "(d) expected pid $OUTER: $(cat "$CAPTURE")"
echo "ok (d) Gemini relaunch"

# (e) Codex shared daemon: no pid; the terminal is that of the one Codex in the payload's cwd
tui() { (cd "$TMP/work" && ITERM_SESSION_ID="w0t0p0:$1" exec /usr/bin/script -q /dev/null "$TMP/bin/codex" sleep 8 </dev/null >/dev/null 2>&1) & }
daemon() {
  serve '{}'
  echo "{\"session_id\":\"s1\",\"cwd\":\"$TMP/work\"}" | TERM_PROGRAM=daemon "$TMP/bin/codex" app-server "$HOOK" --source codex
  wait $SRV
}
tui one
sleep 1
daemon
[ "$(field pid) $(field term.ITERM_SESSION_ID) $(field term.TERM_PROGRAM)" = "- w0t0p0:one -" ] || fail "(e) one terminal: $(cat "$CAPTURE")"
case "$(field tty)" in /dev/ttys*) ;; *) fail "(e) tty: $(cat "$CAPTURE")" ;; esac
tui two
sleep 1
daemon
[ "$(field pid) $(field tty) $(field term.ITERM_SESSION_ID)" = "- - -" ] || fail "(e) two terminals: $(cat "$CAPTURE")"
echo "ok (e) Codex daemon"
