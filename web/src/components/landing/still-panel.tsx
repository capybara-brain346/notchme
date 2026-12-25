import type { ReactNode } from "react";
import { StripAgents } from "@/components/notch/agent-icon";
import { StatusIcon } from "@/components/notch/icons";
import { SessionCard } from "@/components/notch/session-card";
import type { DemoRequest, Session, SessionState } from "@/config/demo";
import { cn } from "@/lib/utils";

/** The curve where the panel meets the top edge of the card. */
function Corner({ side, theme }: { side: "left" | "right"; theme?: string }) {
  return (
    <svg
      viewBox="0 0 12 12"
      aria-hidden
      className={cn("absolute bottom-0 size-3", side === "left" ? "-left-[11.5px]" : "-right-[11.5px]", theme)}
    >
      <path d={side === "left" ? "M0 12A12 12 0 0 0 12 0V12Z" : "M12 12A12 12 0 0 1 0 0V12Z"} fill="var(--color-black)" />
    </svg>
  );
}

type StillPanelProps = {
  wide: boolean;
  counts: readonly (readonly [SessionState, number])[];
  session: Session;
  kind?: DemoRequest["kind"];
  detail: ReactNode;
  others: readonly Session[];
  /** Class with the colors of a theme. The notch stays black, as in the app. */
  theme?: string;
};

/** A picture of the open panel, built from the same parts as the live one. `inert` takes it out of focus and clicks. */
export function StillPanel({ wide, counts, session, kind, detail, others, theme }: StillPanelProps) {
  return (
    <div
      inert
      className="still -mx-3.5 flex flex-1 items-start justify-center pb-9 max-sm:-mx-2.5 max-sm:pb-7"
    >
      <div className={cn("w-full text-[13px] leading-[18px] text-panel-text", wide ? "max-w-[500px]" : "max-w-[420px]")}>
        <div className="relative mx-auto flex h-[38px] w-[min(70%,293px)] justify-between bg-black">
          <Corner side="left" theme={theme} />
          <Corner side="right" theme={theme} />
          <span className="grid w-[54px] place-items-center">
            <StripAgents sessions={[session, ...others]} className="size-3.5" />
          </span>
          <span className="flex w-[54px] items-center justify-center gap-1.5 text-[11px] font-semibold">
            {counts.map(([state, count]) => (
              <span key={state} className="flex items-center gap-0.5">
                <StatusIcon state={state} />
                {count}
              </span>
            ))}
          </span>
        </div>

        <div className={cn("-mt-[0.5px] rounded-[16px] bg-black p-1.5 text-panel-text", theme)}>
          <SessionCard session={session} kind={kind}>
            {detail}
          </SessionCard>
          {others.map((other) => (
            <SessionCard key={other.id} session={other} />
          ))}
        </div>
      </div>
    </div>
  );
}
