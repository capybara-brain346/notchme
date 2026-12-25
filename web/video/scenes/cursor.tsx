import { cues, features } from "../config";
import { inOut, mix, ramp, useBeat } from "../timing";

/** The pointer goes from click to click. It arrives shortly before each click. */
export function Cursor({ stopPoint }: { stopPoint: { x: number; y: number } }) {
  const beat = useBeat();
  const clicks = [...features.flatMap((feature) => feature.clicks), { beat: cues.stopClick, ...stopPoint }];

  const point = clicks.reduce(
    (from, click) => {
      const t = ramp(beat, click.beat - 1.2, 1.05, inOut);
      return { x: mix(from.x, click.x, t), y: mix(from.y, click.y, t) };
    },
    { x: 1000, y: 430 },
  );

  const click = clicks.find((item) => beat >= item.beat && beat < item.beat + 0.8);
  const ring = click ? ramp(beat, click.beat, 0.8) : 0;

  return (
    <div style={{ position: "absolute", left: point.x, top: point.y, opacity: ramp(beat, features[0].from, 0.5) * (1 - ramp(beat, cues.stopClick + 0.8, 0.5)) }}>
      {click && (
        <span
          style={{ position: "absolute", left: -26, top: -26, width: 52, height: 52, borderRadius: "50%", border: "3px solid #52a8ff", scale: mix(0.2, 1, ring), opacity: 1 - ring }}
        />
      )}
      <svg viewBox="0 0 20 28" width={20} height={28} style={{ position: "absolute", left: -2, top: -2, transformOrigin: "0 0", scale: click && beat < click.beat + 0.2 ? 0.86 : 1, filter: "drop-shadow(0 2px 3px rgba(0,0,0,0.4))" }}>
        <path d="M2 2v19.2l4.6-4.3 3 7 3.6-1.6-3-6.8h6.3Z" fill="#000000" stroke="#ffffff" strokeWidth="1.6" strokeLinejoin="round" />
      </svg>
    </div>
  );
}
