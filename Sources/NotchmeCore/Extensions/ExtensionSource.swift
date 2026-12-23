import Foundation

/// JavaScript that every extension of ours shares. The Pi extension and the OpenCode TUI plugin start with it.
enum ExtensionSource {
    /// The file marker, then `hook(name, payload, { block, signal })`: one notch-hook run.
    /// It never rejects. It resolves `{ reply, lost }`: `reply` is the parsed JSON or null (no opinion, or the app does not run),
    /// `lost` is true when nobody decided although the app runs: it went away, could not read the payload, or notch-hook died.
    static func header(source: String) -> String {
        let path = String(decoding: JSON.string(Config.hookPath.path).data(), as: UTF8.self)

        return #"""
        \#(Config.fileMarker)
        import { execFile } from "node:child_process";

        const HOOK = \#(path);

        function hook(name, payload, { block = false, signal } = {}) {
          return new Promise((resolve) => {
            const args = ["--source", "\#(source)", "--pid", String(process.pid)];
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
        """#
    }
}
