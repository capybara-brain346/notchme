"use client";

import { ArrowUpIcon } from "lucide-react";
import type { ReactNode } from "react";
import { demo } from "@/components/notch/demo-store";
import { ActivityDetail, RequestDetail } from "@/components/notch/session-detail";
import { requests, sessions, type Session } from "@/config/demo";
import { cn } from "@/lib/utils";
import { Section } from "./section";
import { StillPanel } from "./still-panel";

const { api, infra, web, docs, search } = sessions;

const waits = (session: Session, age = session.age): Session => ({ ...session, state: "needsYou", age });
const needsYou = [["needsYou", 1], ["working", 2]] as const;

type AnswerCardProps = { title: string; text: string; tint: string; wide?: boolean; onTry: () => void; children: ReactNode };

function AnswerCard({ title, text, tint, wide, onTry, children }: AnswerCardProps) {
  return (
    <li
      className={cn(
        "block-card flex min-w-0 flex-col overflow-hidden rounded-[28px] px-7 pb-7 max-lg:col-span-6 max-md:col-span-12 max-sm:rounded-[26px] max-sm:px-5 max-sm:pb-5",
        wide ? "lg:col-span-7" : "lg:col-span-5",
        tint,
      )}
    >
      {children}

      <div className="flex items-end justify-between gap-5">
        <div>
          <h3 className="text-2xl font-semibold tracking-[-0.025em]">{title}</h3>
          <p className="mt-1 max-w-sm text-pretty text-[#3d444f]">{text}</p>
        </div>
        <button
          type="button"
          aria-label={`Try it in the notch: ${title}`}
          onClick={onTry}
          className="inline-flex h-11 shrink-0 cursor-pointer items-center gap-1.5 rounded-full bg-white px-5 text-sm font-medium hover:opacity-85 active:opacity-70"
        >
          <ArrowUpIcon className="size-4 shrink-0" aria-hidden />
          Try it
        </button>
      </div>
    </li>
  );
}

export function Answers() {
  return (
    <Section id="answers" title="Unblock your agents through your notch.">
      <ul className="mt-12 grid grid-cols-12 gap-5">
        <AnswerCard
          wide
          title="Permissions"
          text="See the command, then choose Allow, Deny or Always allow."
          tint="bg-tint-blue"
          onTry={() => demo.tryRequest("permission")}
        >
          <StillPanel
            wide
            counts={needsYou}
            session={waits(api)}
            kind="permission"
            detail={<RequestDetail request={requests.permission} answer={{ picked: [] }} />}
            others={[web, docs, search]}
          />
        </AnswerCard>

        <AnswerCard
          title="Questions"
          text="Pick one answer or several, and submit. The agent continues with your choice."
          tint="bg-tint-yellow"
          onTry={() => demo.tryRequest("multiQuestion")}
        >
          <StillPanel
            wide={false}
            counts={needsYou}
            session={waits(api, "3s")}
            kind="question"
            detail={<RequestDetail request={requests.multiQuestion} answer={{ picked: [0, 2] }} />}
            others={[]}
          />
        </AnswerCard>

        <AnswerCard
          title="Plans"
          text="Read the plan where you are. Approve it, or keep planning."
          tint="bg-tint-green"
          onTry={() => demo.tryRequest("plan")}
        >
          <StillPanel
            wide={false}
            counts={needsYou}
            session={waits(infra)}
            kind="plan"
            detail={<RequestDetail request={requests.plan} answer={{ picked: [] }} />}
            others={[web, docs]}
          />
        </AnswerCard>

        <AnswerCard
          wide
          title="Control"
          text="Jump to the terminal of a session, or Stop it. If Stop has no effect, Kill ends the process after you confirm."
          tint="bg-tint-red"
          onTry={demo.tryControl}
        >
          <StillPanel
            wide
            counts={[["working", 2], ["done", 1]]}
            session={web}
            detail={<ActivityDetail session={web} />}
            others={[api, docs, search]}
          />
        </AnswerCard>
      </ul>
    </Section>
  );
}
