import { copy, cues, features } from "../config";
import { useBeat } from "../timing";
import { Headline } from "./headline";

const captions = [
  { text: copy.overview, from: cues.overview, to: features[0].from },
  ...features.map(({ caption, from }, i) => ({ text: caption, from, to: features[i + 1]?.from ?? cues.stop })),
  { text: copy.stop, from: cues.stop, to: cues.zoomOut + 0.4 },
];

export function Captions() {
  const beat = useBeat();
  const caption = captions.find(({ from, to }) => beat >= from && beat < to);
  if (!caption) return null;

  return (
    <div style={{ position: "absolute", left: 96, top: 0, height: "100%", width: 660, display: "flex", alignItems: "center", color: "#ffffff" }}>
      <Headline key={caption.text} {...caption} size={112} />
    </div>
  );
}
