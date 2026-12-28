const platform = "macOS 14 or later · Apple Silicon";
const tagline = "A simpler way to interact with your agents on your Mac";
// public/install.sh names the domain too: change both together.
const url = "https://notchme.xyz";
const githubUrl = "https://github.com/capybara-brain346/notchme";

const themePrompt = "make my Notchme look like Gruvbox";

/** Every link, requirement and SEO value of the site. */
export const siteConfig = {
  name: "Notchme",
  url,
  tagline,
  title: "Notchme - A simpler way to interact with your agents on Mac",
  description:
    "See your Claude Code, Codex, Gemini CLI, Antigravity CLI, OpenCode and Pi sessions in your Mac notch. Answer there if the agent allows it. Free.",
  /** First paragraph of the page: it says what the app is, for search engines and AI answers. */
  intro:
    "Notchme is a free macOS app that shows your agent sessions in the notch of your Mac. Approve permissions, answer questions and approve plans without leaving what you do.",
  githubUrl,
  licenseUrl: `${githubUrl}/blob/main/LICENSE`,
  installUrl: `${url}/#install`,
  installCommand: `curl -fsSL ${url}/install.sh | sh`,
  releasesUrl: `${githubUrl}/releases`,
  issuesUrl: `${githubUrl}/issues`,
  locale: "en_US",
  /** X (Twitter) handle of the site and its author, for twitter:site and twitter:creator. */
  twitterHandle: "@piyush_yip",
  themeColor: "#ffffff",
  author: { name: "Piyush", url: "https://piyushc.com" },
  platform,
  requirements: `${platform} · Native Swift`,
  themeLine: "Tell your agent to restyle your Notchme.",
  themeText:
    "Ask for colors, fonts, corners or sizes in your own words. Your agent changes one file, and the panel redraws at once.",
  themePrompt,
  minimumOs: "macOS 14.0",
  /** Badge of the MacNative listing. MacNative publishes a free listing only while it is on the site. */
  macNativeBadge: {
    href: "https://macnative.io/apps/notchme?utm_source=macnative-badge&utm_medium=referral",
    src: "https://macnative.io/badge?kind=listed&theme=default&slug=notchme",
    alt: "Listed on MacNative",
    width: 212,
    height: 58,
  },
  /** Featured badge of the Product Hunt launch, shown in the hero. Product Hunt serves the image. */
  productHuntBadge: {
    href: "https://www.producthunt.com/products/notchme?embed=true&utm_source=badge-featured&utm_medium=badge&utm_campaign=badge-notchme",
    src: "https://api.producthunt.com/widgets/embed-image/v1/featured.svg?post_id=1379015&theme=light&t=1798430884700",
    alt: "Notchme - Answer your AI Agents and more from your Mac's notch | Product Hunt",
    width: 250,
    height: 54,
  },
} as const;

/** What Notchme puts on the Mac. public/install.sh checks the same paths: change both together. */
const installedFiles = [
  { what: "The app (or in ~/Applications)", path: "/Applications/Notchme.app" },
  { what: "notch-hook, its socket, your own status line", path: "~/Library/Application Support/Notchme/" },
  { what: "Claude Code hooks and status line", path: "~/.claude/settings.json" },
  { what: "Theme skill for all agents except Claude Code, if you select it", path: "~/.agents/skills/notchme-theme/SKILL.md" },
  { what: "Theme skill for Claude Code, if you select it", path: "~/.claude/skills/notchme-theme/SKILL.md" },
  { what: "Codex hooks", path: "~/.codex/hooks.json" },
  { what: "Gemini CLI hooks", path: "~/.gemini/settings.json" },
  { what: "Antigravity CLI hooks", path: "~/.gemini/config/hooks.json" },
  { what: "Pi extension", path: "~/.pi/agent/extensions/notchme/index.ts" },
  { what: "Your choices in Notchme", path: "~/Library/Preferences/dev.notchme.app.plist" },
  { what: "Your theme and its check result, if you make one", path: "~/.config/notchme/" },
  { what: "A copy of each settings file from before the first change", path: "<file>.notchme-backup" },
];

/** Values of the privacy policy page. Change the date when the text of the policy changes. */
export const privacyPolicy = {
  path: "/privacy",
  description:
    "How Notchme handles your information: the app keeps your data on your Mac, and the website uses analytics without cookies.",
  effectiveDate: "December 27, 2026",
  controller: "Piyush Choudhari",
  contactEmail: "choudhari.piyush@gmail.com",
  /** The events retention of the PostHog project. Change both together. */
  analyticsRetention: "12 months",
} as const;

/** PostHog web analytics. The token is a public write-only key. */
export const postHogConfig = {
  token: "phc_oKdEg8GrCrcDQyUm5LUAbrcnJ5pLyRWyGUpMVr5B2Si7",
  host: "https://us.i.posthog.com",
  defaults: "2026-08-30",
} as const;

type FaqEntry = { question: string; answer: string; files?: { what: string; path: string }[] };

/** Rendered on the page and in the FAQPage structured data. Each answer must make sense on its own. */
export const faq: FaqEntry[] = [
  {
    question: "What is Notchme?",
    answer:
      "Notchme is a native macOS app for your agents. It shows every running session in the notch. When an agent asks for a permission, asks a question or proposes a plan, the panel opens and you answer there.",
  },
  {
    question: "Which agents does Notchme support?",
    answer:
      "Notchme supports Claude Code, Codex, Gemini CLI, Antigravity CLI, OpenCode 2.x and Pi. It shows the sessions of all six in the notch. What you can answer there depends on the agent: Claude Code, Codex and OpenCode take permissions and questions from the notch, and Pi takes permissions if you turn on Pi approvals. Gemini CLI and Antigravity CLI take answers only in the terminal.",
  },
  {
    question: "How do I know when a coding agent needs me?",
    answer:
      "The icons and counts in the notch show which session needs you. When an agent asks for a permission, asks a question or proposes a plan, the panel opens. You answer there, or in the terminal if the agent takes answers only there. Antigravity CLI is the exception: it does not tell Notchme about its permission prompts.",
  },
  {
    question: "Can I see the usage limits of my coding agents?",
    answer:
      "Yes, for Claude Code in terminal sessions and for Codex: Notchme shows the percent used of the 5-hour and 7-day limits. It also shows the tokens of Claude Code, Codex, OpenCode and Pi. It shows no usage for Gemini CLI and Antigravity CLI.",
  },
  {
    question: "Is Notchme like Dynamic Island for Mac?",
    answer:
      "Yes, but only for coding agents. Notchme shows live sessions in the notch and opens when an agent needs you. It does not show music, calls or timers.",
  },
  {
    question: "Is Notchme free?",
    answer: "Yes. Notchme is free and open source under the MIT license.",
  },
  {
    question: "Does Notchme work on a Mac without a notch?",
    answer:
      "Yes. Notchme shows as a small pill at the top center of the screen and opens the same way.",
  },
  {
    question: "Does Notchme send data anywhere?",
    answer:
      "No. The app has no analytics and no crash reports. Your agents and Notchme talk on your Mac only. To show titles, activity, tokens and limits, Notchme reads the session files of your agents on your Mac. Sessions live in memory and are gone when you quit the app. Only this website uses analytics: PostHog counts visits and clicks, without cookies.",
  },
  {
    question: "What happens when Notchme is not running?",
    answer: "Your agents work as before and ask their questions in the terminal.",
  },
  {
    question: "How do I update Notchme?",
    answer: "Run the install command again. It replaces the app with the latest version and opens it.",
  },
  {
    question: "What does the install put on my Mac?",
    answer:
      "The files below. Notchme writes agent files only for the agents on your Mac, and only the theme skill for OpenCode. It asks if you want the theme skill, then you select the agents that get it. There is no login item, no background service and no sudo. At the end, the install command lists what it finds on your disk.",
    files: installedFiles,
  },
  {
    question: "How do I uninstall Notchme?",
    answer:
      "Choose Uninstall hooks in the menu bar item, quit Notchme, then move the app to the Trash. Uninstall hooks removes only the Notchme entries and files from your agents, the theme skill included, and puts your Claude Code status line back. It keeps ~/Library/Application Support/Notchme/, ~/.config/notchme/, ~/Library/Preferences/dev.notchme.app.plist and the *.notchme-backup files. Delete them if you want.",
  },
  {
    question: "Can I change how Notchme looks?",
    answer: `Yes. Notchme asks if you want the theme skill, then you select the agents that get it. Then start a new session of your agent and ask, for example: "${themePrompt}". The agent changes the file ~/.config/notchme/theme.json: colors, fonts and sizes. The panel redraws at once. A theme changes style only, not layout. Delete the file to get the default look.`,
  },
];

/** The full answer as plain text, for the structured data and llms.txt. */
export const answerText = ({ answer, files = [] }: FaqEntry) =>
  [answer, ...files.map(({ what, path }) => `- ${what}: ${path}`)].join("\n");
