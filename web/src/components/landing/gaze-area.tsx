"use client";

import type { MouseEvent, ReactNode } from "react";
import { demoConfig } from "@/config/demo";

const { gazeSteps, gazePixel, gazeReach } = demoConfig;

/** Moves the eyes of each logo in whole logo pixels, each from its own position. */
function look(event: MouseEvent<HTMLElement>) {
  event.currentTarget.querySelectorAll<SVGGElement>(".gaze").forEach((face) => {
    const box = face.ownerSVGElement?.getBoundingClientRect();
    if (!box) return;

    const x = event.clientX - box.left - box.width / 2;
    const y = event.clientY - box.top - box.height / 2;
    const reach = Math.max(Math.hypot(x, y), gazeReach);

    face.style.setProperty("--x", `${Math.round((x / reach) * gazeSteps) * gazePixel}px`);
    face.style.setProperty("--y", `${Math.round((y / reach) * gazeSteps) * gazePixel}px`);
  });
}

export function GazeArea({ children }: { children: ReactNode }) {
  return (
    <div id="top" onMouseMove={look}>
      {children}
    </div>
  );
}
