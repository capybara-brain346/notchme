"use client";

import { useState } from "react";
import { CheckIcon, CopyIcon } from "lucide-react";
import posthog from "posthog-js";
import { siteConfig } from "@/config/site";
import { cn } from "@/lib/utils";

/** A line to copy, with its button: the install command, or a `prompt` for an agent. */
export function InstallCommand({ className, prompt }: { className?: string; prompt?: string }) {
  const text = prompt ?? siteConfig.installCommand;
  const [copied, setCopied] = useState(false);
  const Icon = copied ? CheckIcon : CopyIcon;

  async function copy() {
    try {
      await navigator.clipboard.writeText(text);
      setCopied(true);
      if (!prompt) posthog.capture("install_command_copied");
    } catch {
      // The browser refused: the visitor can still select the text.
      setCopied(false);
    }
  }

  return (
    <div
      className={cn(
        "flex max-w-[600px] items-center gap-3 rounded-[14px] border bg-[#f1f4f8] py-2 pr-2 pl-4 text-left",
        className,
      )}
    >
      <code className="min-w-0 flex-1 font-mono text-[15px] leading-6 break-words max-sm:text-xs">
        {!prompt && (
          <span aria-hidden className="text-muted-foreground select-none">
            ${" "}
          </span>
        )}
        {text}
      </code>
      <button
        type="button"
        onClick={copy}
        onBlur={() => setCopied(false)}
        className="inline-flex h-11 shrink-0 cursor-pointer items-center gap-2 rounded-[10px] bg-foreground px-4 text-[15px] font-medium text-white max-sm:px-3.5 hover:opacity-85 active:opacity-70"
      >
        <Icon className="size-4 shrink-0" aria-hidden />
        <span aria-live="polite" className="max-sm:sr-only">{copied ? "Copied" : "Copy"}</span>
      </button>
    </div>
  );
}
