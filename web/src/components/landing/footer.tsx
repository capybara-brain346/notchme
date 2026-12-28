import { articlePath, articles } from "@/config/articles";
import { privacyPolicy, siteConfig } from "@/config/site";
import { LogoMark } from "./logo";

const links = [
  { label: "Install", href: "/#install" },
  { label: "GitHub", href: siteConfig.githubUrl },
  { label: "Releases", href: siteConfig.releasesUrl },
  { label: "FAQ", href: "/#faq" },
  { label: "Guides", href: articlePath(articles[0]) },
  { label: "Privacy", href: privacyPolicy.path },
];

const badge = siteConfig.macNativeBadge;

const link = "py-3 underline-offset-4 hover:text-foreground hover:underline";

export function Footer() {
  return (
    <footer className="flex flex-col items-center gap-8 border-t px-[clamp(1.5rem,4vw,2.5rem)] py-10 text-sm text-muted-foreground">
      <a href={badge.href} target="_blank" rel="noopener">
        {/* eslint-disable-next-line @next/next/no-img-element -- MacNative checks for its own image URL */}
        <img src={badge.src} alt={badge.alt} width={badge.width} height={badge.height} />
      </a>

      <div className="flex w-full flex-col items-center gap-6 md:grid md:grid-cols-[1fr_auto_1fr]">
        <span className="flex items-center gap-2 font-semibold text-foreground">
          <LogoMark className="size-7" />
          {siteConfig.name}
        </span>

        <span>
          Made by{" "}
          <a href={siteConfig.author.url} target="_blank" className={`${link} inline-block font-medium text-foreground`}>
            {siteConfig.author.name}
          </a>
        </span>

        <nav aria-label="Footer" className="flex flex-wrap justify-center gap-x-6 md:justify-self-end">
          {links.map(({ label, href }) => (
            <a key={label} href={href} className={link}>
              {label}
            </a>
          ))}
        </nav>
      </div>
    </footer>
  );
}
