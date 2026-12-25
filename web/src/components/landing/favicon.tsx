"use client";

import { useEffect } from "react";
import { boopConfig } from "@/config/demo";

/** Data URLs, so a frame change does not send a request. */
async function loadFrame(src: string) {
  const response = await fetch(src);
  if (!response.ok) throw new Error(`No favicon frame at ${src}`);

  return `data:image/svg+xml,${encodeURIComponent(await response.text())}`;
}

/** Cycles the favicon through the normal eyes and each reaction in `public/favicon/`. */
export function AnimatedFavicon() {
  useEffect(() => {
    const link = document.querySelector<HTMLLinkElement>('link[rel="icon"][type="image/svg+xml"]');
    if (!link || matchMedia("(prefers-reduced-motion: reduce)").matches) return;

    const still = link.href;
    const sources = [still, ...boopConfig.reactions.map((reaction) => `/favicon/${reaction}.svg`)];
    let stopped = false;
    let timer: ReturnType<typeof setInterval> | undefined;

    Promise.all(sources.map(loadFrame))
      .then((frames) => {
        if (stopped) return;

        let frame = 0;
        timer = setInterval(() => {
          frame = (frame + 1) % frames.length;
          link.href = frames[frame];
        }, boopConfig.faviconInterval);
      })
      .catch(() => {
        // The still favicon stays.
      });

    return () => {
      stopped = true;
      clearInterval(timer);
      link.href = still;
    };
  }, []);

  return null;
}
