import { siteConfig } from "@/config/site";
import { DownloadButton } from "./cta";
import { FloatingAgents } from "./floating-agents";

export function Download() {
  return (
    <section id="download" className="border-t pt-[clamp(5rem,7.5vw,6rem)] text-center">
      <h2 className="mx-auto max-w-[816px] px-6 text-[clamp(2.25rem,6vw,3.75rem)] leading-[1.05] font-bold tracking-[-0.035em] text-balance">
        Manage a <span className="highlight">fleet</span> of workers, not a list of chats.
      </h2>

      <div className="mt-9">
        <DownloadButton />
        <p className="mt-4 px-6 text-sm text-muted-foreground">For Claude Code · {siteConfig.platform}</p>
      </div>

      <FloatingAgents />
    </section>
  );
}
