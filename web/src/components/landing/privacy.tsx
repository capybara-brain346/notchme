import type { ReactNode } from "react";
import { cn } from "@/lib/utils";
import { PixelLaptop } from "./pixel-laptop";
import { Section } from "./section";

const facts: { title: string; text: string; tint: string; art: ReactNode }[] = [
  {
    title: "No sessions on disk",
    text: "Sessions live in memory only. Quit the app and they are gone.",
    tint: "bg-tint-blue",
    art: (
      <>
        <rect x="26" y="26" width="44" height="44" rx="9" fill="#0b0c0f" />
        <rect x="37" y="37" width="22" height="22" rx="4" fill="#5f9bea" />
        <path
          d="M36 18v8M48 18v8M60 18v8M36 70v8M48 70v8M60 70v8M18 36h8M18 48h8M18 60h8M70 36h8M70 48h8M70 60h8"
          stroke="#0b0c0f"
          strokeWidth="4"
        />
      </>
    ),
  },
  {
    title: "Only you answer",
    text: "A request is answered only by your click on its card, or your shortcut while the card is open.",
    tint: "bg-tint-green",
    art: (
      <>
        <rect x="12" y="24" width="72" height="34" rx="17" fill="#0b7a51" />
        <path d="m30 41 6 6 12-12" stroke="#ffffff" strokeWidth="5" />
        <path d="m56 44 7 32 7-11 13-3Z" fill="#0b0c0f" stroke="#ffffff" strokeWidth="3" strokeLinecap="butt" />
      </>
    ),
  },
  {
    title: "No commands from agents",
    text: "Notchme never runs text from an agent as a command.",
    tint: "bg-tint-yellow",
    art: (
      <>
        <rect x="14" y="20" width="68" height="54" rx="10" fill="#0b0c0f" />
        <path d="m27 37 9 8-9 8" stroke="#ffb224" strokeWidth="5" />
        <path d="M44 55h14" stroke="#ffffff" strokeWidth="5" />
        <circle cx="74" cy="70" r="14" fill="#d9381e" className="stroke-tint-yellow" strokeWidth="4" />
        <path d="M68 70h12" stroke="#ffffff" strokeWidth="4" />
      </>
    ),
  },
  {
    title: "Your settings stay yours",
    text: "Notchme backs up your agent settings first. Uninstall hooks removes only its own entries and puts your Claude Code status line back.",
    tint: "bg-tint-red",
    art: (
      <>
        <rect x="34" y="14" width="42" height="54" rx="7" fill="#ff8f7a" />
        <rect x="20" y="26" width="42" height="56" rx="7" fill="#0b0c0f" />
        <path
          d="M36 40c-5 0-3 7-3 9s-3 3-3 3 3 1 3 3-2 9 3 9M46 40c5 0 3 7 3 9s3 3 3 3-3 1-3 3 2 9-3 9"
          stroke="#ffffff"
          strokeWidth="3.5"
          strokeLinejoin="miter"
        />
      </>
    ),
  },
];

export function Privacy() {
  return (
    <Section id="privacy" title="Your work stays on your Mac.">
      <PixelLaptop>
        <dl className="grid grid-cols-2 gap-px overflow-hidden rounded-[16px] bg-[#d5dbe4] max-md:grid-cols-1">
          {facts.map(({ title, text, tint, art }) => (
            <div key={title} className="flex items-start gap-5 bg-white p-[clamp(18px,2.4vw,28px)] max-md:block max-md:p-4">
              <span
                className={cn(
                  "grid size-19 shrink-0 place-items-center rounded-[18px] max-md:float-left max-md:mr-3 max-md:size-10 max-md:rounded-[10px]",
                  tint,
                )}
              >
                <svg
                  viewBox="0 0 96 96"
                  aria-hidden
                  fill="none"
                  strokeLinecap="round"
                  strokeLinejoin="round"
                  className="size-15 max-md:size-8"
                >
                  {art}
                </svg>
              </span>

              <div className="min-w-0">
                <dt className="text-lg leading-6 font-semibold tracking-[-0.01em] max-md:flex max-md:min-h-10 max-md:items-center max-md:text-base max-md:leading-5">
                  {title}
                </dt>
                <dd className="mt-1.5 text-[15px] leading-[22px] text-pretty wrap-break-word text-muted-foreground max-md:clear-both max-md:mt-2.5">
                  {text}
                </dd>
              </div>
            </div>
          ))}
        </dl>
      </PixelLaptop>
    </Section>
  );
}
