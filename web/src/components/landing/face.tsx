import type { Reaction } from "@/config/demo";

const eyesPath =
  "M414.2 433.0h39.6v13.2h-39.6ZM401.0 446.2h26.4v13.2h-26.4ZM453.8 446.2h13.2v13.2h-13.2ZM401.0 459.4h13.2v13.2h-13.2ZM453.8 459.4h13.2v13.2h-13.2ZM401.0 472.6h13.2v13.2h-13.2ZM440.6 472.6h26.4v13.2h-26.4ZM414.2 485.8h39.6v13.2h-39.6ZM570.2 433.0h39.6v13.2h-39.6ZM557.0 446.2h26.4v13.2h-26.4ZM609.8 446.2h13.2v13.2h-13.2ZM557.0 459.4h13.2v13.2h-13.2ZM609.8 459.4h13.2v13.2h-13.2ZM557.0 472.6h13.2v13.2h-13.2ZM596.6 472.6h26.4v13.2h-26.4ZM570.2 485.8h39.6v13.2h-39.6Z";

/** Size of one logo pixel in the logo drawing. The small parts use half pixels. */
const cell = 13.2;
const half = cell / 2;

/** Turns rows of `X` into one path. The small overlap hides hairlines between the rows. */
function pixels(rows: string[], x: number, y: number, size: number) {
  return rows
    .flatMap((row, r) =>
      [...row.matchAll(/X+/g)].map(
        ({ 0: run, index }) => `M${x + index * size} ${y + r * size}h${run.length * size}v${size + 0.3}h${-run.length * size}Z`,
      ),
    )
    .join("");
}

const eyeXs = [401, 557];
const eyeY = 433;
const centerX = 512;

const spiral = ["XXXXX", "....X", "XXX.X", "X...X", "XXXXX"];

/** One path per eye, left then right. The video mascot turns each eye on its own. */
export const openEyes = [eyesPath.slice(0, eyesPath.indexOf("M570.2")), eyesPath.slice(eyesPath.indexOf("M570.2"))];
export const happyEyes = eyeXs.map((x) => pixels([".XXX.", "X...X", "X...X"], x, eyeY + cell, cell));
export const spiralEyes = eyeXs.map((x) => pixels(spiral, x, eyeY, cell));

const heart = pixels([".XX.XX.", "XXXXXXX", "XXXXXXX", ".XXXXX.", "..XXX..", "...X..."], centerX - 3.5 * half, 380, half);
const heartShine = pixels(["X"], centerX - 1.5 * half, 386.6, half);
const bigSparkle = pixels(["...X...", "...X...", "..XXX..", "XXXXXXX", "..XXX..", "...X...", "...X..."], centerX - 5.5 * half, 376, half);
const smallSparkle = pixels([".X.", "XXX", ".X."], centerX + 3 * half, 396, half);

const laughMouth = pixels(["XXXXXXX", "XXXXXXX", ".XXXXX.", "..XXX.."], centerX - 3.5 * half, 499, half);
const tongue = pixels(["XXX", "XXX"], centerX - 1.5 * half, 505.6, half);
const dizzyMouth = pixels(["X...X...X", ".X.X.X.X.", "..X...X.."], centerX - 4.5 * half, 505, half);

function Eyes({ reaction }: { reaction: Reaction | null }) {
  if (!reaction) return <path className="blink" d={eyesPath} fill="#ffffff" />;
  if (reaction !== "dizzy") return <path d={happyEyes.join("")} fill="#ffffff" />;

  return spiralEyes.map((path) => <path key={path} className="dizzy" d={path} fill="#ffffff" />);
}

export function Extras({ reaction }: { reaction: Reaction | null }) {
  switch (reaction) {
    case "heart":
      return (
        <g className="boop-pop">
          <path d={heart} fill="#ff5c77" />
          <path d={heartShine} fill="#ffffff" />
        </g>
      );
    case "sparkles":
      return (
        <g className="boop-pop" fill="#ffd84d">
          <path d={bigSparkle} />
          <path d={smallSparkle} />
        </g>
      );
    case "laugh":
      return (
        <>
          <path d={laughMouth} fill="#ffffff" />
          <path d={tongue} fill="#ff5c77" />
        </>
      );
    case "dizzy":
      return <path d={dizzyMouth} fill="#ffffff" />;
    default:
      return null;
  }
}

type FaceProps = {
  nose: string;
  reaction?: Reaction | null;
  /** Number of clicks. A new number starts the squash again. */
  boops?: number;
};

/** The two bot eyes and the nose pixel. `GazeArea` moves them to the pointer. */
export function Face({ nose, reaction = null, boops = 0 }: FaceProps) {
  return (
    <g className="gaze">
      <g key={boops} className={boops ? "boop" : undefined}>
        <Eyes reaction={reaction} />
        <rect x="504" y="461" width="17" height="17" fill={nose} />
        <Extras reaction={reaction} />
      </g>
    </g>
  );
}
