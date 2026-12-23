"use client";

import { stateLabels } from "@/config/demo";
import { cn } from "@/lib/utils";
import { StripAgents } from "./agent-icon";
import { demo, useDemo } from "./demo-store";
import { StatusIcon } from "./icons";
import { SessionCard } from "./session-card";
import { ActivityDetail, RequestDetail } from "./session-detail";

const actions = {
  onAccept: () => demo.answer(true),
  onDeny: () => demo.answer(false),
  onJump: demo.jump,
  onStop: demo.stop,
  onClear: demo.clear,
};

function Panel() {
  const { sessions, selected, request, picked, other, otherText, jumped } = useDemo();
  const multi = request?.kind === "question" && request.multi;

  const answer = {
    picked,
    other,
    otherText,
    onChoose: (option: number) => demo.choose(option, multi),
    onChooseOther: () => demo.chooseOther(multi),
    onWrite: demo.write,
  };

  return (
    <div
      role="region"
      aria-label="Notchme panel"
      onMouseEnter={demo.enter}
      onMouseLeave={demo.leave}
      className="drop absolute top-2 left-1/2 -ml-[252px] max-h-[calc(100vh/var(--page-scale)-24px)] w-[504px] overflow-x-hidden overflow-y-auto rounded-[19px] bg-black max-sm:ml-[max(8px-50vw,-210px)] max-sm:w-[min(100vw-16px,420px)] max-sm:rounded-[16px]"
    >
      <div className="points p-1.5 text-[13px] leading-[18px]">
        {sessions.length === 0 && <p className="text-center leading-10 text-panel-secondary">No agent sessions</p>}

        {sessions.map((session) => {
          const own = request?.session === session.id ? request : undefined;

          return (
            <SessionCard key={session.id} session={session} kind={own?.kind} onPick={() => demo.pick(session.id)}>
              {session.id === selected && (
                <>
                  {own ? (
                    <RequestDetail request={own} answer={answer} actions={actions} />
                  ) : (
                    <ActivityDetail session={session} actions={actions} />
                  )}
                  {jumped && (
                    <p role="status" className="text-center text-[12px] leading-4 text-panel-secondary">
                      On your Mac, this opens the terminal of the session.
                    </p>
                  )}
                </>
              )}
            </SessionCard>
          );
        })}
      </div>
    </div>
  );
}

/** The simulated notch: a pill in the header that grows into the panel. */
export function Notch() {
  const { open, held, sessions, counts } = useDemo();
  const summary = counts.map((c) => `${c.count} ${stateLabels[c.state]}`).join(" · ") || "none";

  return (
    <>
      {held && (
        <button
          type="button"
          tabIndex={-1}
          aria-label="Close the panel"
          onClick={demo.close}
          className="fixed inset-0 cursor-default"
        />
      )}

      <div
        role="group"
        aria-label="Notchme demo"
        onKeyDown={(event) => event.key === "Escape" && demo.close()}
        className="absolute top-0 left-1/2 w-[200px] -translate-x-1/2 text-panel-text drop-shadow-[0_8px_14px_rgba(13,16,23,0.2)]"
      >
        <button
          type="button"
          aria-label={`Agent sessions: ${summary}`}
          aria-expanded={open}
          onClick={demo.toggle}
          onMouseEnter={demo.peek}
          onMouseLeave={demo.leave}
          className={cn(
            "strip absolute top-3.5 left-1/2 flex h-11 -translate-x-1/2 cursor-pointer items-center gap-[11px] rounded-[22px] border-2 border-[#4d4d4d] bg-black px-[18px] max-sm:gap-[9px] max-sm:px-3.5",
            (open || !sessions.length) && "opacity-0",
          )}
        >
          <StripAgents sessions={sessions} className="size-5 max-sm:size-[18px]" />
          {counts.slice(0, 2).map(({ state, count }) => (
            <span key={state} className="flex items-center gap-1 text-[21px] leading-6 font-semibold tabular-nums">
              <StatusIcon state={state} />
              {count}
            </span>
          ))}
        </button>

        {open && <Panel />}
      </div>
    </>
  );
}
