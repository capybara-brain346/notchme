import { cn } from "@/lib/utils";

type QuestionOptionProps = {
  text: string;
  detail?: string;
  group: string;
  multi: boolean;
  on: boolean;
  onChoose: () => void;
};

function Mark({ multi, on }: { multi: boolean; on: boolean }) {
  const look = !on
    ? "border-[1.5px] border-[#707070]"
    : multi
      ? "bg-panel-text"
      : "border-[4.5px] border-panel-text";

  return (
    <span className={cn("size-3.5 shrink-0", multi ? "rounded-[4px]" : "rounded-full", look)}>
      {multi && on && (
        <svg viewBox="0 0 14 14" aria-hidden className="size-3.5">
          <path
            d="m3.6 7.3 2.3 2.3 4.5-5"
            fill="none"
            stroke="#000000"
            strokeWidth="2"
            strokeLinecap="round"
            strokeLinejoin="round"
          />
        </svg>
      )}
    </span>
  );
}

export function QuestionOption({ text, detail, group, multi, on, onChoose }: QuestionOptionProps) {
  return (
    <label
      className={cn(
        "option relative flex cursor-pointer items-center gap-2.5 rounded-[8px] border px-3 py-2 hover:border-[#707070]",
        on ? "border-panel-text bg-panel-active" : "border-panel-border",
      )}
    >
      <input
        type={multi ? "checkbox" : "radio"}
        name={group}
        checked={on}
        onChange={onChoose}
        className="absolute inset-0 size-full cursor-pointer opacity-0"
      />
      <Mark multi={multi} on={on} />
      <span className="min-w-0">
        <span className="block font-medium">{text}</span>
        {detail && <span className="block text-[12px] leading-4 text-panel-secondary">{detail}</span>}
      </span>
    </label>
  );
}
