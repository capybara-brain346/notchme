"use client";

import { StripAgents } from "@/components/notch/agent-icon";
import { useDemo } from "@/components/notch/demo-store";
import { StatusIcon } from "@/components/notch/icons";
import { stateLabels } from "@/config/demo";

const applePath =
  "M11.932 6.908c.95 0 2.727-1.291 4.595-1.1.782.032 2.976.316 4.388 2.38-.113.069-2.622 1.528-2.593 4.565.034 3.617 3.166 4.828 3.221 4.85-.029.086-.506 1.723-1.658 3.416-1.002 1.463-2.039 2.919-3.675 2.95-1.606.03-2.125-.955-3.96-.955s-2.409.923-3.931.984c-1.581.06-2.78-1.58-3.79-3.037-2.065-2.98-3.64-8.422-1.527-12.087 1.051-1.824 2.93-2.98 4.969-3.009 1.549-.032 3.011 1.043 3.96 1.043zM16.552 0c.153 1.407-.411 2.817-1.251 3.833-.837 1.013-2.214 1.804-3.555 1.7-.185-1.378.495-2.814 1.27-3.712C13.883.805 15.346.05 16.553 0z";

const side =
  "flex min-w-0 items-center overflow-hidden text-[13px] leading-5 whitespace-nowrap";

function SystemIcons() {
  return (
    <>
      <svg viewBox="0 0 28 14" fill="none" className="h-[13px] w-[26px] shrink-0">
        <rect x="0.7" y="0.7" width="23.6" height="12.6" rx="3.8" stroke="currentColor" strokeOpacity="0.5" strokeWidth="1.2" />
        <rect x="2.5" y="2.5" width="16" height="9" rx="2.2" fill="currentColor" />
        <path d="M26 4.8v4.4c1-.4 1.6-1.2 1.6-2.2S27 5.2 26 4.8Z" fill="currentColor" fillOpacity="0.5" />
      </svg>
      <svg
        viewBox="0 0 20 15"
        fill="none"
        stroke="currentColor"
        strokeWidth="2.2"
        className="h-3.5 w-[18px] shrink-0 max-md:hidden"
      >
        <path d="M1.5 5.3a12 12 0 0 1 17 0M4.7 8.7a7.5 7.5 0 0 1 10.6 0" />
        <path d="M10 14.5 7.4 11.7a3.7 3.7 0 0 1 5.2 0Z" fill="currentColor" stroke="none" />
      </svg>
      <svg
        viewBox="0 0 16 16"
        fill="none"
        stroke="currentColor"
        strokeWidth="1.5"
        className="size-[15px] shrink-0 max-md:hidden"
      >
        <rect x="1" y="1.5" width="14" height="5.5" rx="2.75" />
        <rect x="1" y="9" width="14" height="5.5" rx="2.75" fill="currentColor" />
        <circle cx="3.75" cy="4.25" r="1.7" fill="currentColor" stroke="none" />
        <circle cx="12.25" cy="11.75" r="1.7" className="fill-tint-blue" stroke="none" />
      </svg>
    </>
  );
}

/** A Mac menu bar with the live session counts in its notch. */
export function MacMenuBar() {
  const { sessions, counts } = useDemo();

  return (
    <div className="grid grid-cols-[minmax(0,1fr)_auto_minmax(0,1fr)] items-center border-b bg-tint-blue pb-3.5">
      <div aria-hidden className={`${side} gap-3.5 pl-[clamp(12px,1.4vw,18px)]`}>
        <svg viewBox="0 0 24 24" fill="currentColor" className="size-4 shrink-0">
          <path d={applePath} />
        </svg>
        <span className="font-bold max-md:hidden">Terminal</span>
        <span className="max-md:hidden">Shell</span>
        <span className="max-[1152px]:hidden">Edit</span>
      </div>

      <div className="flex items-center gap-[clamp(14px,1.5vw,18px)] rounded-b-[18px] border border-t-0 bg-black px-[clamp(16px,1.6vw,20px)] pt-[11px] pb-[13px] text-white max-sm:gap-1.5 max-sm:px-2.5">
        <StripAgents sessions={sessions} className="size-5 max-sm:size-3.5" />
        {counts.map(({ state, count }) => (
          <div key={state} className="flex items-center gap-2">
            <span className="flex items-center gap-[7px] text-[17px] font-semibold max-sm:text-[13px]">
              <StatusIcon state={state} className="text-[22px] max-sm:text-[16px]" />
              {count}
            </span>
            <span className="text-sm leading-6 whitespace-nowrap text-[#b9bbbc] max-lg:hidden">{stateLabels[state]}</span>
          </div>
        ))}
      </div>

      <div aria-hidden className={`${side} justify-end gap-3 pr-[clamp(12px,1.4vw,18px)]`}>
        <SystemIcons />
        <span className="max-md:hidden">
          <span className="max-[1152px]:hidden">Wed </span>9:41 AM
        </span>
      </div>
    </div>
  );
}
