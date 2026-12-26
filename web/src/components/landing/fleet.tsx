"use client";

import { AgentIcon } from "@/components/notch/agent-icon";
import { demo, useDemo } from "@/components/notch/demo-store";
import { StatusIcon } from "@/components/notch/icons";
import { cn } from "@/lib/utils";
import { MacMenuBar } from "./mac-menu-bar";
import { Section } from "./section";

/** The same sessions as the panel. A click opens the session in the notch. */
export function Fleet() {
  const { sessions } = useDemo();

  return (
    <Section id="fleet" title="See all your coding agent sessions at a glance.">
      <div className="mt-12 overflow-hidden rounded-[20px] border bg-white">
        <MacMenuBar />

        <ul>
          {sessions.map(({ id, agent, title, repo, state, doing }) => (
            <li key={id} className="border-t first:border-t-0">
              <button
                type="button"
                onClick={() => demo.pick(id)}
                className={cn(
                  "fleet-row grid w-full cursor-pointer grid-cols-[auto_minmax(0,1fr)_minmax(0,1fr)] items-center gap-x-4 px-[clamp(20px,2.5vw,32px)] py-3.5 text-left hover:bg-foreground/3 max-md:grid-cols-[auto_minmax(0,1fr)]",
                  state === "needsYou" && "bg-[#fff8e6]",
                )}
              >
                <StatusIcon state={state} className="text-[22px]" />
                <span className="min-w-0">
                  <span className="flex items-center gap-2">
                    <AgentIcon agent={agent} className="size-3.5" />
                    <span className="truncate font-medium">{title}</span>
                  </span>
                  <span className="block text-sm text-muted-foreground">{repo}</span>
                </span>
                <span
                  className={cn(
                    "truncate text-sm leading-6 text-muted-foreground max-md:col-start-2",
                    state === "working" && "font-mono",
                    state === "needsYou" && "font-medium text-foreground",
                  )}
                >
                  {doing}
                </span>
              </button>
            </li>
          ))}
        </ul>
      </div>
    </Section>
  );
}
