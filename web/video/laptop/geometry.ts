import { ExtrudeGeometry, Matrix4, Shape, Vector3 } from "three";
import { body } from "./size";

export function roundedRect(width: number, height: number, radius: number) {
  const [x, y] = [width / 2, height / 2];
  const shape = new Shape();

  shape.moveTo(-x + radius, -y);
  shape.lineTo(x - radius, -y).quadraticCurveTo(x, -y, x, -y + radius);
  shape.lineTo(x, y - radius).quadraticCurveTo(x, y, x - radius, y);
  shape.lineTo(-x + radius, y).quadraticCurveTo(-x, y, -x, y - radius);
  shape.lineTo(-x, -y + radius).quadraticCurveTo(-x, -y, -x + radius, -y);

  return shape;
}

/** A flat box with round corners and soft edges. Its bottom is at y = 0. */
export function slab(width: number, depth: number, height: number, radius: number, bevel: number) {
  const geometry = new ExtrudeGeometry(roundedRect(width - bevel * 2, depth - bevel * 2, radius), {
    depth: height - bevel * 2,
    bevelThickness: bevel,
    bevelSize: bevel,
    bevelSegments: 5,
    curveSegments: 16,
  });

  return geometry.rotateX(-Math.PI / 2).translate(0, bevel, 0);
}

const gap = 0.032;
const pitch = 0.2;
export const keySize = pitch - gap;

/** Width of each key in units of one key, row by row from the back. Each row is 14.5 units wide. */
const rows = [
  [1.5, ...Array<number>(13).fill(1)],
  [...Array<number>(13).fill(1), 1.5],
  [1.5, ...Array<number>(13).fill(1)],
  [1.8, ...Array<number>(11).fill(1), 1.7],
  [2.3, ...Array<number>(10).fill(1), 2.2],
  [1, 1, 1, 1.25, 5, 1.25, 1, 1, 1, 1],
];

export const keyboard = { width: 14.5 * pitch + gap, depth: rows.length * pitch + gap, z: -0.4 } as const;

export const keyMatrices = rows.flatMap((row, r) => {
  let left = -7.25;

  return row.map((units) => {
    const x = (left + units / 2) * pitch;
    const z = keyboard.z + (r - (rows.length - 1) / 2) * pitch;
    left += units;

    return new Matrix4()
      .makeTranslation(x, body.base - 0.004, z)
      .scale(new Vector3((units * pitch - gap) / keySize, 1, 1));
  });
});
