import { Face } from "@/components/landing/face";
import type { Reaction } from "@/config/demo";
import { colors, cues, jumpPoint, features } from "../config";
import { glass } from "../laptop/size";
import { inOut, mix, ramp, useBeat } from "../timing";
import { Cursor } from "./cursor";
import { MenuBar } from "./menu-bar";
import { NotchPanel } from "./notch-panel";
import { Terminal } from "./terminal";

const { bezel } = glass;
const pixel = 13.2;

/** The logo eyes wake up with the lid, look up at the notch, and love the result. */
function Eyes() {
  const beat = useBeat();
  const reaction: Reaction | null = beat >= cues.finalHit ? "heart" : null;
  const look = beat < cues.zoomOut ? ramp(beat, cues.zoomIn - 0.9, 0.4) : 1 - ramp(beat, cues.finalHit - 0.8, 0.3);
  // They leave the screen for the close-up, so that the panel has the stage.
  const away = ramp(beat, cues.zoomIn + 0.9, 1.2, inOut) * (1 - ramp(beat, cues.zoomOut + 0.4, 1.2, inOut));
  const awake = ramp(beat, cues.lidOpen + 1.7, 0.3);
  const blink = Math.abs(beat - (cues.lidOpen + 2.4)) < 0.1 || Math.abs(beat - (cues.finalHit + 2.2)) < 0.1;

  return (
    <svg
      viewBox="340 372 344 188"
      style={{
        position: "absolute",
        left: "50%",
        top: "50%",
        width: 760,
        translate: `-50% calc(-46% - ${Math.round(look * 4) * pixel * 2.2 - away * 700}px)`,
        overflow: "visible",
        ["--blink" as string]: blink ? 0.15 : Math.max(0.1, awake),
      }}
    >
      <Face nose={colors.highlight} reaction={reaction} />
    </svg>
  );
}

const steps = [3, 5, 4, 7, 9, 8, 6, 4, 5, 3, 2, 4, 6, 8, 7, 5, 6, 9, 11, 10];

/** Pixel hills at the bottom of the wallpaper. */
function Hills({ color, shift, scale }: { color: string; shift: number; scale: number }) {
  return (
    <div style={{ position: "absolute", inset: "auto 0 0", display: "flex", alignItems: "flex-end" }}>
      {steps.map((_, i) => (
        <span key={i} style={{ flex: 1, height: steps[(i + shift) % steps.length] * scale, background: color }} />
      ))}
    </div>
  );
}

export function Screen({ wake }: { wake: number }) {
  const beat = useBeat();
  const dim = beat < cues.zoomOut ? 1 : mix(1, 0, ramp(beat, cues.zoomOut, 1, inOut));

  return (
    <div style={{ position: "absolute", inset: 0, borderRadius: glass.corner, background: "#000000", overflow: "hidden" }}>
      <div
        style={{
          position: "absolute",
          inset: `${bezel.top}px ${bezel.side}px ${bezel.bottom}px`,
          borderRadius: "26px 26px 6px 6px",
          overflow: "hidden",
          background: `linear-gradient(#0a66ff, #2b7bff)`,
          filter: wake < 1 ? `brightness(${wake})` : undefined,
        }}
      >
        <Hills color="#2f7fe0" shift={0} scale={22} />
        <Hills color="#1552c4" shift={7} scale={12} />
        <Eyes />

        {beat >= cues.jumpClick && <Terminal opacity={dim} />}
        <MenuBar />
        <NotchPanel />
        {beat >= features[0].from - 1 && beat < cues.jumpClick + 1.5 && <Cursor jumpPoint={jumpPoint} />}
      </div>
    </div>
  );
}
