import { DownloadIcon } from "lucide-react";
import { siteConfig } from "@/config/site";
import { cn } from "@/lib/utils";

const button =
  "inline-flex h-12 items-center justify-center rounded-[10px] px-6 font-medium whitespace-nowrap hover:opacity-85 active:opacity-70";

export function DownloadButton() {
  return (
    <a href={siteConfig.downloadUrl} className={cn(button, "gap-2 bg-foreground text-white")}>
      <DownloadIcon className="size-4 shrink-0" aria-hidden />
      Download for Mac
    </a>
  );
}

export function GithubButton() {
  return (
    <a href={siteConfig.githubUrl} className={cn(button, "border bg-[#f1f4f8]")}>
      View on GitHub
    </a>
  );
}
