import { ChevronDownIcon } from "lucide-react";
import { faq } from "@/config/site";
import { Section } from "./section";

export function Faq() {
  return (
    <Section
      id="faq"
      title="Common questions"
      className="grid grid-cols-[minmax(0,1fr)_minmax(0,1.6fr)] gap-10 max-md:grid-cols-1"
    >
      <div>
        {faq.map(({ question, answer, files }) => (
          <details key={question} className="border-b last:border-b-0">
            <summary className="flex cursor-pointer list-none items-center justify-between gap-4 py-[21px] text-lg font-medium hover:text-(--link)">
              {question}
              <ChevronDownIcon
                className="size-4 shrink-0 text-muted-foreground motion-safe:transition-transform motion-safe:duration-200 ease-[ease]"
                aria-hidden
              />
            </summary>
            <p className="max-w-xl pb-6 text-muted-foreground">{answer}</p>
            {files && (
              <dl className="pb-6 text-sm">
                {files.map(({ what, path }) => (
                  <div key={path} className="grid grid-cols-[2fr_3fr] gap-x-4 border-t py-2 max-sm:grid-cols-1">
                    <dt>{what}</dt>
                    <dd className="font-mono text-xs leading-5 wrap-anywhere text-muted-foreground">{path}</dd>
                  </div>
                ))}
              </dl>
            )}
          </details>
        ))}
      </div>
    </Section>
  );
}
