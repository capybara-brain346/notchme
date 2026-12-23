import { AbsoluteFill } from "remotion";
import { colors, cues } from "./config";
import { Captions } from "./scenes/captions";
import { EndCard } from "./scenes/end-card";
import { LaptopScene } from "./scenes/laptop-scene";
import { Problem } from "./scenes/problem";
import { Simpler } from "./scenes/simpler";
import { Sound } from "./sound";
import { useBeat } from "./timing";

export function Demo() {
  const beat = useBeat();

  return (
    <AbsoluteFill style={{ background: colors.paper, color: colors.ink, overflow: "hidden" }}>
      {beat >= cues.laptopIn && <LaptopScene />}
      {beat >= cues.simpler && beat < cues.lidOpen + 1 && <Simpler />}
      {beat < cues.laptopIn && <Problem />}
      {beat >= cues.overview && beat < cues.endCard && <Captions />}
      {beat >= cues.endCard && <EndCard />}
      <Sound />
    </AbsoluteFill>
  );
}
