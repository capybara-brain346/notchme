/** Laptop size in scene units, and the glass in screen pixels. The model and the screen share these numbers. */
export const body = { width: 3.6, depth: 2.46, base: 0.11, lid: 0.05, corner: 0.13 } as const;

export const glass = {
  width: 1600,
  height: 1080,
  inset: 0.03,
  corner: 46,
  bezel: { top: 22, side: 22, bottom: 40 },
} as const;

export const unitsPerPixel = (body.width - glass.inset * 2) / glass.width;
