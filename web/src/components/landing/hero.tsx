import { siteConfig } from "@/config/site";
import { DownloadButton, GithubButton } from "./cta";
import { DemoToggle } from "./demo-toggle";
import { HeroLogo } from "./logo";

export function Hero() {
  return (
    <section
      id="hero"
      className="grid grid-cols-[minmax(0,1.15fr)_minmax(0,0.85fr)] items-center gap-10 px-[clamp(1.5rem,4vw,2.5rem)] py-[clamp(5rem,7.5vw,6rem)] max-lg:grid-cols-1"
    >
      <div>
        <h1 className="text-[clamp(2.25rem,6vw,3.75rem)] leading-[1.08] font-bold tracking-[-0.035em] text-balance">
          Answer <span className="highlight">Claude Code</span> from your Mac <span className="highlight">notch</span>.
        </h1>
        <p className="mt-6 max-w-xl text-lg text-pretty text-muted-foreground">
          See every running session. Approve permissions, answer questions and approve plans without leaving what you do.
        </p>

        <div className="mt-8 flex flex-wrap gap-3">
          <DownloadButton />
          <GithubButton />
        </div>
        <p className="mt-5 text-sm text-muted-foreground">{siteConfig.requirements}</p>
      </div>

      <div className="flex flex-col items-center gap-4">
        <HeroLogo />
        <DemoToggle />
      </div>
    </section>
  );
}
