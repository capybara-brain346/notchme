import { ThreeCanvas } from "@remotion/three";
import { useMemo } from "react";
import { AbsoluteFill } from "remotion";
import { colors, cues, videoConfig } from "../config";
import { LaptopModel } from "../laptop/model";
import { poseAt } from "../laptop/pose";
import { glass } from "../laptop/size";
import { ramp, useBeat } from "../timing";
import { Screen } from "./screen";

/** The screen is laid out larger than its glass pixels, so the close-up stays sharp. */
const glassScale = 2;

const { width, height } = videoConfig;

export function LaptopScene() {
  const beat = useBeat();
  const pose = useMemo(() => poseAt(beat, glassScale), [beat]);
  const wake = ramp(beat, cues.lidOpen + 0.9, 1);

  return (
    <AbsoluteFill>
      <AbsoluteFill
        style={{
          background: `radial-gradient(circle at 50% 60%, ${colors.highlight}, #dce8f9 38%, ${colors.paper} 72%)`,
          opacity: ramp(beat, cues.laptopIn, 2),
        }}
      />

      <ThreeCanvas width={width} height={height} camera={{ fov: pose.camera.fov }} gl={{ antialias: true }} dpr={2}>
        <LaptopModel camera={pose.camera} body={pose.body} lid={pose.lid} glow={wake} />
      </ThreeCanvas>

      {pose.screen && (
        <div
          style={{
            position: "absolute",
            left: 0,
            top: 0,
            width: glass.width * glassScale,
            height: glass.height * glassScale,
            transformOrigin: "0 0",
            transform: pose.screen,
          }}
        >
          <div style={{ width: glass.width, height: glass.height, zoom: glassScale }}>
            <Screen wake={wake} />
          </div>
        </div>
      )}
    </AbsoluteFill>
  );
}
