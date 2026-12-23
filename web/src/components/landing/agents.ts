import type { AgentId } from "@/config/demo";

export type Agent = {
  id: AgentId;
  /** Center of the tile, from the left edge of the sea. */
  x: string;
  /** Bottom of the tile, in px from the bottom of the sea. */
  y: number;
  /** Negative, so each tile starts at another point of the float motion. */
  delay: string;
  bubble: "left" | "center" | "right";
  tile: string;
  /** Color of a mark that has no color of its own. */
  color?: string;
};

export const agents: Agent[] = [
  {
    id: "claude",
    x: "8%",
    y: 170,
    delay: "0s",
    bubble: "left",
    tile: "#ffffff",
  },
  {
    id: "codex",
    x: "24.8%",
    y: 96,
    delay: "-1.4s",
    bubble: "left",
    tile: "#0b0c0f",
    color: "#ffffff",
  },
  {
    id: "gemini",
    x: "41.6%",
    y: 186,
    delay: "-2.6s",
    bubble: "center",
    tile: "#ffffff",
  },
  {
    id: "antigravity",
    x: "58.4%",
    y: 104,
    delay: "-0.7s",
    bubble: "center",
    tile: "#ffffff",
  },
  {
    id: "opencode",
    x: "75.2%",
    y: 190,
    delay: "-3.3s",
    bubble: "right",
    tile: "#ffffff",
    color: "#0b0c0f",
  },
  {
    id: "pi",
    x: "92%",
    y: 100,
    delay: "-2s",
    bubble: "right",
    tile: "#0b0c0f",
  },
];
