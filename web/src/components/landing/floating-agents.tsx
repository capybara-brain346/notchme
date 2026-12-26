"use client";

import { useState } from "react";
import { AgentIcon } from "@/components/notch/agent-icon";
import { agentLines, agentNames } from "@/config/demo";
import { cn } from "@/lib/utils";
import { agents, type Agent } from "./agents";

const bubbleSides = { left: "left-0", center: "left-1/2 -translate-x-1/2", right: "right-0" };

type WaveProps = { crest: number; top: number; height: number; color: string; motion?: string };

/** One wave, two pages wide. The `sea` animation moves it by one page, so the loop has no seam. The div moves, as in StatusIcon. */
function Wave({ crest, top, height, color, motion }: WaveProps) {
  const swell = `q150 -${crest} 300 0t300 0`;

  return (
    <div className={cn("sea absolute bottom-0 left-0 w-[200%]", motion)} style={{ height }}>
      <svg viewBox="0 0 2400 200" preserveAspectRatio="none" aria-hidden className="size-full">
        <path d={`M0 ${top}${swell.repeat(4)}V200H0Z`} className={color} />
      </svg>
    </div>
  );
}

type FloatingAgentProps = { agent: Agent; line: string | null; onTalk: () => void; onNext: () => void; onHush: () => void };

function FloatingAgent({ agent, line, onTalk, onNext, onHush }: FloatingAgentProps) {
  const { id, x, y, delay, bubble, tile, color } = agent;

  return (
    <div
      className={cn("float absolute w-(--size) [--size:clamp(44px,7.2vw,88px)]", line ? "z-3" : "z-1")}
      style={{ left: x, bottom: y, marginLeft: "calc(var(--size) / -2)", animationDelay: delay }}
    >
      <button
        type="button"
        aria-label={agentNames[id]}
        onMouseEnter={onTalk}
        onMouseLeave={onHush}
        onFocus={onTalk}
        onBlur={onHush}
        onClick={onNext}
        className="agent grid aspect-square w-full cursor-pointer place-items-center rounded-[28%] shadow-[0_12px_26px_rgba(24,62,118,0.24)]"
        style={{ background: tile, color }}
      >
        <AgentIcon agent={id} className="size-[56%]" />
      </button>

      {line && (
        <div
          role="status"
          className={cn(
            "bubble pointer-events-none absolute bottom-[calc(100%+12px)] w-max max-w-[230px] rounded-[16px] bg-[#0b0c0f] px-3.5 py-2.5 text-left text-sm text-white",
            bubbleSides[bubble],
          )}
        >
          {line}
        </div>
      )}
    </div>
  );
}

/** Agents that float on the sea. Each one asks for something when you point at it. */
export function FloatingAgents() {
  const [talking, setTalking] = useState<Agent["id"] | null>(null);
  const [said, setSaid] = useState(0);

  function next(id: Agent["id"]) {
    setTalking(id);
    setSaid((count) => count + 1);
  }

  return (
    <div role="group" aria-label="Six agents that all want something" className="relative mt-6 h-[400px]">
      <div className="pointer-events-none absolute inset-0 overflow-hidden">
        <Wave crest={46} top={60} height={230} color="fill-tint-blue" motion="sea-slow" />
        <Wave crest={56} top={60} height={170} color="fill-(--highlight)" motion="sea-back" />
      </div>

      {agents.map((agent) => {
        const { id } = agent;
        const lines = agentLines[id];

        return (
          <FloatingAgent
            key={id}
            agent={agent}
            line={talking === id ? lines[said % lines.length] : null}
            onTalk={() => talking !== id && next(id)}
            onNext={() => next(id)}
            onHush={() => setTalking(null)}
          />
        );
      })}

      <div className="pointer-events-none absolute inset-x-0 bottom-0 z-2 h-[130px] overflow-hidden">
        <Wave crest={64} top={70} height={126} color="fill-[#7fb0ee]/85" />
        <Wave crest={60} top={90} height={84} color="fill-[#2f7fe0]/90" motion="sea-back" />
      </div>
    </div>
  );
}
