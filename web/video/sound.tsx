import { Audio } from "@remotion/media";
import { staticFile } from "remotion";
import { cues, features, pings, videoConfig } from "./config";
import { toFrame } from "./timing";

const { volume } = videoConfig;

const clickBeats = [...features.flatMap((feature) => feature.clicks.map((click) => click.beat)), cues.jumpClick];
const whooshBeats = [cues.clear, cues.zoomIn, cues.zoomOut];

export function Sound() {
  return (
    <>
      <Audio src={staticFile("music.mp3")} volume={volume.music} />

      {pings.map(({ beat }, i) => (
        <Audio key={beat} src={staticFile("ping.mp3")} from={toFrame(beat)} volume={i < 4 ? volume.firstPings : volume.pings} />
      ))}

      {clickBeats.map((beat) => (
        <Audio key={beat} src={staticFile("click.mp3")} from={toFrame(beat)} volume={volume.click} />
      ))}

      {whooshBeats.map((beat) => (
        <Audio key={beat} src={staticFile("whoosh.mp3")} from={toFrame(beat)} volume={volume.whoosh} />
      ))}
    </>
  );
}
