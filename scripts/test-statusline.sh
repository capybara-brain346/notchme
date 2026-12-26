#!/bin/bash
# Black-box check of notch-hook --statusline in a temp home, so the real app can run.
set -uo pipefail
cd "$(dirname "$0")/.."
swift build --product notch-hook 2>&1 | tail -3 || exit 1
HOOK="$(swift build --show-bin-path)/notch-hook"
fail() { echo "FAIL: $1"; exit 1; }
now() { python3 -c 'import time;print(time.time())'; }
quick() { python3 -c "import sys;sys.exit(0 if $2-$1<1 else 1)"; }

# Under /tmp: a socket path must stay under 104 bytes.
TMP=$(mktemp -d /tmp/nm.XXXXXX) || exit 1
TMP=$(cd "$TMP" && pwd -P)
trap '{ kill $(jobs -p); wait; } 2>/dev/null; rm -rf "$TMP"' EXIT
export CFFIXED_USER_HOME="$TMP"
DIR="$TMP/Library/Application Support/Notchme"
mkdir -p "$DIR"

# original <command>: the user's own status line, as the Installer saves it.
original() { python3 -I -c 'import json,sys;json.dump({"statusLine":{"type":"command","command":sys.argv[1]}},open(sys.argv[2],"w"))' "$1" "$DIR/statusline.json"; }

# Spacing and non-ASCII bytes that a re-encoded input would lose.
printf '{"session_id":"s1",  "x":"é"}' > "$TMP/in"

# (a) no status line of the user: nothing printed
OUT=$("$HOOK" --statusline < "$TMP/in" 2>&1); CODE=$?
[ -z "$OUT" ] && [ $CODE -eq 0 ] || fail "(a) got '$OUT' / $CODE"
echo "ok (a) no original"

# (b) app closed: same stdin bytes, stdout, stderr and exit code, without delay
original 'cat; echo warn >&2; exit 3'
START=$(now)
"$HOOK" --statusline < "$TMP/in" > "$TMP/out" 2> "$TMP/err"; CODE=$?
END=$(now)
cmp -s "$TMP/in" "$TMP/out" && [ "$(cat "$TMP/err")" = "warn" ] && [ $CODE -eq 3 ] || fail "(b) code $CODE, '$(cat "$TMP/out")', '$(cat "$TMP/err")'"
quick "$START" "$END" || fail "(b) too slow"
original 'kill -TERM $$'
"$HOOK" --statusline < "$TMP/in" 2>/dev/null; CODE=$?
[ $CODE -eq 143 ] || fail "(b) a command that dies by a signal: $CODE"
echo "ok (b) passthrough"

# (c) the app gets the input as a statusline message, and a reply is not waited for
original 'echo line'
python3 -I - "$DIR/notch.sock" "$TMP/capture" <<'PY' &
import socket, sys, time
s = socket.socket(socket.AF_UNIX); s.bind(sys.argv[1]); s.listen(1)
s.settimeout(20)
c, _ = s.accept()
data = b""
while not data.endswith(b"\n"):
    chunk = c.recv(65536)
    if not chunk: break
    data += chunk
open(sys.argv[2], "wb").write(data)
time.sleep(5)
PY
SRV=$!
for _ in $(seq 50); do [ -S "$DIR/notch.sock" ] && break; sleep 0.1; done
START=$(now)
OUT=$("$HOOK" --statusline < "$TMP/in")
END=$(now)
[ "$OUT" = "line" ] || fail "(c) got '$OUT'"
quick "$START" "$END" || fail "(c) waited for the app"
sleep 0.3
python3 -I -c 'import json,sys;m=json.load(open(sys.argv[1]));sys.exit(0 if (m["type"],m["source"],m["payload"]["session_id"])==("statusline","claude","s1") else 1)' "$TMP/capture" \
  || fail "(c) message: $(cat "$TMP/capture" 2>&1)"
kill $SRV; wait $SRV 2>/dev/null
echo "ok (c) message"

# (d) a cancel leaves no process behind, also inside a pipeline
original 'sleep 31.5 | cat; echo end'
"$HOOK" --statusline < "$TMP/in" > "$TMP/out" &
PID=$!
sleep 1
pgrep -f "sleep 31.5" >/dev/null || fail "(d) the command did not start"
kill -TERM $PID; wait $PID 2>/dev/null
sleep 0.5
! pgrep -f "sleep 31.5" >/dev/null || fail "(d) orphan process"
echo "ok (d) cancel"

# (e) a command that calls ours again ends
original "echo once; '$HOOK' --statusline"
OUT=$("$HOOK" --statusline < "$TMP/in")
[ "$OUT" = "once" ] || fail "(e) got '$OUT'"
echo "ok (e) no loop"
