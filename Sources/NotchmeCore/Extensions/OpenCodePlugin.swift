/// The OpenCode TUI plugin. The service runs the sessions, so only the TUI knows the terminal of one: Jump needs this.
enum OpenCodePlugin {
    /// Sends Attach when the TUI shows another session, and when that session starts to run: the app can have
    /// started after the first Attach.
    static let source = ExtensionSource.header(source: "opencode") + "\n\n" + #"""
        export default {
          id: "notchme",
          setup(context) {
            let seen;
            let wasRunning = false;

            const look = () => {
              // A throw here would break the TUI.
              try {
                const route = context.ui.router.current();
                if (route.type !== "session") return;

                const id = context.data.session.root(route.sessionID) ?? route.sessionID;
                const running = context.data.session.status(id) === "running";
                const news = id !== seen || (running && !wasRunning);
                seen = id;
                wasRunning = running;
                if (!news) return;

                const info = context.data.session.get(id);
                const cwd = info?.location?.directory ?? context.location?.directory;
                hook("Attach", { session_id: id, cwd, title: info?.title });
              } catch {}
            };

            const timer = setInterval(look, \#(Config.openCodeRouteMilliseconds));
            timer.unref?.();
            look();

            return () => clearInterval(timer);
          },
        };

        """#
}
