import { AbsoluteFill } from "remotion";
import { copy, cues } from "../config";
import { inOut, ramp, useBeat } from "../timing";
import { Headline } from "./headline";

/** The line above the laptop. It goes up when the laptop comes in. */
export function Simpler() {
  const lift = ramp(useBeat(), cues.laptopIn, 1.5, inOut);

  return (
    <AbsoluteFill style={{ alignItems: "center", justifyContent: "center", translate: `0 ${lift * -330}px` }}>
      <Headline text={copy.simpler} from={cues.simpler} to={cues.lidOpen + 0.6} size={150} style={{ scale: 1 - lift * 0.2 }} />
    </AbsoluteFill>
  );
}
