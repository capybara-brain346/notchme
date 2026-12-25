// Loads the generated Pi extension with a fake `pi` and a fake notch-hook. It does not touch the app or the real home.
//   NOTCHME_PI_EXTENSION=/tmp/index.ts swift test --filter theInstallerWritesTheExtensionForPi
//   node scripts/test-pi-extension.mjs /tmp/index.ts
import assert from "node:assert/strict";
import { chmodSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { setTimeout as sleep } from "node:timers/promises";
import { pathToFileURL } from "node:url";

const source = readFileSync(process.argv[2], "utf8");
const dir = mkdtempSync(join(tmpdir(), "notchme-pi-"));
const log = join(dir, "log");
const replies = join(dir, "replies.json");
const fake = join(dir, "notch-hook");

// Replies by event name: an object is printed, "lost" is a dead app, "hang" waits until killed, nothing prints nothing.
writeFileSync(fake, `#!${process.execPath}
const fs = require("fs");
const payload = JSON.parse(fs.readFileSync(0, "utf8"));
const reply = JSON.parse(fs.readFileSync(${JSON.stringify(replies)}, "utf8"))[payload.hook_event_name];
const note = (phase) => fs.appendFileSync(${JSON.stringify(log)},
  JSON.stringify({ phase, pid: process.pid, args: process.argv.slice(2), ...payload }) + "\\n");
note("start");
if (reply === "hang") setInterval(() => {}, 1000);
else setTimeout(() => {
  if (reply === "killed") process.kill(process.pid, "SIGKILL");
  else if (reply === "lost") process.stderr.write("no reply\\n");
  else if (reply) process.stdout.write(JSON.stringify(reply));
  note("end");
}, payload.hook_event_name === "UserPromptSubmit" ? 200 : 0);
`);
chmodSync(fake, 0o755);

async function load(hookPath, name) {
  const file = join(dir, `${name}.mjs`);
  writeFileSync(file, source.replace(/^const HOOK = .*$/m, `const HOOK = ${JSON.stringify(hookPath)};`));

  const handlers = {};
  (await import(pathToFileURL(file))).default({ on: (event, handler) => { handlers[event] = handler; } });

  return (event, fields = {}, context = ctx) => handlers[event]({ type: event, ...fields }, context);
}

let aborts = 0;
let answer = true;
let idle = false;
const confirms = [];
const ctx = {
  cwd: "/work",
  hasUI: true,
  signal: undefined,
  sessionManager: { getSessionId: () => "s1", getSessionName: () => "Fix login" },
  abort: () => { aborts += 1; },
  isIdle: () => idle,
  ui: { confirm: async (title, message) => { confirms.push([title, message]); return answer; } },
};

const reply = (byEvent) => writeFileSync(replies, JSON.stringify(byEvent));
const entries = () => readFileSync(log, "utf8").split("\n").filter(Boolean).map((line) => JSON.parse(line));
const sent = () => entries().filter((entry) => entry.phase === "start");
const clear = () => writeFileSync(log, "");

async function until(condition, what) {
  for (let i = 0; i < 500; i += 1) {
    if (condition()) return;
    await sleep(10);
  }
  assert.fail(`timeout: ${what}`);
}

const names = () => sent().map((entry) => entry.hook_event_name);
const bash = (command) => ({ toolName: "bash", toolCallId: "c", input: { command } });
const denied = { block: true, reason: "Denied by the user in Notchme", terminate: true };
const stopped = { block: true, reason: "Stopped from notch", terminate: true };

reply({});
clear();
const emit = await load(fake, "main");

// Order: Pi does not wait, but the events arrive in order, and the StopListener opens after the prompt.
reply({ StopListener: "hang" });
await emit("session_start", { reason: "startup" });
await emit("before_agent_start", { messageType: "user", prompt: "Fix it" });
await emit("agent_start");
await emit("tool_execution_end", { toolName: "read" });
await emit("message_end", { message: { role: "assistant", stopReason: "stop", content: [{ type: "text", text: "Done." }] } });
await until(() => names().includes("StopListener"), "StopListener");
await emit("agent_settled", { aborted: false });
await until(() => names().includes("Stop"), "Stop");

const order = names().filter((name) => name !== "StopListener");
assert.deepEqual(order, ["SessionStart", "UserPromptSubmit", "PostToolUse", "Stop"]);

const promptEnd = entries().findIndex((e) => e.phase === "end" && e.hook_event_name === "UserPromptSubmit");
const listening = entries().findIndex((e) => e.phase === "start" && e.hook_event_name === "StopListener");
assert.ok(promptEnd >= 0 && listening > promptEnd, "the StopListener opened before the prompt was delivered");

const [start] = sent();
assert.equal(start.title, "Fix login");
assert.equal(start.session_id, "s1");
assert.equal(start.cwd, "/work");
assert.deepEqual(start.args, ["--source", "pi", "--pid", String(process.pid)]);
assert.equal(sent().at(-1).last_assistant_message, "Done.");

// Allow, and the request that the app gets.
reply({ PermissionRequest: { decision: "allow" } });
clear();
assert.equal(await emit("tool_call", bash("npm test")), undefined);
const [request] = sent();
assert.equal(request.hook_event_name, "PermissionRequest");
assert.deepEqual(request.tool_input, { command: "npm test" });
assert.equal(request.always, true);
assert.ok(request.args.includes("--block"));

// The allowed call goes to the activity.
await until(() => names().includes("PreToolUse"), "PreToolUse");
assert.deepEqual(sent()[1].tool_input, { command: "npm test" });

// No reply from an app that did not decide: run.
reply({});
assert.equal(await emit("tool_call", bash("ls")), undefined);

// Always: the same command sends no second request; another command does.
reply({ PermissionRequest: { decision: "always" } });
clear();
assert.equal(await emit("tool_call", bash("make")), undefined);
assert.equal(await emit("tool_call", bash("make")), undefined);
assert.equal(await emit("tool_call", bash("make clean")), undefined);
await until(() => names().length === 5, "five hooks");
assert.deepEqual(names().sort(), ["PermissionRequest", "PermissionRequest", "PreToolUse", "PreToolUse", "PreToolUse"]);

reply({ PermissionRequest: { decision: "deny" } });
assert.deepEqual(await emit("tool_call", bash("rm x")), denied);
assert.equal(confirms.length, 0);

// Released, or the app or notch-hook died: ask in the terminal. Without a UI: block.
for (const outcome of [{ decision: "ask" }, "lost", "killed"]) {
  reply({ PermissionRequest: outcome });
  confirms.length = 0;

  answer = true;
  assert.equal(await emit("tool_call", bash("git push")), undefined);
  answer = false;
  assert.deepEqual(await emit("tool_call", bash("git push")), denied);
  assert.deepEqual(confirms[0], ["Allow bash?", "git push"]);
  assert.equal((await emit("tool_call", bash("git push"), { ...ctx, hasUI: false })).block, true);
}

// A gate error while a request is open blocks.
const broken = { ...ctx, ui: { confirm: async () => { throw new Error("broken"); } } };
assert.equal((await emit("tool_call", bash("git push"), broken)).block, true);

// Stop from the notch while a request is open.
reply({ PermissionRequest: { abort: true } });
aborts = 0;
assert.deepEqual(await emit("tool_call", bash("sleep 9")), stopped);
assert.equal(aborts, 1);

// Escape in Pi while a request is open: the child dies and the call is blocked.
reply({ PermissionRequest: "hang" });
clear();
const controller = new AbortController();
const held = emit("tool_call", bash("sleep 9"), { ...ctx, signal: controller.signal });
await until(() => entries().length === 1, "request");
controller.abort();
assert.deepEqual(await held, stopped);

// The StopListener reply aborts Pi.
reply({ StopListener: { abort: true } });
aborts = 0;
await emit("agent_start");
await until(() => aborts === 1, "abort from the StopListener");

// The end of a run, and a prompt of the terminal while Pi runs or is idle.
reply({});
clear();
await emit("message_end", { message: { role: "assistant", stopReason: "error", errorMessage: "overloaded", content: [] } });
await emit("agent_settled", { aborted: false });
await emit("agent_settled", { aborted: true });
await emit("ui_prompt_start", { kind: "select", title: "Pick one" });
await emit("ui_prompt_end", { kind: "select" });
idle = true;
await emit("ui_prompt_end", { kind: "select" });
await until(() => entries().filter((e) => e.phase === "end").length === 5, "five hooks");
assert.deepEqual(names(), ["StopFailure", "Interrupt", "Notification", "PostToolUse", "Stop"]);
assert.equal(sent()[0].error_details, "overloaded");
assert.equal(sent()[2].message, "Pick one");

// The app does not run and notch-hook is not there: Pi goes on.
const absent = await load(join(dir, "missing"), "absent");
assert.equal(await absent("tool_call", bash("ls")), undefined);

// Shutdown delivers SessionEnd and leaves no child that keeps `pi -p` alive.
reply({ StopListener: "hang" });
clear();
await emit("agent_start");
await until(() => names().includes("StopListener"), "StopListener");
const child = sent()[0].pid;
await emit("session_shutdown", { reason: "quit" });
assert.equal(entries().at(-1).hook_event_name, "SessionEnd");

process.on("exit", (code) => {
  if (code === 0) assert.throws(() => process.kill(child, 0), "the StopListener child is still alive");
  rmSync(dir, { recursive: true, force: true });
  if (code === 0) console.log("Pi extension: all checks passed");
});

// Unref'd: it fires only if something else keeps the process alive.
setTimeout(() => { console.error("the process did not exit after session_shutdown"); process.exit(1); }, 5000).unref();
