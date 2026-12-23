import type { ReactNode } from "react";
import { cn } from "@/lib/utils";

type SectionProps = { id: string; title: string; className?: string; children: ReactNode };

/** A section below the hero: a hairline on top, the headline, then the content. */
export function Section({ id, title, className, children }: SectionProps) {
  return (
    <section
      id={id}
      className={cn("border-t px-[clamp(1.5rem,4vw,2.5rem)] py-[clamp(5rem,7.5vw,6rem)]", className)}
    >
      <div className="max-w-2xl">
        <h2 className="text-[clamp(1.875rem,4.5vw,3rem)] leading-[1.12] font-bold tracking-[-0.03em] text-balance">
          {title}
        </h2>
      </div>
      {children}
    </section>
  );
}
