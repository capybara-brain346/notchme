#!/bin/bash
# Black-box check of notch-hook: no app -> silent exit 0; fake Socket -> reply printed and request line well formed.
set -u
cd "$(dirname "$0")/.."
swift build --product notch-hook 2>&1 | tail -3
HOOK="$(swift build --show-bin-path)/notch-hook"
SOCK="$HOME/Library/Application Support/Notchme/notch.sock"
FIX='{"session_id":"s1","hook_event_name":"PreToolUse","tool_name":"Bash"}'
fail() { echo "FAIL: $1"; exit 1; }

if [ -e "$SOCK" ]; then fail "real socket exists at $SOCK; quit the app first"; fi

# (a) no socket
START=$(python3 -c 'import time;print(time.time())')
OUT=$(echo "$FIX" | "$HOOK" --source claude); CODE=$?
END=$(python3 -c 'import time;print(time.time())')
[ -z "$OUT" ] && [ $CODE -eq 0 ] || fail "(a) expected empty output and exit 0, got '$OUT' / $CODE"
python3 -c "import sys;sys.exit(0 if $END-$START<0.5 else 1)" || fail "(a) too slow"
echo "ok (a) no socket"

# (b) fake Socket
mkdir -p "$(dirname "$SOCK")"
CAPTURE=$(mktemp)
python3 -I - "$SOCK" "$CAPTURE" <<'PY' &
import socket, sys
s = socket.socket(socket.AF_UNIX); s.bind(sys.argv[1]); s.listen(1)
c, _ = s.accept()
data = b""
while not data.endswith(b"\n"):
    chunk = c.recv(65536)
    if not chunk: break
    data += chunk
open(sys.argv[2], "wb").write(data)
c.sendall(b'{"stdout":{"ok":true}}\n'); c.close()
PY
SRV=$!
for _ in $(seq 50); do [ -S "$SOCK" ] && break; sleep 0.1; done
OUT=$(echo "$FIX" | "$HOOK" --source claude --event PreToolUse --block); CODE=$?
wait $SRV
rm -f "$SOCK"
[ "$OUT" = '{"ok":true}' ] && [ $CODE -eq 0 ] || fail "(b) expected {\"ok\":true} exit 0, got '$OUT' / $CODE"
for k in '"source":"claude"' '"event":"PreToolUse"' '"hook_event_name":"PreToolUse"' '"v":1'; do
  grep -q "$k" "$CAPTURE" || fail "(b) request line lacks $k: $(cat "$CAPTURE")"
done
echo "ok (b) fake Socket"
rm -f "$CAPTURE"
