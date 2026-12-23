const platform = "macOS 14 or later · Apple Silicon";
const tagline = "A simpler way to interact with your agents on your Mac";
// public/install.sh names the domain too: change both together.
const url = "https://notchme.xyz";
const githubUrl = "https://github.com/capybara-brain346/notchme";

/** Every link, requirement and SEO value of the site. */
export const siteConfig = {
  name: "Notchme",
  url,
  tagline,
  title: "Notchme - A simpler way to interact with your agents on Mac",
  description:
    "See your agent sessions in the notch of your Mac. Approve permissions and plans and answer questions without the terminal. Free, for macOS 14 or later.",
  /** First paragraph of the page: it says what the app is, for search engines and AI answers. */
  intro:
    "Notchme is a free macOS app that shows your agent sessions in the notch of your Mac. Approve permissions, answer questions and approve plans without leaving what you do.",
  githubUrl,
  licenseUrl: `${githubUrl}/blob/main/LICENSE`,
  installUrl: `${url}/#install`,
  installCommand: `curl -fsSL ${url}/install.sh | sh`,
  releasesUrl: `${githubUrl}/releases`,
  locale: "en_US",
  /** X (Twitter) handle of the site and its author, for twitter:site and twitter:creator. */
  twitterHandle: "@piyush_yip",
  themeColor: "#ffffff",
  author: { name: "piyushc.com", url: "https://piyushc.com" },
  platform,
  requirements: `${platform} · Native Swift`,
  minimumOs: "macOS 14.0",
} as const;

/** PostHog web analytics. The token is a public write-only key, the same as in Resources/Info.plist. */
export const postHogConfig = {
  token: "phc_oKdEg8GrCrcDQyUm5LUAbrcnJ5pLyRWyGUpMVr5B2Si7",
  host: "https://us.i.posthog.com",
  defaults: "2026-08-30",
} as const;

/** Rendered on the page and in the FAQPage structured data. Each answer must make sense on its own. */
export const faq = [
  {
    question: "What is Notchme?",
    answer:
      "Notchme is a native macOS app for your agents. It shows every running session in the notch. When an agent asks for a permission, asks a question or proposes a plan, the panel opens and you answer there.",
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
      "Yes. The app sends anonymous usage data and crash reports to PostHog: for example, which agent you use, the state of a session, and whether you approved a request. Notchme does not send your prompts, code, commands or agent messages. This website also uses PostHog to count visits and clicks, without cookies.",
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
    question: "How do I uninstall Notchme?",
    answer:
      "Choose Uninstall hooks in the menu bar item, quit Notchme, then move the app to the Trash. Uninstall hooks removes only the Notchme entries from your agent settings.",
  },
] as const;
