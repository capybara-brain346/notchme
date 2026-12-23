import { agents as landingAgents } from "@/components/landing/agents";

const landingPath = (id: string) => landingAgents.find((agent) => agent.id === id)?.path ?? "";

/** The marks that the app uses. `fill` is for the black panel, `tile` and `tileFill` are for a light background. */
export const agents = {
  claude: { path: landingPath("claude"), fill: "#D97757", tile: "#fbeee8", tileFill: "#D97757" },
  codex: { path: landingPath("openai"), fill: "#ffffff", tile: "#eceef1", tileFill: "#0b0c0f" },
  gemini: { path: landingPath("gemini"), fill: "#3186ff", tile: "#e4efff", tileFill: "#3186ff" },
  opencode: { path: "M16 6H8v12h8V6zm4 16H4V2h16v20z", fill: "#ededed", tile: "#17181b", tileFill: "#ffffff" },
  pi: { path: "M1 1h16.5v11H12v5.5H6.5V23H1V1zm5.5 5.5V12H12V6.5H6.5zM17.5 12H23v11h-5.5V12z", fill: "#ededed", tile: "#17181b", tileFill: "#ffffff" },
} as const;

export type AgentId = keyof typeof agents;

export function AgentIcon({ agent, size, fill = agents[agent].fill }: { agent: AgentId; size: number; fill?: string }) {
  return (
    <svg viewBox="0 0 24 24" width={size} height={size} aria-hidden style={{ flexShrink: 0 }}>
      <path d={agents[agent].path} fill={fill} fillRule="evenodd" />
    </svg>
  );
}

/** The mark on a rounded tile, for light backgrounds. */
export function AgentTile({ agent, size }: { agent: AgentId; size: number }) {
  const { tile, tileFill } = agents[agent];

  return (
    <span style={{ display: "grid", placeItems: "center", width: size, height: size, borderRadius: size * 0.27, background: tile, flexShrink: 0 }}>
      <AgentIcon agent={agent} size={size * 0.56} fill={tileFill} />
    </span>
  );
}
