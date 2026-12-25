import { RequestDetail } from "@/components/notch/session-detail";
import { requests, sessions } from "@/config/demo";
import { siteConfig } from "@/config/site";
import { InstallCommand } from "./install-command";
import { Section } from "./section";
import { StillPanel } from "./still-panel";

const { api, web, docs } = sessions;

/** The prompt, and the panel after it. */
export function Themes() {
  return (
    <Section
      id="themes"
      title={siteConfig.themeLine}
      className="grid grid-cols-2 gap-x-10 gap-y-6 max-lg:grid-cols-1 [&>:first-child]:self-end"
    >
      <div>
        <p className="max-w-md text-lg text-pretty text-muted-foreground">{siteConfig.themeText}</p>
        <InstallCommand className="mt-8" prompt={siteConfig.themePrompt} />
      </div>

      <div className="block-card flex min-w-0 flex-col overflow-hidden rounded-[28px] bg-tint-yellow px-7 max-lg:mt-6 max-sm:rounded-[26px] max-sm:px-5 lg:col-start-2 lg:row-span-2 lg:row-start-1">
        <StillPanel
          wide
          theme="gruvbox"
          counts={[["needsYou", 1], ["working", 1]]}
          session={{ ...api, state: "needsYou" }}
          kind="permission"
          detail={<RequestDetail request={requests.permission} answer={{ picked: [] }} />}
          others={[web, docs]}
        />
      </div>
    </Section>
  );
}
