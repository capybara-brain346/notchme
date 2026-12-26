import { useSyncExternalStore } from "react";
import { demoConfig, requests, sessions, stateOrder, type DemoRequest, type RequestId, type Session } from "@/config/demo";

export type DemoState = {
  sessions: Session[];
  /** Session ids in panel order. The order does not change while the panel is open. */
  order: string[];
  request: RequestId | null;
  selected: string | null;
  held: boolean;
  hovering: boolean;
  playing: boolean;
  picked: number[];
  other: boolean;
  otherText: string;
};

const noAnswer = { picked: [], other: false, otherText: "" };

const isOpen = (state: DemoState) => state.held || state.hovering;

function sortIds(list: Session[]) {
  return [...list].sort((a, b) => stateOrder.indexOf(a.state) - stateOrder.indexOf(b.state)).map((s) => s.id);
}

function patch(list: Session[], id: string, change: Partial<Session>) {
  return list.map((s) => (s.id === id ? { ...s, ...change } : s));
}

function firstState(): DemoState {
  const { session } = requests[demoConfig.firstRequest];
  const list = patch(Object.values(sessions), session, {
    state: "needsYou",
    doing: demoConfig.firstRequestDoing,
  });

  return {
    sessions: list,
    order: sortIds(list),
    request: demoConfig.firstRequest,
    selected: null,
    held: false,
    hovering: false,
    playing: false,
    ...noAnswer,
  };
}

const initialState = firstState();

let state = initialState;
let next: number = demoConfig.loopStart;
let timer: ReturnType<typeof setTimeout> | undefined;
let leaveTimer: ReturnType<typeof setTimeout> | undefined;
const listeners = new Set<() => void>();

function set(change: Partial<DemoState>, sort = false) {
  const wasOpen = isOpen(state);
  state = { ...state, ...change };

  if (sort || (isOpen(state) && !wasOpen)) state = { ...state, order: sortIds(state.sessions) };

  listeners.forEach((listener) => listener());
}

function later(ms: number, run: () => void) {
  clearTimeout(timer);
  timer = setTimeout(run, ms);
}

function closePanel() {
  set({ held: false, hovering: false, selected: null });
}

/** All sessions, with this one put back if the visitor cleared it. */
function withSession(id: keyof typeof sessions) {
  return state.sessions.some((s) => s.id === id) ? state.sessions : [...state.sessions, sessions[id]];
}

function arrive(id: RequestId) {
  const { session } = requests[id];
  const old = state.request && sessions[requests[state.request].session];
  const known = withSession(session);
  const rest = old ? patch(known, old.id, old) : known;

  set(
    {
      sessions: patch(rest, session, { state: "needsYou", doing: "Waits for your answer" }),
      request: id,
      selected: session,
      held: true,
      ...noAnswer,
    },
    true,
  );
}

function answer(accepted: boolean) {
  if (!state.request) return;

  const { session, after } = requests[state.request];
  set({
    sessions: patch(state.sessions, session, { state: "working", doing: accepted ? after : "Looking for another way" }),
    request: null,
  });

  later(demoConfig.closeDelay, () => {
    closePanel();
    if (state.playing) queue();
  });
}

function queue() {
  later(demoConfig.arriveDelay, () => {
    const id = demoConfig.loop[next++ % demoConfig.loop.length];
    arrive(id);

    later(demoConfig.readDelay, () => {
      if (requests[id].kind !== "question") return answer(true);

      set({ picked: [0] });
      later(demoConfig.submitDelay, () => answer(true));
    });
  });
}

/** A visitor's own action ends the demo loop. */
function own<Args extends unknown[]>(run: (...args: Args) => void) {
  return (...args: Args) => {
    clearTimeout(timer);
    set({ playing: false });
    run(...args);
  };
}

export const demo = {
  close: own(closePanel),
  tryRequest: own(arrive),
  answer: own(answer),

  tryControl: own(() => {
    const id = demoConfig.controlSession;
    set({ sessions: withSession(id), selected: id, held: true }, true);
  }),

  toggle: own(() => {
    if (state.held) return closePanel();
    set({ held: true, selected: state.request ? requests[state.request].session : state.selected });
  }),

  pick: own((id: string) => {
    const same = state.held && state.selected === id;
    set({ selected: same ? null : id, held: !same });
  }),

  choose: own((option: number, multi: boolean) => {
    if (!multi) return set({ picked: [option], other: false });

    const { picked } = state;
    set({ picked: picked.includes(option) ? picked.filter((p) => p !== option) : [...picked, option] });
  }),

  chooseOther: own((multi: boolean) => set(multi ? { other: !state.other } : { other: true, picked: [] })),
  write: own((otherText: string) => set({ otherText })),

  stop: own(() => {
    const { selected, request } = state;
    if (!selected) return;

    set({
      sessions: patch(state.sessions, selected, { state: "stopped", doing: "Stopped from notch" }),
      request: request && requests[request].session === selected ? null : request,
    });
  }),

  clear: own(() => set({ sessions: state.sessions.filter((s) => s.id !== state.selected), selected: null })),

  play() {
    clearTimeout(timer);
    const playing = !state.playing;
    set({ playing });
    if (!playing) return;

    answer(true);
    queue();
  },

  peek() {
    clearTimeout(leaveTimer);
    set({ hovering: true, selected: state.selected ?? (state.request && requests[state.request].session) });
  },

  enter() {
    clearTimeout(leaveTimer);
    set({ hovering: true });
  },

  leave() {
    clearTimeout(leaveTimer);
    leaveTimer = setTimeout(
      () => set({ hovering: false, selected: state.held ? state.selected : null }),
      demoConfig.leaveDelay,
    );
  },
};

function subscribe(listener: () => void) {
  listeners.add(listener);
  return () => void listeners.delete(listener);
}

/** The panel, the session list, the logo and the Try it buttons all read this one state. */
export function useDemo() {
  const current = useSyncExternalStore(subscribe, () => state, () => initialState);
  const request: DemoRequest | null = current.request && requests[current.request];

  return {
    ...current,
    request,
    open: isOpen(current),
    sessions: current.order.flatMap((id) => current.sessions.find((s) => s.id === id) ?? []),
    counts: stateOrder
      .map((name) => ({ state: name, count: current.sessions.filter((s) => s.state === name).length }))
      .filter((c) => c.count),
  };
}
