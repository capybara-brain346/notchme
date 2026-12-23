import type { ReactNode } from "react";
import type { DemoRequest, Session } from "@/config/demo";
import { cn } from "@/lib/utils";
import { ActionIcon } from "./icons";
import { QuestionOption } from "./question-option";

const buttonStyles = {
  ghost: "gap-1.5 px-2 text-panel-secondary hover:bg-panel-hover hover:text-panel-text",
  outline: "border border-panel-outline px-[13px] hover:bg-panel-hover",
  primary: "bg-panel-text px-[13px] text-[#0a0a0a] hover:bg-[#cccccc] disabled:cursor-default disabled:opacity-45",
  solo: "w-28 gap-[7px] border border-panel-outline hover:bg-panel-hover",
};

type PanelButtonProps = {
  look: keyof typeof buttonStyles;
  onClick?: () => void;
  disabled?: boolean;
  children: ReactNode;
};

function PanelButton({ look, ...props }: PanelButtonProps) {
  return (
    <button
      type="button"
      className={cn(
        "inline-flex h-8 cursor-pointer items-center justify-center rounded-[8px] font-medium whitespace-nowrap",
        buttonStyles[look],
      )}
      {...props}
    />
  );
}

export type SessionActions = {
  onAccept?: () => void;
  onDeny?: () => void;
  onJump?: () => void;
  onStop?: () => void;
  onClear?: () => void;
};

/** Jump and Stop on the left, the answers on the right. */
function RequestButtons({ onJump, onStop, children }: SessionActions & { children: ReactNode }) {
  return (
    <div className="flex flex-wrap items-center gap-2 pt-0.5">
      <div className="mr-auto -ml-2 flex">
        <PanelButton look="ghost" onClick={onJump}>
          <ActionIcon name="jump" />
          Jump
        </PanelButton>
        <PanelButton look="ghost" onClick={onStop}>
          <ActionIcon name="stop" />
          Stop
        </PanelButton>
      </div>

      <div className="ml-auto flex gap-2">{children}</div>
    </div>
  );
}

const codeBox = "rounded-[8px] border border-panel-border bg-black px-3 py-2.5 leading-[18px] whitespace-pre-wrap";

export type QuestionAnswer = {
  picked: readonly number[];
  other?: boolean;
  otherText?: string;
  onChoose?: (option: number) => void;
  onChooseOther?: () => void;
  onWrite?: (text: string) => void;
};

type RequestDetailProps = { request: DemoRequest; answer: QuestionAnswer; actions?: SessionActions };

export function RequestDetail({ request, answer, actions = {} }: RequestDetailProps) {
  const { onAccept, onDeny } = actions;

  if (request.kind === "permission") {
    return (
      <>
        <p className="font-medium">Run this command?</p>
        <pre className={cn(codeBox, "font-mono text-[12px]")}>{request.command}</pre>
        <RequestButtons {...actions}>
          <PanelButton look="outline" onClick={onDeny}>Deny</PanelButton>
          <PanelButton look="outline" onClick={onAccept}>Always allow</PanelButton>
          <PanelButton look="primary" onClick={onAccept}>Allow</PanelButton>
        </RequestButtons>
      </>
    );
  }

  if (request.kind === "plan") {
    return (
      <>
        <p className="font-medium">Approve this plan?</p>
        <pre className={cn(codeBox, "font-sans")}>{request.plan}</pre>
        <RequestButtons {...actions}>
          <PanelButton look="outline" onClick={onDeny}>Keep planning</PanelButton>
          <PanelButton look="primary" onClick={onAccept}>Approve</PanelButton>
        </RequestButtons>
      </>
    );
  }

  const { text, options, multi } = request;
  const { picked, other = false, otherText = "", onChoose, onChooseOther, onWrite } = answer;
  const noChoice = !picked.length && !(other && otherText.trim());

  return (
    <>
      <p className="font-medium">{text}</p>

      <div role="group" aria-label={text} className="flex flex-col gap-1.5">
        {options.map((option, i) => (
          <QuestionOption
            key={option}
            text={option}
            group={text}
            multi={multi}
            on={picked.includes(i)}
            onChoose={() => onChoose?.(i)}
          />
        ))}
        <QuestionOption
          text="Other"
          detail="Type your own answer"
          group={text}
          multi={multi}
          on={other}
          onChoose={() => onChooseOther?.()}
        />

        {other && (
          <input
            type="text"
            aria-label="Your answer"
            placeholder="Your answer"
            value={otherText}
            onChange={(event) => onWrite?.(event.target.value)}
            className="h-[34px] w-full rounded-[8px] border border-panel-outline bg-black px-3"
          />
        )}
      </div>

      <RequestButtons {...actions}>
        <PanelButton look="primary" onClick={onAccept} disabled={noChoice}>Submit</PanelButton>
      </RequestButtons>
    </>
  );
}

/** Detail of a session with no open request: its tasks or its result. */
export function ActivityDetail({ session, actions = {} }: { session: Session; actions?: SessionActions }) {
  const { state, tasks, result } = session;
  const running = state === "working" || state === "needsYou";

  return (
    <>
      {tasks && (
        <div className="flex flex-col gap-1 text-[12px] leading-4 text-panel-secondary">
          <span>{`${tasks.done} / ${tasks.total} tasks`}</span>
          <span className="block h-[3px] rounded-[9px] bg-panel-border">
            <span
              className="block h-full rounded-[9px] bg-(--status-working)"
              style={{ width: `${(tasks.done / tasks.total) * 100}%` }}
            />
          </span>
        </div>
      )}

      {result && (state === "done" || state === "failed") && (
        <p className="leading-[19px] text-[#d4d4d4]">{result}</p>
      )}

      <div className="flex justify-center gap-2 pt-0.5">
        <PanelButton look="solo" onClick={actions.onJump}>
          <ActionIcon name="jump" />
          Jump
        </PanelButton>
        {running ? (
          <PanelButton look="solo" onClick={actions.onStop}>
            <ActionIcon name="stop" />
            Stop
          </PanelButton>
        ) : (
          <PanelButton look="solo" onClick={actions.onClear}>
            <ActionIcon name="clear" />
            Clear
          </PanelButton>
        )}
      </div>
    </>
  );
}
