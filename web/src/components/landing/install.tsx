import { siteConfig } from "@/config/site";
import { FloatingAgents } from "./floating-agents";
import { InstallCommand } from "./install-command";

export function Install() {
  return (
    <section id="install" className="border-t pt-[clamp(5rem,7.5vw,6rem)] text-center">
      <h2 className="mx-auto max-w-[816px] px-6 text-[clamp(2.25rem,6vw,3.75rem)] leading-[1.05] font-bold tracking-[-0.035em] text-balance">
        Manage a <span className="highlight">fleet</span> of workers, not a list of chats.
      </h2>

      <div className="mt-9 px-6">
        <InstallCommand className="mx-auto" />
        <p className="mt-3 text-sm text-muted-foreground">For Claude Code · {siteConfig.platform}</p>
      </div>

      <FloatingAgents />
    </section>
  );
}
