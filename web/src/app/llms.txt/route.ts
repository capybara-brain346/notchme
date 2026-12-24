import { faq, privacyPolicy, siteConfig } from "@/config/site";

export const dynamic = "force-static";

export function GET() {
  const text = [
    `# ${siteConfig.name}`,
    `> ${siteConfig.intro}`,
    `Requirements: ${siteConfig.platform}`,
    `Install: \`${siteConfig.installCommand}\``,
    "## Links",
    [
      `- [Website](${siteConfig.url})`,
      `- [Source code](${siteConfig.githubUrl})`,
      `- [Releases](${siteConfig.releasesUrl})`,
      `- [Privacy policy](${siteConfig.url}${privacyPolicy.path})`,
    ].join("\n"),
    "## FAQ",
    ...faq.map(({ question, answer }) => `### ${question}\n\n${answer}`),
  ].join("\n\n");

  return new Response(`${text}\n`, { headers: { "Content-Type": "text/plain; charset=utf-8" } });
}
