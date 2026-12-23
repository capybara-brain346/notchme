import { AbsoluteFill } from "remotion";
import { AgentTile } from "../agents";
import { colors, copy, cues, pings } from "../config";
import { inOut, into, mix, pop, ramp, useBeat } from "../timing";
import { Headline } from "./headline";

function Ping({ ping, index }: { ping: (typeof pings)[number]; index: number }) {
  const beat = useBeat();
  if (beat < ping.beat) return null;

  const enter = ramp(beat, ping.beat, 0.7, pop);
  const leave = ramp(beat, cues.clear + index * 0.025, 0.7, into);
  const shake = Math.sin(beat * 24 + index) * 1.2 * ramp(beat, 10, 2) * (1 - leave);

  return (
    <div
      style={{
        position: "absolute",
        left: `${mix(ping.x, 50, leave)}%`,
        top: `${mix(ping.y, -4, leave)}%`,
        translate: "-50% -50%",
        rotate: `${ping.turn * (1 - leave) + shake}deg`,
        scale: mix(0.5, 1, enter) * mix(1, 0.08, leave),
        opacity: ramp(beat, ping.beat, 0.15),
        display: "flex",
        alignItems: "center",
        gap: 20,
        width: 560,
        padding: "22px 26px",
        borderRadius: 30,
        background: "#ffffff",
        color: colors.ink,
        boxShadow: "0 24px 60px rgba(0,0,0,0.45), 0 2px 6px rgba(0,0,0,0.25)",
      }}
    >
      <AgentTile agent={ping.agent} size={68} />
      <span style={{ fontSize: 26, lineHeight: 1.25, letterSpacing: "-0.015em", whiteSpace: "nowrap" }}>
        <span style={{ display: "block", fontWeight: 600 }}>{ping.repo}</span>
        <span style={{ display: "block", color: colors.muted }}>{ping.text}</span>
      </span>
    </div>
  );
}

/** Dark opening: the pings pile up on the beat, then all of them go up into the notch. */
export function Problem() {
  const beat = useBeat();
  const iris = ramp(beat, cues.clear + 0.4, 1.3, inOut);

  return (
    <AbsoluteFill
      style={{
        background: colors.night,
        color: "#ffffff",
        maskImage: iris > 0 ? `radial-gradient(circle at 50% 0, transparent ${iris * 1500}px, #000 ${iris * 1500 + 1}px)` : undefined,
      }}
    >
      <AbsoluteFill style={{ alignItems: "center", justifyContent: "center", textAlign: "center" }}>
        {beat < cues.pinged ? (
          <Headline text={copy.tired} from={cues.tired} to={cues.pinged} size={150} style={{ width: 1300 }} />
        ) : (
          <Headline text={copy.pinged} from={cues.pinged} to={cues.clear + 0.5} step={0.5} size={150} style={{ width: 1250 }} />
        )}
      </AbsoluteFill>

      {pings.map((ping, i) => (
        <Ping key={ping.beat} ping={ping} index={i} />
      ))}
    </AbsoluteFill>
  );
}
