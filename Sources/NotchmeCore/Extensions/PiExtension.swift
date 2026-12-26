import Foundation

/// The Pi extension that the Installer writes: it tells the app what Pi does, and holds a tool call while the user decides.
enum PiExtension {
    static let source = #"""
    \#(Config.fileMarker)
    import { execFile } from "node:child_process";

    const HOOK = \#(literal(Config.hookPath.path));

    function hook(name, payload, { block = false, signal } = {}) {
      return new Promise((resolve) => {
        const args = ["--source", "pi", "--pid", String(process.pid)];
        if (block) args.push("--block");

        try {
          const child = execFile(HOOK, args, { signal }, (error, stdout, stderr) => {
            let reply = null;
            try { reply = JSON.parse(stdout); } catch {}

            // Only a notch-hook that is not there means that Notchme is not there.
            const died = error !== null && !["ENOENT", "EACCES"].includes(error.code);
            resolve({ reply, lost: died || String(stderr).includes("no reply") });
          });

          child.stdin.on("error", () => {});
          child.stdin.end(JSON.stringify({ hook_event_name: name, ...payload }));
        } catch {
          resolve({ reply: null, lost: true });
        }
      });
    }

    const DENIED = { block: true, reason: \#(literal(Config.denyReason)), terminate: true };
    const STOPPED = { block: true, reason: \#(literal(Config.stopReason)), terminate: true };
    const UNASKED = { block: true, reason: \#(literal(Config.piUnaskedReason)) };

    export default function notchme(pi) {
      const always = new Set(); // bash: the exact command; other tools: the tool name
      let queue = Promise.resolve();
      let listener; // AbortController of the open StopListener
      let last; // last assistant message of the run
      const inputs = new Map(); // tool input by call id: the end event has none

      const session = (ctx) => ({ session_id: ctx.sessionManager.getSessionId(), cwd: ctx.cwd });

      // One queue keeps the order of the events. Pi does not wait for it.
      function send(ctx, name, fields) {
        const payload = { ...session(ctx), ...fields };
        queue = queue.then(() => hook(name, payload));
        return queue;
      }

      // A throw must not break Pi.
      function on(event, handle) {
        pi.on(event, async (e, ctx) => {
          try { await handle(e, ctx); } catch {}
        });
      }

      function stopListening() {
        listener?.abort();
        listener = undefined;
      }

      on("session_start", (_e, ctx) => {
        send(ctx, "SessionStart", { title: ctx.sessionManager.getSessionName() });
      });

      on("session_info_changed", (e, ctx) => {
        send(ctx, "Attach", { title: e.name });
      });

      on("before_agent_start", (e, ctx) => {
        if (e.messageType !== "custom") send(ctx, "UserPromptSubmit", { prompt: e.prompt });
      });

      on("agent_start", (_e, ctx) => {
        if (listener) return;

        const mine = (listener = new AbortController());
        const payload = session(ctx);

        // After the events that are queued now: the app must see the new turn first, or an old Stop aborts it.
        queue.then(async () => {
          if (mine.signal.aborted) return;

          const { reply } = await hook("StopListener", payload, { block: true, signal: mine.signal });
          if (listener === mine) listener = undefined;
          if (reply?.abort) ctx.abort();
        }).catch(() => {});
      });

      on("message_end", (e) => {
        if (e.message.role === "assistant") last = e.message;
      });

      on("tool_execution_end", (e, ctx) => {
        const input = inputs.get(e.toolCallId);
        inputs.delete(e.toolCallId);
        send(ctx, "PostToolUse", { tool_name: e.toolName, tool_input: input, tool_response: { success: !e.isError } });
      });

      on("agent_settled", (e, ctx) => {
        stopListening();

        const message = last;
        last = undefined;

        if (e.aborted) {
          send(ctx, "Interrupt");
        } else if (message?.stopReason === "error") {
          send(ctx, "StopFailure", { error_details: message.errorMessage });
        } else {
          const text = message?.content?.filter((part) => part.type === "text").map((part) => part.text).join("\n");
          send(ctx, "Stop", { last_assistant_message: text });
        }
      });

      on("ui_prompt_start", (e, ctx) => {
        send(ctx, "Notification", { notification_type: "ui_prompt", message: e.title });
      });

      // While Pi is idle there is no turn to go on with: "Stop" keeps the session from "working".
      on("ui_prompt_end", (_e, ctx) => {
        send(ctx, ctx.isIdle() ? "Stop" : "PostToolUse");
      });

      on("session_shutdown", (_e, ctx) => {
        stopListening();
        return send(ctx, "SessionEnd");
      });

      // The app decides with the gate setting whether this is a request: if not, its reply is empty at once.
      pi.on("tool_call", async (e, ctx) => {
        let asked = false; // from the request on, an error must block
        inputs.set(e.toolCallId, e.input);

        try {
          const tool = e.toolName;
          const key = tool === "bash" ? `bash ${e.input.command}` : tool;
          const call = { tool_name: tool, tool_input: e.input };

          if (always.has(key)) {
            send(ctx, "PreToolUse", call);
            return;
          }

          const payload = { ...session(ctx), ...call, always: true };
          const signal = ctx.signal;
          await queue;

          asked = true;
          const { reply, lost } = await hook("PermissionRequest", payload, { block: true, signal });

          if (signal?.aborted) return STOPPED;
          if (reply?.abort) {
            ctx.abort();
            return STOPPED;
          }

          switch (reply?.decision) {
            // An allowed call shows in the activity too.
            case "always": always.add(key); // falls through
            case "allow": send(ctx, "PreToolUse", call); return;
            // With a reason Pi goes on, so that the model can act on it.
            case "deny": return reply.message ? { block: true, reason: `${DENIED.reason}: ${reply.message}` } : DENIED;
            case "ask": break;
            default: if (!lost) return; // no opinion, or the app does not run
          }

          // The app released the request, or went away while it was open: ask in the terminal.
          if (!ctx.hasUI) return UNASKED;

          const detail = String(e.input.command ?? e.input.path ?? JSON.stringify(e.input));
          return (await ctx.ui.confirm(`Allow ${tool}?`, detail, { signal })) ? undefined : DENIED;
        } catch {
          return asked ? UNASKED : undefined;
        }
      });
    }

    """#

    /// A Swift string as a JavaScript string literal.
    private static func literal(_ s: String) -> String {
        String(decoding: JSON.string(s).data(), as: UTF8.self)
    }
}
