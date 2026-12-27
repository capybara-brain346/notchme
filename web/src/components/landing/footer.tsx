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

const link = "py-3 underline-offset-4 hover:text-foreground hover:underline";

export function Footer() {
  return (
    <footer className="flex flex-col items-center gap-6 border-t md:grid md:grid-cols-[1fr_auto_1fr] px-[clamp(1.5rem,4vw,2.5rem)] py-10 text-sm text-muted-foreground">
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
    </footer>
  );
}
