import type { CSSProperties } from "react";
import { into, ramp, useBeat } from "../timing";

type HeadlineProps = {
  text: string;
  /** Beat of the first word, and beat at which the line leaves. */
  from: number;
  to?: number;
  /** Beats between two words. */
  step?: number;
  size: number;
  style?: CSSProperties;
};

/** A line that comes in word by word, each word from behind its own baseline. */
export function Headline({ text, from, to = Infinity, step = 0.25, size, style }: HeadlineProps) {
  const beat = useBeat();
  const leave = to === Infinity ? 0 : ramp(beat, to - 0.5, 0.5, into);

  return (
    <div style={{ fontSize: size, lineHeight: 1.04, fontWeight: 700, letterSpacing: "-0.045em", ...style }}>
      {text.split(" ").map((word, i) => {
        const enter = ramp(beat, from + i * step, 0.9);

        return (
          <span
            key={i}
            style={{ display: "inline-block", overflow: "hidden", padding: "0.06em 0.06em 0.16em", margin: "-0.06em 0.17em -0.16em -0.06em" }}
          >
            <span style={{ display: "inline-block", translate: `0 ${(1 - enter) * 115 - leave * 115}%` }}>{word}</span>
          </span>
        );
      })}
    </div>
  );
}
