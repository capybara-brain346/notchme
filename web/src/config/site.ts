const platform = "macOS 14 or later · Apple Silicon";
const githubUrl = "https://github.com/capybara-brain346/notchme";

/** Every link, requirement and SEO value of the site. */
export const siteConfig = {
  name: "Notchme",
  // Not registered yet: confirm the domain before the first deploy.
  url: "https://notchme.app",
  title: "Notchme — Claude Code permissions and questions in your Mac notch",
  description:
    "A native macOS notch control panel for Claude Code. See every session, approve permissions and answer questions from the notch. Nothing stored on disk.",
  githubUrl,
  downloadUrl: `${githubUrl}/releases/latest`,
  releasesUrl: `${githubUrl}/releases`,
  author: { name: "piyushc.com", url: "https://piyushc.com" },
  platform,
  requirements: `${platform} · Native Swift`,
  minimumOs: "macOS 14.0",
} as const;

/** Rendered on the page and in the FAQPage structured data. */
export const faq = [
  {
    question: "Does it work on a Mac without a notch?",
    answer:
      "Yes. Notchme shows as a small pill at the top center of the screen and opens the same way.",
  },
  {
    question: "Does it support other agents?",
    answer: "Not yet. Version 1 supports Claude Code only. Other agents come later.",
  },
  {
    question: "Does it send data anywhere?",
    answer:
      "No. Claude Code and Notchme talk through a local socket on your Mac. Sessions live in memory and are gone when you quit the app.",
  },
  {
    question: "What happens when Notchme is not running?",
    answer: "Claude Code works as before and asks its questions in the terminal.",
  },
  {
    question: "How do I uninstall it?",
    answer:
      "Choose Uninstall hooks in the menu bar item, quit Notchme, then move the app to the Trash. Uninstall hooks removes only the Notchme entries from your Claude Code settings.",
  },
] as const;
