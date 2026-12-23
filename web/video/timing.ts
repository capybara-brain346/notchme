import { Easing, interpolate, useCurrentFrame } from "remotion";
import { videoConfig } from "./config";

export const framesPerBeat = (videoConfig.fps * 60) / videoConfig.bpm;

export const toFrame = (beat: number) => Math.round(beat * framesPerBeat);

/** The current time in beats. */
export const useBeat = () => useCurrentFrame() / framesPerBeat;

export const out = Easing.bezier(0.16, 1, 0.3, 1);
export const inOut = Easing.bezier(0.7, 0, 0.2, 1);
export const into = Easing.bezier(0.6, 0, 0.9, 0.3);
export const pop = Easing.bezier(0.2, 1.5, 0.4, 1);

/** 0 before `start`, 1 after `start + length`. */
export function ramp(beat: number, start: number, length: number, easing: (t: number) => number = out) {
  return interpolate(beat, [start, start + length], [0, 1], {
    easing,
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });
}

export const mix = (a: number, b: number, t: number) => a + (b - a) * t;
