/** Sample sessions, requests, agent lines and timing of the simulated notch. */

/** Most urgent first. The panel and the session list sort in this order. */
export const stateOrder = ["needsYou", "working", "done", "failed", "stopped"] as const;

export type SessionState = (typeof stateOrder)[number];

/** The agents that the app supports, in the order that the page shows them. */
export const agentNames = {
  claude: "Claude Code",
  codex: "Codex",
  gemini: "Gemini CLI",
  antigravity: "Antigravity CLI",
  opencode: "OpenCode",
  pi: "Pi",
} as const;

export type AgentId = keyof typeof agentNames;

export type Session = {
  id: string;
  agent: AgentId;
  title: string;
  repo: string;
  state: SessionState;
  doing: string;
  age: string;
  tasks?: Readonly<{ done: number; total: number }>;
  result?: string;
};

export type DemoRequest = { session: string; after: string } & (
  | { kind: "permission"; command: string }
  | { kind: "question"; text: string; options: readonly string[]; multi: boolean }
  | { kind: "plan"; plan: string }
);

export const stateLabels: Record<SessionState, string> = {
  needsYou: "needs you",
  working: "working",
  done: "done",
  failed: "failed",
  stopped: "stopped",
};

export const kindLabels: Record<DemoRequest["kind"], string> = {
  permission: "Permission",
  question: "Question",
  plan: "Plan",
};

export const sessions = {
  api: { id: "api", agent: "opencode", title: "Add rate limits to the API", repo: "api-server", state: "working", doing: "Read: limits.ts", age: "1m 5s" },
  infra: { id: "infra", agent: "claude", title: "Move the cron jobs to the queue", repo: "infra", state: "working", doing: "Write: nightly.ts", tasks: { done: 6, total: 8 }, age: "12m 40s" },
  web: { id: "web", agent: "codex", title: "Rebuild the settings page", repo: "web", state: "working", doing: "Edit: page.tsx", tasks: { done: 3, total: 5 }, age: "8m 24s" },
  docs: { id: "docs", agent: "gemini", title: "Write the webhook guide", repo: "docs", state: "done", doing: "The webhook guide is ready to review.", result: "The webhook guide is ready to review. It covers signatures, retries and three examples.", age: "6m 18s" },
  search: { id: "search", agent: "pi", title: "Index the new product fields", repo: "search", state: "failed", doing: "API error: usage limit reached", result: "API error: usage limit reached", age: "9m 2s" },
  design: { id: "design", agent: "antigravity", title: "Replace the old icon set", repo: "design-system", state: "stopped", doing: "Stopped from notch", age: "14m 31s" },
} as const satisfies Record<string, Session>;

export const requests = {
  permission: {
    kind: "permission",
    session: "api",
    command: "pnpm test --filter api-server",
    after: "pnpm test --filter api-server",
  },
  question: {
    kind: "question",
    session: "api",
    text: "What should the limit be?",
    options: ["60 requests a minute", "600 requests a minute", "A different limit for each plan"],
    multi: false,
    after: "Edit: limits.ts",
  },
  multiQuestion: {
    kind: "question",
    session: "api",
    text: "Which routes need a limit?",
    options: ["Search", "Sign in", "Webhooks"],
    multi: true,
    after: "Edit: limits.ts",
  },
  plan: {
    kind: "plan",
    session: "infra",
    plan: "1. Add a queue for the nightly jobs\n2. Move the 3 cron jobs\n3. Delete the old scheduler",
    after: "Write: nightly.ts",
  },
} as const satisfies Record<string, DemoRequest>;

export type RequestId = keyof typeof requests;

export const demoConfig = {
  /** Request that waits for an answer at page load. */
  firstRequest: "plan" as RequestId,
  firstRequestDoing: "The plan is ready. Approve it?",
  /** Order of the requests in the demo loop. The loop starts after `firstRequest`. */
  loop: ["permission", "question", "plan"] as RequestId[],
  loopStart: 1,
  /** Session that the Control card opens. */
  controlSession: "web",
  /** Agent marks in a notch strip, like Config.stripMaxAgents of the app. */
  stripMaxAgents: 3,
  /** Milliseconds. */
  arriveDelay: 1600,
  readDelay: 2400,
  submitDelay: 900,
  closeDelay: 900,
  leaveDelay: 300,
  /** The logo eyes move in whole logo pixels, at most `gazeSteps` of them. */
  gazeSteps: 4,
  gazePixel: 13.2,
  gazeReach: 160,
} as const;

export type Reaction = "heart" | "sparkles" | "laugh" | "dizzy";

/** What the logo eyes do when a visitor clicks them. */
export const boopConfig = {
  /** One reaction per click, in this order. */
  reactions: ["heart", "sparkles", "laugh", "dizzy"] as Reaction[],
  /** Milliseconds until the normal eyes come back. */
  hold: { heart: 900, sparkles: 900, laugh: 900, dizzy: 1600 } satisfies Record<Reaction, number>,
  /** Milliseconds that the animated favicon shows each face. */
  faviconInterval: 700,
} as const;

/** What the floating agents ask for in the install section. */
export const agentLines = {
  claude: ["Hi! Can I run pnpm test?", "My plan is ready. Approve it?", "I need permission to edit 4 files."],
  codex: ["Hey! Postgres or SQLite?", "Can I delete 3 old files?", "Are you still there?"],
  gemini: ["Hello! I have 2 questions for you.", "Can I open a pull request?"],
  antigravity: ["Hi! Keep this refactor?", "Can I run the migration?"],
  opencode: ["Hi there! Which branch?", "May I install one more package?"],
  pi: ["Hey! The tests failed. Try again?", "Permission to push to dev?"],
} as const satisfies Record<AgentId, readonly string[]>;
