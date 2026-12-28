import { AgentIcon } from "@/components/notch/agent-icon";
import { agentNames, type AgentId } from "@/config/demo";
import { siteConfig } from "@/config/site";
import { DemoToggle } from "./demo-toggle";
import { InstallCommand } from "./install-command";
import { HeroLogo } from "./logo";

const badge = siteConfig.productHuntBadge;

export function Hero() {
  return (
    <section
      id="hero"
      className="grid grid-cols-[minmax(0,1.15fr)_minmax(0,0.85fr)] items-center gap-10 px-[clamp(1.5rem,4vw,2.5rem)] py-[clamp(5rem,7.5vw,6rem)] max-lg:grid-cols-1"
    >
      <div>
        <h1 className="text-[clamp(2.25rem,6vw,3.75rem)] leading-[1.08] font-bold tracking-[-0.035em] text-balance">
          {siteConfig.tagline}
        </h1>
        <p className="mt-6 max-w-xl text-lg text-pretty text-muted-foreground">
          {siteConfig.intro}
        </p>

        <InstallCommand className="mt-8" />
        <p className="mt-3 text-sm text-muted-foreground">{siteConfig.requirements}</p>

        <div
          role="img"
          aria-label={`Works with ${Object.values(agentNames).join(", ")}`}
          className="mt-4 flex items-center gap-4"
        >
          {(Object.keys(agentNames) as AgentId[]).map((agent) => (
            <AgentIcon key={agent} agent={agent} className="size-4" />
          ))}
        </div>

        <a href={badge.href} target="_blank" rel="noopener noreferrer" className="mt-8 block w-fit max-lg:mx-auto">
          {/* eslint-disable-next-line @next/next/no-img-element -- Product Hunt serves the badge image from its own URL */}
          <img src={badge.src} alt={badge.alt} width={badge.width} height={badge.height} />
        </a>
      </div>

      <div className="flex flex-col items-center gap-4">
        <HeroLogo />
        <DemoToggle />
      </div>
    </section>
  );
}
