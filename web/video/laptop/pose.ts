import { Matrix4, PerspectiveCamera, Quaternion, Vector3 } from "three";
import { cues, videoConfig } from "../config";
import { inOut, mix, out, ramp } from "../timing";
import { body, glass, unitsPerPixel } from "./size";

const openAngle = 1.86;
const fov = 28;

/** Screen point at the frame center, and frame pixels per screen pixel, while the camera is at the notch. */
const closeUp = { u: 625, v: 268, scale: 1.98, drift: 0.05 };

type Shot = { target: Vector3; turn: Quaternion; distance: number };

function shot(from: [number, number, number], target: [number, number, number]): Shot {
  const eye = new Vector3(...from);
  const at = new Vector3(...target);
  const turn = new Quaternion().setFromRotationMatrix(new Matrix4().lookAt(eye, at, new Vector3(0, 1, 0)));

  return { target: at, turn, distance: eye.distanceTo(at) };
}

function blend(a: Shot, b: Shot, t: number): Shot {
  return {
    target: a.target.clone().lerp(b.target, t),
    turn: a.turn.clone().slerp(b.turn, t),
    // Equal ratios, so the zoom looks even.
    distance: a.distance * (b.distance / a.distance) ** t,
  };
}

export function lidAngle(beat: number) {
  return openAngle * ramp(beat, cues.lidOpen, 2.6, inOut);
}

function bodyMatrix(beat: number) {
  const rise = ramp(beat, cues.laptopIn, 2.4, out);

  return new Matrix4().makeRotationY(mix(-0.9, 0, ramp(beat, cues.laptopIn, 4.2, inOut))).setPosition(0, mix(-3.4, 0, rise), 0);
}

/** Lid space: the hinge is at the origin, the glass looks down, the free edge is at +z. */
function lidMatrix(beat: number) {
  const hinge = new Matrix4().makeTranslation(0, body.base + 0.012, -body.depth / 2);

  return bodyMatrix(beat).multiply(hinge).multiply(new Matrix4().makeRotationX(-lidAngle(beat)));
}

/** Matrix from glass pixels (origin at the top left, y down) to the scene. */
function glassMatrix(beat: number) {
  const px = unitsPerPixel;
  const top = body.depth - glass.inset;

  return lidMatrix(beat).multiply(
    new Matrix4().set(px, 0, 0, (-glass.width / 2) * px, 0, 0, -1, -0.002, 0, -px, 0, top, 0, 0, 0, 1),
  );
}

function closeUpShot(beat: number): Shot {
  const matrix = glassMatrix(beat);
  const point = (u: number, v: number) => new Vector3(u, v, 0).applyMatrix4(matrix);
  const target = point(closeUp.u, closeUp.v);
  const right = point(closeUp.u + 1, closeUp.v).sub(target).normalize();
  const up = point(closeUp.u, closeUp.v - 1).sub(target).normalize();
  const turn = new Quaternion().setFromRotationMatrix(new Matrix4().makeBasis(right, up, right.clone().cross(up)));

  const scale = closeUp.scale * (1 + closeUp.drift * ramp(beat, cues.zoomIn, cues.zoomOut - cues.zoomIn, (t) => t));
  const distance = videoConfig.height / (2 * Math.tan((fov * Math.PI) / 360) * (scale / unitsPerPixel));

  return { target, turn, distance };
}

const wide = shot([0, 2.9, 7.6], [0, 0.98, 0]);
const last = shot([-2.5, 2.4, 9.2], [-1.7, 0.95, 0]);

function cameraShot(beat: number) {
  if (beat < cues.zoomOut) return blend(wide, closeUpShot(beat), ramp(beat, cues.zoomIn, 2.8, inOut));

  return blend(closeUpShot(cues.zoomOut), last, ramp(beat, cues.zoomOut, 2.6, inOut));
}

function cameraAt(beat: number) {
  const { target, turn, distance } = cameraShot(beat);
  const camera = new PerspectiveCamera(fov, videoConfig.width / videoConfig.height, 0.05, 60);

  camera.quaternion.copy(turn);
  camera.position.copy(new Vector3(0, 0, distance).applyQuaternion(turn).add(target));
  camera.updateMatrixWorld();

  return camera;
}

/** CSS matrix that puts a `width` x `height` box on four frame points: top left, top right, bottom right, bottom left. */
function cornerPin(width: number, height: number, [p0, p1, p2, p3]: Vector3[]) {
  const [dx1, dy1] = [p1.x - p2.x, p1.y - p2.y];
  const [dx2, dy2] = [p3.x - p2.x, p3.y - p2.y];
  const [sx, sy] = [p0.x - p1.x + p2.x - p3.x, p0.y - p1.y + p2.y - p3.y];
  const den = dx1 * dy2 - dx2 * dy1;
  const g = (sx * dy2 - dx2 * sy) / den;
  const h = (dx1 * sy - sx * dy1) / den;

  const x = [p1.x - p0.x + g * p1.x, p1.y - p0.y + g * p1.y, 0, g].map((value) => value / width);
  const y = [p3.x - p0.x + h * p3.x, p3.y - p0.y + h * p3.y, 0, h].map((value) => value / height);

  return `matrix3d(${[...x, ...y, 0, 0, 1, 0, p0.x, p0.y, 0, 1].join(",")})`;
}

/** Everything that moves in the laptop scene, for one time. `glassScale` is the size of the screen element per glass pixel. */
export function poseAt(beat: number, glassScale: number) {
  const camera = cameraAt(beat);
  const matrix = glassMatrix(beat);
  const { width, height } = glass;

  const corners = [[0, 0], [width, 0], [width, height], [0, height]].map(([u, v]) => {
    const point = new Vector3(u, v, 0).applyMatrix4(matrix).project(camera);
    return new Vector3(((point.x + 1) / 2) * videoConfig.width, ((1 - point.y) / 2) * videoConfig.height, 0);
  });

  const [a, b, , d] = corners;
  const facesCamera = (b.x - a.x) * (d.y - a.y) - (b.y - a.y) * (d.x - a.x) > 0;

  return {
    camera,
    body: bodyMatrix(beat),
    lid: lidMatrix(beat),
    screen: facesCamera ? cornerPin(width * glassScale, height * glassScale, corners) : null,
  };
}
