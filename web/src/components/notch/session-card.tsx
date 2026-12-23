import type { ReactNode } from "react";
import { kindLabels, stateLabels, type DemoRequest, type Session } from "@/config/demo";
import { cn } from "@/lib/utils";
import { AgentIcon } from "./agent-icon";
import { StatusIcon } from "./icons";

type SessionCardProps = {
  session: Session;
  /** Mark of the agent. The default is the mark of the session's agent. */
  icon?: ReactNode;
  /** Kind of the request that waits in this session. */
  kind?: DemoRequest["kind"];
  onPick?: () => void;
  /** Detail of the selected session. */
  children?: ReactNode;
};

/** One session of the panel: its row, and its detail when it is selected. */
export function SessionCard({ session, icon = <AgentIcon agent={session.agent} className="size-3.5" />, kind, onPick, children }: SessionCardProps) {
  const { title, repo, state, doing, age } = session;

  return (
    <div
      className={cn(
        "rounded-[10px] border",
        children ? "border-panel-border bg-panel-raised" : "border-transparent",
      )}
    >
      <button
        type="button"
        title={title}
        aria-label={`${title}, ${stateLabels[state]}`}
        aria-expanded={Boolean(children)}
        onClick={onPick}
        className="flex h-10 w-full cursor-pointer items-center gap-2 rounded-[9px] px-[11px] text-left hover:bg-panel-active"
      >
        {icon}
        <span className="ml-0.5 min-w-0 truncate font-medium">{title}</span>
        <span className="w-7 flex-[1_0_28px] truncate text-panel-secondary">{repo}</span>

        {kind && (
          <span className="h-5 shrink-0 rounded-[6px] border border-panel-outline px-[7px] text-[11px] leading-[18px] font-medium">
            {kindLabels[kind]}
          </span>
        )}

        {state === "working" && (
          <span className="max-w-[130px] min-w-0 flex-[0_9999_auto] truncate font-mono text-[12px] text-panel-secondary max-sm:hidden in-[.still]:max-lg:hidden">
            {doing}
          </span>
        )}

        <span className="min-w-12 shrink-0 text-right whitespace-nowrap text-[12px] text-panel-secondary tabular-nums">{age}</span>
        <StatusIcon state={state} className="text-[14px]" />
      </button>

      {children && <div className="flex flex-col gap-2.5 px-[11px] pt-1 pb-[11px]">{children}</div>}
    </div>
  );
}
