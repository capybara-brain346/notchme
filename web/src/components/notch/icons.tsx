import type { ReactNode } from "react";
import { stateLabels, type SessionState } from "@/config/demo";
import { cn } from "@/lib/utils";

const shapes: Record<SessionState, ReactNode> = {
  needsYou: (
    <>
      <circle cx="12" cy="12" r="11.5" fill="var(--status-needs)" />
      <path d="M12 6.4v6.4" stroke="#000000" strokeWidth="3" />
      <circle cx="12" cy="17.3" r="1.8" fill="#000000" />
    </>
  ),
  working: (
    <>
      <circle cx="12" cy="12" r="9.8" stroke="var(--status-working)" strokeOpacity="0.3" />
      <path d="M12 2.2A9.8 9.8 0 1 1 2.2 12" stroke="var(--status-working)" />
    </>
  ),
  done: (
    <>
      <circle cx="12" cy="12" r="9.8" stroke="var(--status-done)" />
      <path d="m8 12.4 2.8 2.8L16 9.6" stroke="var(--status-done)" />
    </>
  ),
  failed: (
    <>
      <circle cx="12" cy="12" r="9.8" stroke="var(--status-failed)" />
      <path d="m9 9 6 6M15 9l-6 6" stroke="var(--status-failed)" />
    </>
  ),
  stopped: (
    <>
      <circle cx="12" cy="12" r="9.8" stroke="var(--status-stopped)" />
      <rect x="8.6" y="8.6" width="6.8" height="6.8" rx="1" fill="var(--status-stopped)" />
    </>
  ),
};

/**
 * The icon is 1em: set its size with a text size class.
 * The span spins, not the SVG: an animation in an SVG does a layout of the page for each frame.
 */
export function StatusIcon({ state, className }: { state: SessionState; className?: string }) {
  return (
    <span className={cn("block size-[1em] shrink-0", state === "working" && "status-spin", className)}>
      <svg
        viewBox="0 0 24 24"
        fill="none"
        strokeWidth="2.4"
        strokeLinecap="round"
        strokeLinejoin="round"
        role="img"
        aria-label={stateLabels[state]}
        className="size-full"
      >
        {shapes[state]}
      </svg>
    </span>
  );
}

const actionShapes = {
  stop: (
    <>
      <circle cx="12" cy="12" r="10" />
      <rect x="8.5" y="8.5" width="7" height="7" rx="1" fill="currentColor" />
    </>
  ),
  clear: <path d="M5 5l14 14M19 5 5 19" />,
};

export function ActionIcon({ name }: { name: keyof typeof actionShapes }) {
  return (
    <svg
      viewBox="0 0 24 24"
      aria-hidden
      fill="none"
      stroke="currentColor"
      strokeWidth="2.4"
      strokeLinecap="round"
      strokeLinejoin="round"
      className="size-3 shrink-0"
    >
      {actionShapes[name]}
    </svg>
  );
}
