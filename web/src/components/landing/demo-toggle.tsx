"use client";

import { demo, useDemo } from "@/components/notch/demo-store";

export function DemoToggle() {
  const { playing } = useDemo();

  return (
    <button
      type="button"
      onClick={demo.play}
      className="inline-flex h-11 cursor-pointer items-center gap-2 rounded-[10px] border bg-[#f1f4f8] px-[18px] text-[15px] leading-5 font-medium hover:opacity-85 active:opacity-70"
    >
      <svg
        viewBox="0 0 24 24"
        aria-hidden
        fill="none"
        stroke="currentColor"
        strokeWidth="2"
        strokeLinecap="round"
        strokeLinejoin="round"
        className="size-3.5 shrink-0"
      >
        <path d={playing ? "M8 4v16M16 4v16" : "M6 4l14 8-14 8z"} />
      </svg>
      {playing ? "Pause the demo" : "Play the notch demo"}
    </button>
  );
}
