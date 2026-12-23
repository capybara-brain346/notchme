import { cues } from "../config";
import { mix, pop, ramp, useBeat } from "../timing";

const lines = [
  { text: "~/web $ codex", color: "#62c073" },
  { text: "", color: "#ededed" },
  { text: "⏺ Rebuild the settings page", color: "#ededed" },
  { text: "  Edit: page.tsx", color: "#a1a1a1" },
  { text: "  3 / 5 tasks", color: "#52a8ff" },
];

/** The terminal that Jump brings to the front. */
export function Terminal({ opacity }: { opacity: number }) {
  const beat = useBeat();
  const enter = ramp(beat, cues.jumpClick + 0.65, 0.8, pop);

  return (
    <div
      style={{
        position: "absolute",
        left: 528,
        top: 96,
        width: 500,
        height: 290,
        borderRadius: 14,
        overflow: "hidden",
        background: "#101114",
        border: "1px solid #3a3b40",
        boxShadow: "0 30px 80px rgba(4,20,60,0.5)",
        opacity: opacity * ramp(beat, cues.jumpClick + 0.65, 0.3),
        scale: mix(0.8, 1, enter),
      }}
    >
      <div style={{ height: 34, display: "flex", alignItems: "center", gap: 8, padding: "0 14px", background: "#1d1e22" }}>
        {["#ff5f57", "#febc2e", "#28c840"].map((color) => (
          <span key={color} style={{ width: 11, height: 11, borderRadius: "50%", background: color }} />
        ))}
      </div>
      <div style={{ padding: "16px 20px", fontFamily: "Geist Mono", fontSize: 19, lineHeight: "32px", whiteSpace: "pre" }}>
        {lines.map(({ text, color }, i) => (
          <div key={i} style={{ height: 32, color, opacity: beat >= cues.jumpClick + 1.1 + i * 0.12 ? 1 : 0 }}>
            {text}
          </div>
        ))}
      </div>
    </div>
  );
}
