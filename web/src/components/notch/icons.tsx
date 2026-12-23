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
      <path className="status-spin" d="M12 2.2A9.8 9.8 0 1 1 2.2 12" stroke="var(--status-working)" />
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

/** The icon is 1em: set its size with a text size class. */
export function StatusIcon({ state, className }: { state: SessionState; className?: string }) {
  return (
    <svg
      viewBox="0 0 24 24"
      fill="none"
      strokeWidth="2.4"
      strokeLinecap="round"
      strokeLinejoin="round"
      role="img"
      aria-label={stateLabels[state]}
      className={cn("size-[1em] shrink-0", className)}
    >
      {shapes[state]}
    </svg>
  );
}

const actionShapes = {
  jump: (
    <>
      <rect x="3" y="3" width="18" height="18" rx="4" />
      <path d="M9 8.5h6.5V15M15 9l-6.5 6.5" />
    </>
  ),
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
