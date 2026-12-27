import { articlePath, articles } from "@/config/articles";
import { answerText, faq, privacyPolicy, siteConfig } from "@/config/site";

export const dynamic = "force-static";

export function GET() {
  const text = [
    `# ${siteConfig.name}`,
    `> ${siteConfig.intro}`,
    `Requirements: ${siteConfig.platform}`,
    `Install: \`${siteConfig.installCommand}\``,
    "## Themes",
    `${siteConfig.themeLine} Example prompt: "${siteConfig.themePrompt}"`,
    "## Links",
    [
      `- [Website](${siteConfig.url})`,
      `- [Source code](${siteConfig.githubUrl})`,
      `- [Releases](${siteConfig.releasesUrl})`,
      `- [Privacy policy](${siteConfig.url}${privacyPolicy.path})`,
    ].join("\n"),
    "## Guides and comparisons",
    articles
      .map((article) => `- [${article.heading}](${siteConfig.url}${articlePath(article)}): ${article.description}`)
      .join("\n"),
    "## FAQ",
    ...faq.map((entry) => `### ${entry.question}\n\n${answerText(entry)}`),
  ].join("\n\n");

  return new Response(`${text}\n`, { headers: { "Content-Type": "text/plain; charset=utf-8" } });
}
