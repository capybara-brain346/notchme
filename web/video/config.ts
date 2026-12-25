import { requests, sessions, type DemoRequest, type Session } from "@/config/demo";
import type { AgentId } from "./agents";

/** The video runs on the beat of the music. Every time below is in beats. */
export const videoConfig = {
  id: "Demo",
  width: 1920,
  height: 1080,
  fps: 60,
  bpm: 128,
  beats: 60,
  volume: { music: 0.7, firstPings: 0.16, pings: 0.09, click: 0.35, whoosh: 0.2 },
} as const;

export const colors = {
  night: "#0b0c0f",
  paper: "#fbfbfd",
  ink: "#0d1017",
  brand: "#0a66ff",
  highlight: "#b9d4f7",
  muted: "#565d68",
} as const;

export const cues = {
  tired: 0,
  pinged: 4,
  clear: 12,
  simpler: 12.75,
  laptopIn: 14,
  lidOpen: 16,
  zoomIn: 19,
  overview: 21.5,
  stop: 46,
  stopClick: 48.25,
  zoomOut: 52,
  endCard: 53.5,
  /** The last hit of the music. */
  finalHit: 56,
} as const;

/** `x` and `y` are the card center, in percent of the frame. */
export const pings = [
  { beat: 4, x: 19, y: 20, turn: -4, agent: "codex", repo: "api-server", text: "Can I run pnpm test?" },
  { beat: 5, x: 80, y: 78, turn: 3, agent: "claude", repo: "infra", text: "My plan is ready. Approve it?" },
  { beat: 6, x: 81, y: 19, turn: 5, agent: "gemini", repo: "web", text: "I need permission to edit 4 files." },
  { beat: 7, x: 20, y: 80, turn: -3, agent: "pi", repo: "docs", text: "What should the limit be?" },
  { beat: 8, x: 50, y: 13, turn: 2, agent: "opencode", repo: "search", text: "Are you still there?" },
  { beat: 8.5, x: 49, y: 88, turn: -2, agent: "codex", repo: "api-server", text: "Which routes need a limit?" },
  { beat: 9, x: 14, y: 50, turn: 6, agent: "claude", repo: "design-system", text: "Can I delete 3 old files?" },
  { beat: 9.5, x: 86, y: 49, turn: -6, agent: "gemini", repo: "infra", text: "Can I run the migration?" },
  { beat: 10, x: 34, y: 33, turn: -7, agent: "opencode", repo: "web", text: "Keep this refactor?" },
  { beat: 10.25, x: 67, y: 65, turn: 4, agent: "pi", repo: "docs", text: "Permission to push to dev?" },
  { beat: 10.5, x: 65, y: 34, turn: 7, agent: "codex", repo: "search", text: "The tests failed. Try again?" },
  { beat: 10.75, x: 33, y: 67, turn: -5, agent: "gemini", repo: "api-server", text: "Allow network access?" },
  { beat: 11, x: 50, y: 50, turn: 3, agent: "claude", repo: "infra", text: "Hello? I am waiting." },
  { beat: 11.25, x: 24, y: 42, turn: 8, agent: "opencode", repo: "web", text: "Which branch?" },
  { beat: 11.5, x: 76, y: 58, turn: -8, agent: "pi", repo: "design-system", text: "I have 2 questions for you." },
  { beat: 11.75, x: 52, y: 70, turn: -4, agent: "codex", repo: "docs", text: "Still waiting." },
] as const;

type Click = { beat: number; x: number; y: number; press: "option" | "primary" };

type Feature = { caption: string; request: DemoRequest; from: number; to: number; clicks: Click[] };

/** One request each: the panel drops at `from` and closes at `to`. Click points are in screen pixels. */
export const features: Feature[] = [
  {
    caption: "Approve permissions.",
    request: { ...requests.permission, session: "search", command: "pnpm test --filter search", after: "pnpm test" },
    from: 28,
    to: 33.25,
    clicks: [{ beat: 31.5, x: 979, y: 185, press: "primary" }],
  },
  {
    caption: "Answer questions.",
    request: requests.question,
    from: 34,
    to: 39.25,
    clicks: [
      { beat: 36, x: 740, y: 177, press: "option" },
      { beat: 37.5, x: 976, y: 322, press: "primary" },
    ],
  },
  {
    caption: "Approve plans.",
    request: requests.plan,
    from: 40,
    to: 45.25,
    clicks: [{ beat: 43.5, x: 972, y: 221, press: "primary" }],
  },
];

/** The center of the Stop button of a running session, in screen pixels. */
export const stopPoint = { x: 778, y: 139 } as const;

export type VideoSession = Session & { agent: AgentId };

/** Each agent does only what its Adapter supports: plans are Claude only, Pi has no questions in the notch, and Gemini requests have no answer there. */
export const videoSessions: VideoSession[] = [
  { ...sessions.infra, agent: "claude" },
  { ...sessions.web, agent: "codex" },
  { ...sessions.search, agent: "pi", state: "working", doing: "Edit: index.ts" },
  { ...sessions.api, agent: "opencode" },
  { ...sessions.docs, agent: "gemini" },
];

/** More rows than this do not fit in the frame under the question. */
export const questionRows = 4;

/** Marks in the notch, like Config.stripMaxAgents of the app. */
export const notchAgents = 3;

export const copy = {
  tired: "Tired of managing so many agents?",
  pinged: "Constantly getting pinged?",
  simpler: "There is a simpler way.",
  overview: "Every agent, in your notch.",
  stop: "Stop any session.",
  tagline: "Answer your agents from the notch.",
  footnote: "Free and open source",
} as const;
