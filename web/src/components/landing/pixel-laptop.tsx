import type { ReactNode } from "react";
import { LogoEyes } from "./logo";

/** Every size of the big logo laptop is a multiple of `--c`, one logo pixel. */
const c = (n: number) => `calc(var(--c) * ${n})`;
const end = (n: number) => `calc(100% - ${c(n)})`;

const polygon = (points: [string, string][]) => `polygon(${points.map((p) => p.join(" ")).join(", ")})`;

const lidShape = polygon([
  [c(2), "0"], [end(2), "0"], [end(2), c(1)], [end(1), c(1)], [end(1), c(2)], ["100%", c(2)],
  ["100%", end(1)], [end(1), end(1)], [end(1), "100%"], [c(1), "100%"], [c(1), end(1)], ["0", end(1)],
  ["0", c(2)], [c(1), c(2)], [c(1), c(1)], [c(2), c(1)],
]);

const screenShape = polygon([
  [c(1), "0"], [end(1), "0"], [end(1), c(1)], ["100%", c(1)], ["100%", end(1)], [end(1), end(1)],
  [end(1), "100%"], [c(1), "100%"], [c(1), end(1)], ["0", end(1)], ["0", c(1)], [c(1), c(1)],
]);

const sides = { border: "solid #ffffff", borderWidth: `0 ${c(2)}` };

function Keyboard() {
  return (
    <div aria-hidden className="mt-(--c)">
      <div className="h-(--c) bg-white" style={{ margin: `0 ${c(6)}` }} />
      {[5, 4, 3, 2, 1, 0].map((step) => (
        <div key={step} className="h-(--c)" style={{ margin: `0 ${c(step)}`, ...sides }} />
      ))}

      <div className="relative h-(--c) bg-white">
        <svg
          viewBox="414 649 196 31"
          preserveAspectRatio="xMidYMax meet"
          className="absolute bottom-full left-1/2 -translate-x-1/2"
          style={{ width: c(21), height: c(3.32) }}
        >
          <path
            d="M432 649H592V658H432ZM423 658H436V669H423ZM588 658H601V669H588ZM414 669H424V680H414ZM600 669H610V680H600Z"
            fill="#ffffff"
          />
        </svg>
      </div>

      <div style={{ height: c(0.6), ...sides }} />
      <div className="mx-(--c) h-(--c) bg-white" />
      <div className="h-(--c) bg-white" style={{ margin: `0 ${c(2)}` }} />
    </div>
  );
}

/** The laptop of the logo, big enough to hold content on its screen. */
export function PixelLaptop({ children }: { children: ReactNode }) {
  return (
    <div className="mt-12 rounded-[28px] bg-brand px-[clamp(10px,3vw,36px)] py-[clamp(24px,4.4vw,56px)] [--c:round(clamp(4px,0.8vw,10px),1px)]">
      <div className="bg-white" style={{ margin: `0 ${c(6)}`, padding: c(2), clipPath: lidShape }}>
        <div
          className="relative bg-brand px-[clamp(14px,2.4vw,30px)] pt-[clamp(28px,4vw,48px)] pb-[clamp(24px,3vw,36px)]"
          style={{ clipPath: screenShape }}
        >
          <div aria-hidden className="absolute top-0 left-1/2 h-(--c) -translate-x-1/2 bg-white" style={{ width: c(14) }} />
          <LogoEyes className="mx-auto mb-[clamp(12px,2vw,24px)] w-[clamp(190px,26vw,330px)]" />
          {children}
        </div>
      </div>

      <Keyboard />
    </div>
  );
}
