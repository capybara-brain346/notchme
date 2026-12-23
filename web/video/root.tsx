import { loadFont } from "@remotion/fonts";
import { Composition, staticFile } from "remotion";
import { videoConfig } from "./config";
import { Demo } from "./demo";
import { toFrame } from "./timing";
import "./style.css";

loadFont({ family: "Geist", url: staticFile("geist-latin.woff2"), weight: "100 900" });
loadFont({ family: "Geist Mono", url: staticFile("geist-mono-latin.woff2"), weight: "100 900" });

export function Root() {
  const { id, width, height, fps, beats } = videoConfig;

  return <Composition id={id} component={Demo} width={width} height={height} fps={fps} durationInFrames={toFrame(beats)} />;
}
