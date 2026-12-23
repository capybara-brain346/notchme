import type { ReactNode } from "react";
import { TerminalIcon } from "lucide-react";
import Link from "next/link";
import { siteConfig } from "@/config/site";
import { LogoMark } from "./logo";

const githubPath =
  "M8 0C3.58 0 0 3.58 0 8c0 3.54 2.29 6.53 5.47 7.59.4.07.55-.17.55-.38 0-.19-.01-.82-.01-1.49-2.01.37-2.53-.49-2.69-.94-.09-.23-.48-.94-.82-1.13-.28-.15-.68-.52-.01-.53.63-.01 1.08.58 1.23.82.72 1.21 1.87.87 2.33.66.07-.52.28-.87.51-1.07-1.78-.2-3.64-.89-3.64-3.95 0-.87.31-1.59.82-2.15-.08-.2-.36-1.02.08-2.12 0 0 .67-.21 2.2.82.64-.18 1.32-.27 2-.27s1.36.09 2 .27c1.53-1.04 2.2-.82 2.2-.82.44 1.1.16 1.92.08 2.12.51.56.82 1.27.82 2.15 0 3.07-1.87 3.75-3.65 3.95.29.25.54.73.54 1.48 0 1.07-.01 1.93-.01 2.2 0 .21.15.46.55.38A8.01 8.01 0 0 0 16 8c0-4.42-3.58-8-8-8Z";

/** The top bar. The home page puts the notch demo in `children`. */
export function Header({ children }: { children?: ReactNode }) {
  return (
    <header className="sticky top-0 z-50 border-b bg-white">
      <div className="mx-auto flex h-(--header) max-w-6xl items-center justify-between border-x px-[clamp(1rem,4vw,2.5rem)]">
        <Link
          href="/#top"
          aria-label={siteConfig.name}
          className="flex items-center gap-2.5 text-[22px] leading-7 font-bold tracking-[-0.03em]"
        >
          <LogoMark className="size-9" />
          <span className="max-md:hidden">{siteConfig.name}</span>
        </Link>

        <nav aria-label="Main" className="flex gap-2">
          <a
            href={siteConfig.githubUrl}
            aria-label="GitHub"
            title="GitHub"
            className="grid size-11 place-items-center rounded-[10px] border bg-white hover:opacity-85 active:opacity-70 max-md:hidden"
          >
            <svg viewBox="0 0 16 16" aria-hidden fill="currentColor" className="size-[22px]">
              <path d={githubPath} />
            </svg>
          </a>
          <Link
            href="/#install"
            aria-label="Install"
            title="Install"
            className="inline-flex h-11 items-center gap-2 rounded-[10px] bg-foreground px-[11px] text-[15px] font-medium text-white hover:opacity-85 active:opacity-70"
          >
            <TerminalIcon className="size-[22px]" aria-hidden />
            <span className="pr-1 max-md:hidden">Install</span>
          </Link>
        </nav>
      </div>

      {children}
    </header>
  );
}
