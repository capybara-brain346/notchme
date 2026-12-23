"use client";

import { useEffect, useRef, useState } from "react";
import { useDemo } from "@/components/notch/demo-store";
import { boopConfig, type Reaction } from "@/config/demo";
import { cn } from "@/lib/utils";
import { Face } from "./face";

const laptopPath =
  "M319 308H705V327H319ZM309 318H329V337H309ZM695 318H715V337H695ZM300 327H319V590H300ZM705 327H724V590H705ZM300 571H329V590H300ZM695 571H724V590H695ZM309 582H715V600H309ZM476 327H548V337H476ZM293 609H731V619H293ZM284 619H303V629H284ZM721 619H740V629H721ZM276 629H293V639H276ZM731 629H749V639H731ZM267 639H285V649H267ZM739 639H757V649H739ZM258 649H276V659H258ZM748 649H766V659H748ZM250 659H267V669H250ZM757 659H774V669H757ZM241 669H259V697H241ZM765 669H783V697H765ZM432 649H592V658H432ZM423 658H436V669H423ZM588 658H601V669H588ZM414 669H424V680H414ZM600 669H610V680H600ZM241 680H783V690H241ZM250 695H774V706H250ZM258 706H765V714H258Z";

const calmNose = "var(--highlight)";

/** Each click shows the next reaction. The normal eyes come back after a short time. */
function useBoop() {
  const [boops, setBoops] = useState(0);
  const [reaction, setReaction] = useState<Reaction | null>(null);
  const timer = useRef<ReturnType<typeof setTimeout>>(undefined);

  useEffect(() => () => clearTimeout(timer.current), []);

  function boop() {
    const next = boopConfig.reactions[boops % boopConfig.reactions.length];
    setBoops(boops + 1);
    setReaction(next);

    clearTimeout(timer.current);
    timer.current = setTimeout(() => setReaction(null), boopConfig.hold[next]);
  }

  return { boops, reaction, boop };
}

/** The nose turns amber while a request is open in the panel. */
function useNose() {
  const { request, held } = useDemo();

  return request && held ? "var(--status-needs)" : calmNose;
}

/** App icon: a white pixel laptop on a blue tile. */
export function LogoMark({ className }: { className?: string }) {
  return (
    <svg viewBox="212 212 600 600" aria-hidden className={cn("shrink-0", className)}>
      <rect x="212" y="212" width="600" height="600" rx="136" className="fill-brand" />
      <path d={laptopPath} fill="#ffffff" />
      <Face nose={calmNose} />
    </svg>
  );
}

export function HeroLogo() {
  const { boop, ...face } = useBoop();
  const nose = useNose();

  return (
    <div className="relative w-full max-w-[480px]">
      <svg
        viewBox="192 256 640 510"
        role="img"
        aria-label="The Notchme logo: a pixel laptop with a notch and two eyes that follow your pointer"
        className="h-auto w-full rounded-[28px] bg-brand"
      >
        <path d={laptopPath} fill="#ffffff" />
        <Face nose={nose} {...face} />
      </svg>

      {/* Covers the eyes at each point of their movement. */}
      <button
        type="button"
        aria-label="Boop the eyes"
        onClick={boop}
        className="absolute top-[23%] left-[24%] h-[37%] w-[52%] cursor-pointer rounded-[16px]"
      />
    </div>
  );
}

/** Only the eyes, for the screen of the big laptop in the privacy section. */
export function LogoEyes({ className }: { className?: string }) {
  const { boop, ...face } = useBoop();
  const nose = useNose();

  return (
    <button
      type="button"
      aria-label="Boop the eyes"
      onClick={boop}
      className={cn("block cursor-pointer rounded-[16px]", className)}
    >
      <svg viewBox="340 372 344 188" aria-hidden className="h-auto w-full overflow-visible">
        <Face nose={nose} {...face} />
      </svg>
    </button>
  );
}
