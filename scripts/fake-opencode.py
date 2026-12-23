#!/usr/bin/env python3
"""A fake OpenCode 2.x service, to try Notchme with OpenCode without a model or a login.

It registers itself in <home>/.local/state/opencode/service.json, plays one scripted turn for each card type, and
prints each call that it receives. It waits for the answer of a card before the next step.

    python3 scripts/fake-opencode.py /tmp/nm-home
    CFFIXED_USER_HOME=/tmp/nm-home .build/debug/Notchme
"""

import base64
import json
import os
import queue
import secrets
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

PASSWORD = secrets.token_urlsafe(24)
ROOT, CHILD = "ses_fakeroot", "ses_fakechild"
SESSIONS = {
    ROOT: {"id": ROOT, "title": "Fake OpenCode session", "location": {"directory": os.getcwd()}},
    CHILD: {"id": CHILD, "parentID": ROOT, "location": {"directory": os.getcwd()}},
}

lock = threading.Condition()
active = set()
permissions = {}        # id -> request
forms = {}              # id -> form
interrupts = []
flaky = set()           # ids whose first reply gets no response
streams = []            # one queue per event stream


def log(line):
    print(line, flush=True)


def emit(kind, data):
    event = {"id": "evt_" + secrets.token_hex(6), "created": int(time.time() * 1000), "type": kind, "data": data}

    with lock:
        for stream in streams:
            stream.put(event)


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *_):
        pass

    def reply(self, status, body=None):
        data = b"" if body is None else json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def authorized(self):
        expected = "Basic " + base64.b64encode(f"opencode:{PASSWORD}".encode()).decode()

        if self.headers.get("Authorization") == expected:
            return True

        log(f"401 {self.command} {self.path}")
        self.reply(401)
        return False

    def parts(self):
        return self.path.split("?")[0].strip("/").split("/")[1:]     # without "api"

    def do_GET(self):
        if not self.authorized():
            return

        p = self.parts()

        if p == ["info"]:
            self.reply(200, {"version": "fake", "pid": os.getpid(), "urls": [], "paths": {"tmp": "/tmp"}})
        elif p == ["event"]:
            self.stream()
        elif p == ["session", "active"]:
            self.reply(200, {"data": {s: {"type": "running"} for s in active}})
        elif len(p) == 2 and p[1] in SESSIONS:
            self.reply(200, {"data": SESSIONS[p[1]]})
        elif len(p) == 3 and p[2] in ("permission", "form"):
            items = permissions if p[2] == "permission" else forms
            self.reply(200, {"data": [v for v in list(items.values()) if v["sessionID"] == p[1]]})
        else:
            self.reply(404)

    def stream(self):
        events = queue.Queue()

        with lock:
            streams.append(events)
            lock.notify_all()

        log("subscribed")
        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream")
        self.send_header("Connection", "close")
        self.end_headers()
        self.close_connection = True

        try:
            self.frame({"id": "evt_0", "type": "server.connected", "data": {}})

            while True:
                try:
                    event = events.get(timeout=15)
                except queue.Empty:
                    self.wfile.write(b": heartbeat\n\n")
                    self.wfile.flush()
                    continue

                if event == "drop":
                    return
                if event == "stall":                # open, but dead: no heartbeat either
                    while events.get() != "drop":
                        pass
                    return

                self.frame(event)
        except OSError:
            pass
        finally:
            with lock:
                if events in streams:
                    streams.remove(events)
            log("unsubscribed")

    def frame(self, event):
        self.wfile.write(f"data: {json.dumps(event, ensure_ascii=False)}\n\n".encode())
        self.wfile.flush()

    def body(self):
        length = int(self.headers.get("Content-Length") or 0)
        return json.loads(self.rfile.read(length)) if length else None

    def do_POST(self):
        if not self.authorized():
            return

        p, body = self.parts(), self.body()

        if len(p) == 3 and p[2] == "interrupt":
            log(f"POST {self.path}")
            with lock:
                interrupts.append(p[1])
                lock.notify_all()
            self.reply(200, {"interrupted": True})
        elif len(p) == 5 and p[4] == "reply" and p[2] == "permission":
            self.settle(permissions, p[1], p[3], body, 404)
        elif len(p) == 5 and p[4] == "reply" and p[2] == "form":
            self.settle(forms, p[1], p[3], body, 409)
        else:
            self.reply(404)

    def do_DELETE(self):
        p = self.parts()

        if self.authorized() and len(p) == 4 and p[2] == "form":
            self.settle(forms, p[1], p[3], None, 409)

    def settle(self, items, session, item, body, gone):
        line = f"{self.command} {self.path} {json.dumps(body)}"

        if item in flaky:
            flaky.discard(item)
            log(line + " -> no response")
            self.close_connection = True
            return

        with lock:
            found = item in items and items[item]["sessionID"] == session
            if found:
                del items[item]
                lock.notify_all()

        log(line + f" -> {204 if found else gone}")
        self.reply(204 if found else gone)

        if not found:
            return
        if items is permissions:
            emit("permission.replied", {"sessionID": session, "requestID": item, "reply": body["decision"]})
        else:
            emit("form.replied" if body else "form.cancelled", {"sessionID": session, "id": item})


def ask(item, action, resources, save=(), session=ROOT, quiet=False):
    request = {"id": item, "sessionID": session, "action": action, "resources": resources, "save": list(save)}
    permissions[item] = request
    log(f"step: permission {item}")
    if not quiet:
        emit("permission.asked", request)


def question(item, fields, title="Questions"):
    forms[item] = {"id": item, "sessionID": ROOT, "title": title, "fields": fields}
    log(f"step: form {item}")
    emit("form.created", {"form": forms[item]})


def wait_for(done):
    with lock:
        lock.wait_for(done)


def answered(item):
    wait_for(lambda: item not in permissions and item not in forms)


def in_terminal(item, after=1.5):
    """The user answers in the TUI."""
    time.sleep(after)
    log(f"step: {item} answered in the terminal")

    if permissions.pop(item, None):
        emit("permission.replied", {"sessionID": ROOT, "requestID": item, "reply": "once"})
    if forms.pop(item, None):
        emit("form.cancelled", {"sessionID": ROOT, "id": item})

    time.sleep(1.5)     # time to see the card go


def turn(prompt):
    active.add(ROOT)
    emit("session.inbox.enqueued",
         {"sessionID": ROOT, "inboxID": "msg_1", "item": {"type": "user", "payload": {"text": prompt}}})
    emit("session.execution.started", {"sessionID": ROOT})


def scenario(stall):
    wait_for(lambda: streams)
    time.sleep(1)
    log("step: turn")
    turn("Run the tests")
    tool = {"sessionID": ROOT, "assistantMessageID": "msg_2", "id": "call_1"}
    emit("session.tool.input.started", {**tool, "name": "shell"})
    emit("session.tool.called", {**tool, "input": {"command": "npm test"}, "executed": False})

    ask("per_allow", "shell", ["npm test"], save=["npm *"])
    answered("per_allow")
    ask("per_always", "edit", ["src/a.swift"], save=["*"])
    answered("per_always")

    active.add(CHILD)
    ask("per_deny", "external_directory", ["/etc"], session=CHILD)
    answered("per_deny")
    active.discard(CHILD)

    question("frm_choice", [
        {"key": "q0", "type": "string", "title": "Mode", "description": "Which mode?", "custom": True,
         "options": [{"value": "fast-value", "label": "Fast"}, {"value": "safe-value", "label": "Safe"}]},
        {"key": "q1", "type": "multiselect", "title": "Which targets?",
         "options": [{"value": "a", "label": "App"}, {"value": "w", "label": "Web"}]},
    ])
    answered("frm_choice")

    ask("per_tui", "shell", ["echo answered in the terminal"])
    in_terminal("per_tui")

    # Reconnect: one card stays, one is settled and one is asked while nobody listens.
    ask("per_kept", "shell", ["echo kept"])
    ask("per_gone", "shell", ["echo gone"])
    time.sleep(1.5)

    if stall:
        log("step: stall the stream")
        silent = list(streams)
        permissions.pop("per_gone", None)
        ask("per_missed", "shell", ["echo missed"], quiet=True)
        for s in silent:
            s.put("stall")
        wait_for(lambda: any(s not in silent for s in streams))
        for s in silent:
            s.put("drop")
    else:
        log("step: drop the stream")
        with lock:
            for s in streams:
                s.put("drop")
            streams.clear()
        permissions.pop("per_gone", None)
        ask("per_missed", "shell", ["echo missed"], quiet=True)

    answered("per_kept")
    answered("per_missed")

    question("frm_passive", [{"key": "n", "type": "number", "title": "Count"}], title="How many?")
    in_terminal("frm_passive")

    log("step: press Stop")
    wait_for(lambda: interrupts)
    active.discard(ROOT)
    emit("session.execution.interrupted", {"sessionID": ROOT, "reason": "user"})

    time.sleep(1.5)
    turn("Try again")
    flaky.add("per_flaky")
    ask("per_flaky", "shell", ["echo the first reply is lost"])
    answered("per_flaky")

    ask("per_jump", "shell", ["echo press Jump"])
    in_terminal("per_jump", after=4)

    emit("session.text.ended", {"sessionID": ROOT, "assistantMessageID": "msg_3", "ordinal": 0, "text": "All done."})
    active.discard(ROOT)
    emit("session.execution.succeeded", {"sessionID": ROOT})
    log("step: done")


def main():
    if len(sys.argv) < 2 or os.path.realpath(sys.argv[1]) == os.path.expanduser("~"):
        sys.exit("usage: fake-opencode.py <home that is not your own> [--stall]")

    server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    server.daemon_threads = True

    folder = os.path.join(sys.argv[1], ".local/state/opencode")
    os.makedirs(folder, exist_ok=True)
    registration = os.path.join(folder, "service.json")

    with open(os.open(registration, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as f:
        json.dump({"id": "fake", "version": "fake", "url": f"http://127.0.0.1:{server.server_port}",
                   "pid": os.getpid(), "password": PASSWORD}, f)

    threading.Thread(target=scenario, args=["--stall" in sys.argv], daemon=True).start()
    log(f"listening on 127.0.0.1:{server.server_port}, registered in {registration}")

    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        os.remove(registration)


if __name__ == "__main__":
    main()
