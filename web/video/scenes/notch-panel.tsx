import type { ReactNode } from "react";
import { StatusIcon } from "@/components/notch/icons";
import { SessionCard } from "@/components/notch/session-card";
import { ActivityDetail, RequestDetail } from "@/components/notch/session-detail";
import { stateOrder, type SessionState } from "@/config/demo";
import { AgentIcon } from "../agents";
import { cues, features, notchAgents, questionRows, videoSessions, type VideoSession } from "../config";
import { into, mix, out, ramp, useBeat } from "../timing";

const notch = { width: 200, height: 36 };
const strip = { width: 340 };
const panelWidth = 500;

type View = {
  sessions: VideoSession[];
  /** Number of rows in the panel. The default is all. */
  rows?: number;
  /** 0 is only the notch, 1 is the full panel. */
  open: number;
  /** Session with its detail open. */
  selected?: string;
  detail?: ReactNode;
  kind?: "permission" | "question" | "plan";
};

const openPanel = (beat: number, from: number, to: number) => ramp(beat, from, 0.9, out) * (1 - ramp(beat, to, 0.55, into));

/** What the panel shows at one time. */
function viewAt(beat: number): View {
  const feature = features.findLast(({ from }) => beat >= from);

  if (!feature) return { sessions: videoSessions, open: openPanel(beat, cues.overview + 1.5, features[0].from - 0.65) };

  if (beat >= cues.stop) {
    const [codex] = videoSessions.filter(({ agent }) => agent === "codex");
    const shown: VideoSession = beat >= cues.stopClick + 0.15 ? { ...codex, state: "stopped", doing: "Stopped from notch" } : codex;

    return {
      sessions: [shown, ...videoSessions.filter(({ id }) => id !== codex.id)],
      // It stays open after the click, so that the stopped state is visible.
      open: openPanel(beat, cues.stop, cues.stopClick + 1.8),
      selected: codex.id,
      detail: <ActivityDetail session={shown} />,
    };
  }

  const { request, clicks } = feature;
  const [first, second] = clicks;
  const answered = beat >= (second ?? first).beat + 0.15;
  const picked = second && beat >= first.beat ? [1] : [];
  const own = videoSessions.filter(({ id }) => id === request.session);
  const rest = videoSessions.filter(({ id }) => id !== request.session);

  return {
    sessions: [...own.map((session): VideoSession => (answered ? { ...session, doing: request.after } : { ...session, state: "needsYou" })), ...rest],
    open: openPanel(beat, feature.from, feature.to - 0.55),
    rows: request.kind === "question" ? questionRows : undefined,
    selected: request.session,
    kind: answered ? undefined : request.kind,
    detail: <RequestDetail request={request} answer={{ picked }} />,
  };
}

function Counts({ sessions }: { sessions: VideoSession[] }) {
  const counts = stateOrder
    .map((state): [SessionState, number] => [state, sessions.filter((session) => session.state === state).length])
    .filter(([, count]) => count > 0)
    .slice(0, 2);

  return (
    <span style={{ display: "flex", gap: 7, fontSize: 12, fontWeight: 600 }}>
      {counts.map(([state, count]) => (
        <span key={state} style={{ display: "flex", alignItems: "center", gap: 3 }}>
          <StatusIcon state={state} />
          {count}
        </span>
      ))}
    </span>
  );
}

/** The curve between the notch and the top edge of the display. */
function Corner({ side }: { side: "left" | "right" }) {
  return (
    <svg viewBox="0 0 10 10" width={10} height={10} style={{ position: "absolute", top: 0, [side]: -9.5 }}>
      <path d={side === "left" ? "M0 0A10 10 0 0 1 10 10V0Z" : "M10 0A10 10 0 0 0 0 10V0Z"} fill="#000000" />
    </svg>
  );
}

/** The scale of a pressed button, and which button it is. */
function pressAt(beat: number) {
  const clicks = [...features.flatMap(({ clicks }) => clicks), { beat: cues.stopClick, press: "stop" }];
  const click = clicks.find((item) => beat >= item.beat - 0.12 && beat < item.beat + 0.3);

  return click ? { name: click.press, scale: beat >= click.beat + 0.1 ? 1 : click.press === "option" ? 0.985 : 0.93 } : undefined;
}

export function NotchPanel() {
  const beat = useBeat();
  const { sessions, rows, open, selected, detail, kind } = viewAt(beat);
  const live = ramp(beat, cues.overview, 0.8);
  const press = pressAt(beat);
  const width = mix(mix(notch.width, strip.width, live), panelWidth, open);

  return (
    <div
      className="text-panel-text"
      style={{ position: "absolute", left: "50%", top: 0, translate: "-50% 0", width, ["--spin" as string]: `${beat * 170}deg` }}
    >
      <Corner side="left" />
      <Corner side="right" />

      <div style={{ background: "#000000", borderRadius: `0 0 ${mix(11, 18, open)}px ${mix(11, 18, open)}px`, overflow: "hidden", boxShadow: `0 24px 60px rgba(4,20,60,${0.45 * open})` }}>
        <div style={{ height: notch.height, display: "flex", alignItems: "center", justifyContent: "space-between", padding: "0 17px", opacity: live }}>
          <span style={{ display: "flex", gap: 6 }}>
            {[...new Set(sessions.map(({ agent }) => agent))].slice(0, notchAgents).sort().map((agent) => (
              <AgentIcon key={agent} agent={agent} size={14} />
            ))}
          </span>
          <Counts sessions={sessions} />
        </div>

        <div style={{ display: "grid", gridTemplateRows: `${open}fr` }}>
          <div style={{ minHeight: 0, overflow: "hidden" }}>
            <div
              data-press={press?.name}
              style={{ width: panelWidth, marginLeft: (width - panelWidth) / 2, padding: 6, fontSize: 13, lineHeight: "18px", opacity: ramp(open, 0.35, 0.5, (t) => t), ["--press" as string]: press?.scale }}
            >
              {sessions.slice(0, rows).map((session) => (
                <SessionCard key={session.id} session={session} icon={<AgentIcon agent={session.agent} size={14} />} kind={session.id === selected ? kind : undefined}>
                  {session.id === selected && detail}
                </SessionCard>
              ))}
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
