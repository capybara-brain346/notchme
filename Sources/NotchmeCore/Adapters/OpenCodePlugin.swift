import Foundation

/// The OpenCode plugin (OpenCode has no shell hooks). Installer writes it to OpenCode's plugin dir as fileName.
///
/// Contract with OpenCodeAdapter. The plugin runs
///   notch-hook --source opencode --event <Name> [--block]
/// and writes one JSON object to its stdin (a Claude-style payload):
///   {session_id, hook_event_name, cwd?, prompt?, tool_name?, tool_input?, last_assistant_message?}
/// Events: SessionStart, SessionEnd, UserPromptSubmit, PreToolUse, PostToolUse, Stop, and with --block
///   PermissionRequest: tool_name = permission name, tool_input = {patterns, command?|pattern?}
///   PermissionRequest with tool_name "AskUserQuestion": tool_input = {questions:[{question, header, options:[{label, description}], multiSelect}]}
/// notch-hook prints one JSON line, or nothing (no opinion: OpenCode keeps its own prompt):
///   {"reply":"once"|"always"|"reject"}   permission answer, POST /permission/{id}/reply
///   {"answers":[["label"], ...]}         question answer, one label list per question, POST /question/{id}/reply
///   {"reject":true}                      question skipped, POST /question/{id}/reject
///   {"abort":true}                       soft stop (sent with a reject for a pending request), POST /session/{id}/abort
/// Only the OpenCode 1.x plugin API (server() hooks) is covered: UNVERIFIED against a real OpenCode.
public enum OpenCodePlugin {
    public static let fileName = "notchme.js"

    public static let source: String = {
        let hook = String(decoding: JSON.string(Config.hookPath.path).data(), as: UTF8.self)

        return #"""
        // Notchme plugin for OpenCode. Written by Notchme: do not edit.
        import { execFile } from "child_process";

        const HOOK = \#(hook);

        const pretty = (name) => String(name).charAt(0).toUpperCase() + String(name).slice(1);

        // One notch-hook round trip. Resolves the parsed reply, or null for "no opinion".
        function hook(name, payload, block) {
          return new Promise((resolve) => {
            const args = ["--source", "opencode", "--event", name];
            if (block) args.push("--block");

            const child = execFile(HOOK, args, (err, stdout) => {
              try { resolve(JSON.parse(stdout)); } catch { resolve(null); }
            });

            child.stdin.on("error", () => {});
            child.stdin.end(JSON.stringify({ hook_event_name: name, ...payload }));
          });
        }

        export default {
          id: "notchme",
          server: async ({ serverUrl }) => {
            const cwds = new Map();      // session id -> directory
            const texts = new Map();     // session id -> last assistant text
            const roles = new Map();     // message id -> role
            const started = new Set();   // tool call ids already sent as PreToolUse
            const asking = new Set();    // sessions with an open blocking request

            const post = (path, body) => fetch(new URL(path, serverUrl), {
              method: "POST",
              headers: { "content-type": "application/json" },
              body: body === undefined ? undefined : JSON.stringify(body),
            }).catch(() => {});

            async function send(sid, name, payload = {}, block = false) {
              // While a request is open, other events would look like "answered in the terminal".
              if (asking.has(sid) && name !== "SessionStart" && name !== "SessionEnd") return null;
              if (block) asking.add(sid);

              const reply = await hook(name, { session_id: sid, cwd: cwds.get(sid), ...payload }, block);

              if (block) asking.delete(sid);
              if (reply?.abort) post("/session/" + sid + "/abort");

              return reply;
            }

            async function handle(type, p) {
              switch (type) {
                case "session.created":
                  cwds.set(p.info.id, p.info.directory);
                  return send(p.info.id, "SessionStart");

                case "session.deleted":
                  return send(p.info.id, "SessionEnd");

                case "session.status":
                  if (p.status?.type === "busy") {
                    texts.delete(p.sessionID);
                    return send(p.sessionID, "UserPromptSubmit");
                  }
                  if (p.status?.type === "idle") {
                    return send(p.sessionID, "Stop", { last_assistant_message: texts.get(p.sessionID) });
                  }
                  return;

                case "message.updated":
                  roles.set(p.info.id, p.info.role);
                  return;

                case "message.part.updated": {
                  const part = p.part;

                  if (part.type === "text" && roles.get(part.messageID) === "assistant") {
                    texts.set(part.sessionID, part.text);
                  } else if (part.type === "tool") {
                    const status = part.state?.status;

                    if (status === "running" && !started.has(part.callID)) {
                      started.add(part.callID);
                      return send(part.sessionID, "PreToolUse", { tool_name: pretty(part.tool), tool_input: part.state.input });
                    }
                    if (status === "completed" || status === "error") {
                      return send(part.sessionID, "PostToolUse", { tool_name: pretty(part.tool) });
                    }
                  }
                  return;
                }

                case "permission.asked": {
                  const items = p.patterns ?? [];
                  const input = p.permission === "bash" ? { patterns: items, command: items.join(" && ") } : { patterns: items, pattern: items.join(", ") };
                  const reply = await send(p.sessionID, "PermissionRequest", { tool_name: pretty(p.permission), tool_input: input }, true);

                  if (reply?.reply) await post("/permission/" + p.id + "/reply", { reply: reply.reply });
                  return;
                }

                case "question.asked": {
                  const questions = (p.questions ?? []).map((q) => ({
                    question: q.question,
                    header: q.header,
                    options: (q.options ?? []).map((o) => ({ label: o.label, description: o.description })),
                    multiSelect: q.multiple ?? false,
                  }));
                  const reply = await send(p.sessionID, "PermissionRequest", { tool_name: "AskUserQuestion", tool_input: { questions } }, true);

                  if (reply?.answers) await post("/question/" + p.id + "/reply", { answers: reply.answers });
                  else if (reply?.reject) await post("/question/" + p.id + "/reject");
                  return;
                }
              }
            }

            return {
              event: async ({ event }) => {
                try { await handle(event.type, event.properties ?? {}); } catch {}
              },
            };
          },
        };
        """#
    }()
}
