import { buttonVariants } from "@/components/ui/button";
import { siteConfig } from "@/config/site";

// Placeholder until the landing page design is set.
export default function Home() {
  return (
    <main className="flex flex-1 flex-col items-center justify-center gap-6 px-6 text-center">
      <h1 className="text-5xl font-semibold tracking-tight">{siteConfig.name}</h1>

      <p className="max-w-md text-lg text-muted-foreground">{siteConfig.tagline}</p>

      <a href={siteConfig.githubUrl} className={buttonVariants()}>
        View on GitHub
      </a>
    </main>
  );
}
