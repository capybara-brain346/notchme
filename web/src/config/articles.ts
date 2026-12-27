import { siteConfig } from "./site";

/**
 * The compare and guide pages. Each one is rendered by components/article, listed in the sitemap and in llms.txt.
 * Text can hold internal links as [words](/path). Change `updated` when the facts of a page change.
 */

export type ArticleKind = "compare" | "guides";

export type ArticleTable = { caption: string; columns: string[]; rows: string[][] };

export type ArticleSection = {
  heading: string;
  paragraphs?: string[];
  list?: string[];
  table?: ArticleTable;
  code?: string;
};

export type Article = {
  kind: ArticleKind;
  slug: string;
  /** The <title> and the og:title. */
  title: string;
  description: string;
  heading: string;
  /** The first paragraph: the direct answer to the query, for search engines and AI answers. */
  answer: string;
  /** ISO date for the structured data and the sitemap. */
  updated: string;
  sections: ArticleSection[];
  faq: { question: string; answer: string }[];
};

/** The date of the facts about other apps. Each app's own site was read on this day, unless a row says otherwise. */
const checkedOn = "December 27, 2026";
const updated = "2026-12-27";

const pricesNote = `We checked these facts on ${checkedOn}. Prices and features of these apps change often, so check each app's own site before you buy.`;

const notchViber: Article = {
  kind: "compare",
  slug: "notchme-vs-notchviber",
  title: "Notchme vs NotchViber: Claude Code in the Mac notch, compared",
  description:
    "Notchme and NotchViber both put Claude Code in the Mac notch for free. Notchme also supports Codex, Gemini CLI, Antigravity CLI, OpenCode and Pi, and answers through hooks, not keystrokes.",
  heading: "Notchme vs NotchViber",
  answer:
    "Both apps are free and show Claude Code in the notch of your Mac. Pick NotchViber if you use only Claude Code and want its usage estimates in the notch. Pick Notchme if you also use Codex, OpenCode, Gemini CLI, Antigravity CLI or Pi, or if you want an open source app that answers Claude Code through its own hooks, without Accessibility permission.",
  updated,
  sections: [
    {
      heading: "Feature comparison",
      table: {
        caption: "Notchme and NotchViber, side by side",
        columns: ["", "Notchme", "NotchViber"],
        rows: [
          ["Price", "Free", "Free"],
          ["Source code", "Open source, MIT license", "Its own comparison page lists it as not open source"],
          ["Agents", "Claude Code, Codex, Gemini CLI, Antigravity CLI, OpenCode 2.x, Pi", "Claude Code only"],
          ["Allow and Deny from the notch", "Yes, with an optional reason for a deny", "Yes"],
          ["Always allow", "Yes", "Yes"],
          ["Answer questions", "Yes: one option, several, or your own text", "Yes: numbered options"],
          ["Approve plans", "Yes: Approve or Keep planning", "Shows the plan as Markdown"],
          ["How it answers Claude Code", "Claude Code's PermissionRequest hook", "Types the answer into the terminal with Accessibility keystrokes"],
          ["Accessibility permission", "Not needed", "Needed"],
          ["Usage limits", "5-hour and 7-day percent from Claude Code's status line, in terminal sessions", "5-hour and 7-day estimates from your transcripts"],
          ["Requirements", siteConfig.platform, "macOS 14 or later · Apple Silicon"],
          ["Account or telemetry", "None", "None"],
        ],
      },
      paragraphs: [pricesNote],
    },
    {
      heading: "The main difference: hooks or keystrokes",
      paragraphs: [
        "Claude Code has a PermissionRequest hook. Claude Code calls it before it shows a permission prompt, and the hook can answer allow or deny. Notchme installs this hook. When you click Allow in the notch, Claude Code gets the answer directly, so the terminal can stay behind other windows or in another Space.",
        "NotchViber, as its site says, answers by typing keystrokes into the terminal through the macOS Accessibility API. For this, you give NotchViber Accessibility permission.",
      ],
    },
    {
      heading: "When NotchViber is the better choice",
      list: [
        "You use only Claude Code and want nothing for other agents.",
        "You want the 5-hour and 7-day usage on the two sides of the notch at all times.",
        "You prefer a DMG that you drag to Applications to a terminal install command.",
      ],
    },
    {
      heading: "When Notchme is the better choice",
      list: [
        "You run Claude Code next to Codex, OpenCode, Gemini CLI, Antigravity CLI or Pi, and want all sessions in one place.",
        "You want to read the source code of the app that answers your agents.",
        "You do not want to give an app Accessibility permission.",
        "You want to change colors, fonts and sizes: ask your agent, for example \"make my Notchme look like Gruvbox\".",
      ],
    },
    {
      heading: "Try Notchme",
      paragraphs: [
        "Notchme installs with one command, and you can try the notch in your browser on the [home page](/). For a wider list, read [the best Mac notch apps for Claude Code](/guides/best-mac-notch-apps-for-claude-code).",
      ],
      code: siteConfig.installCommand,
    },
  ],
  faq: [
    {
      question: "Is NotchViber free?",
      answer: "Yes. NotchViber's site lists it as free. Notchme is free too, and open source under the MIT license.",
    },
    {
      question: "Does NotchViber support Codex or OpenCode?",
      answer:
        "No. NotchViber supports Claude Code only. Notchme supports Claude Code, Codex, Gemini CLI, Antigravity CLI, OpenCode 2.x and Pi.",
    },
    {
      question: "Does Notchme need Accessibility permission?",
      answer:
        "No. Notchme answers Claude Code through Claude Code's PermissionRequest hook, and its keyboard shortcuts use Carbon hot keys, which need no Accessibility permission.",
    },
    {
      question: "Can I use Notchme and NotchViber at the same time?",
      answer:
        "We do not recommend it, because both apps act on the same Claude Code prompts. Quit one app before you use the other.",
    },
  ],
};

const vibeIsland: Article = {
  kind: "compare",
  slug: "notchme-vs-vibe-island",
  title: "Notchme vs Vibe Island: free open source alternative, compared",
  description:
    "Vibe Island costs $19.99 and supports about 30 agents. Notchme is free and open source, supports six agents, and lets you approve Claude Code permissions and plans from the notch at no cost.",
  heading: "Notchme vs Vibe Island",
  answer:
    "Vibe Island is a paid app ($19.99 once, after a 2-day free trial) that supports about 30 agents, many terminals and Intel Macs. Notchme is free and open source. It supports six agents and Apple Silicon only, and it lets you approve permissions, answer questions and approve plans without a license. Pick Vibe Island for the widest agent and terminal support. Pick Notchme if your agents are on its list and you want a free, open source app.",
  updated,
  sections: [
    {
      heading: "Feature comparison",
      table: {
        caption: "Notchme and Vibe Island, side by side",
        columns: ["", "Notchme", "Vibe Island"],
        rows: [
          ["Price", "Free", "$19.99 once for one Mac, 2-day free trial"],
          ["Without paying", "Every feature", "Free Mode: the current session, notifications and usage"],
          ["Source code", "Open source, MIT license", "Closed source"],
          ["Agents", "6: Claude Code, Codex, Gemini CLI, Antigravity CLI, OpenCode 2.x, Pi", "About 30, including Claude Code, Codex, Gemini CLI, Cursor and OpenCode"],
          ["Approve permissions", "Yes, for Claude Code, Codex, OpenCode, and Pi if you turn it on", "Yes, with a license"],
          ["Answer questions", "Yes, for Claude Code, Codex and OpenCode", "Yes, with a license"],
          ["Approve plans", "Yes, for Claude Code", "Yes, with Markdown and feedback"],
          ["Jump to the terminal", "No", "Yes, in many terminals and IDEs, with a license"],
          ["Usage limits", "Claude Code (terminal sessions) and Codex: 5-hour and 7-day", "5-hour and weekly, with alerts"],
          ["Sounds", "No", "8-bit sounds and sound packs"],
          ["Requirements", siteConfig.platform, "macOS 14 or later · Apple Silicon and Intel"],
          ["Account", "None", "None"],
        ],
      },
      paragraphs: [pricesNote],
    },
    {
      heading: "What you get for $19.99",
      paragraphs: [
        "After the trial, Vibe Island's Free Mode keeps the current session, notifications and usage. Its site lists multiple sessions, permission approval, question answering, terminal jump and action shortcuts as license features.",
        "Notchme has no license. Every session, Allow and Deny, Always allow, questions, plans and the shortcuts ⌃⌥A, ⌃⌥D and ⌃⌥L are free. Notchme has no terminal jump.",
      ],
    },
    {
      heading: "When Vibe Island is the better choice",
      list: [
        "You use an agent that Notchme does not support, such as Cursor.",
        "You want to click a session and go to its terminal tab or split pane.",
        "You have an Intel Mac.",
        "You want sounds for each event.",
      ],
    },
    {
      heading: "When Notchme is the better choice",
      list: [
        "Your agents are Claude Code, Codex, Gemini CLI, Antigravity CLI, OpenCode or Pi.",
        "You want approvals, questions and plans in the notch at no cost.",
        "You want to read the source code of the app that answers your agents.",
        "You want to change its look in your own words: ask your agent, and the panel redraws at once.",
      ],
    },
    {
      heading: "Try Notchme",
      paragraphs: [
        "Notchme installs with one command, and you can try the notch in your browser on the [home page](/). To see how it answers Claude Code, read [how to approve Claude Code permissions on a Mac](/guides/approve-claude-code-permissions-mac).",
      ],
      code: siteConfig.installCommand,
    },
  ],
  faq: [
    {
      question: "Is there a free alternative to Vibe Island?",
      answer:
        "Yes. Notchme is free and open source. It approves permissions, answers questions and approves plans for Claude Code from the notch, and supports Codex, Gemini CLI, Antigravity CLI, OpenCode and Pi too. Other free apps are listed in our guide to the best Mac notch apps for Claude Code.",
    },
    {
      question: "How much does Vibe Island cost?",
      answer: `Vibe Island's site lists $19.99 once for one Mac, with a 2-day free trial and no card. We checked this on ${checkedOn}.`,
    },
    {
      question: "Is Vibe Island open source?",
      answer:
        "No. Vibe Island's GitHub repository is for bug reports and discussions, and it does not hold the source code. Notchme is open source under the MIT license.",
    },
    {
      question: "Does Notchme work on Intel Macs?",
      answer: "No. Notchme needs Apple Silicon and macOS 14 or later. Vibe Island supports Intel Macs.",
    },
  ],
};

const bestApps: Article = {
  kind: "guides",
  slug: "best-mac-notch-apps-for-claude-code",
  title: "Best Mac notch apps for Claude Code (2026), compared",
  description:
    "The Mac notch apps that let you approve Claude Code permissions and answer its questions, compared by price, source code, agents and requirements: Notchme, Vibe Island, CodeIsland, Perch, NotchViber and more.",
  heading: "Best Mac notch apps for Claude Code",
  answer:
    "For a free, open source app that answers Claude Code from the notch, use Notchme, CodeIsland or Perch. For the most agents and terminals, the paid Vibe Island leads. NotchViber is a free choice if you use only Claude Code. All of them show your sessions in the notch and let you allow or deny a permission there (NotchOne in its Pro plan).",
  updated,
  sections: [
    {
      heading: "The apps at a glance",
      table: {
        caption: "Mac notch apps that answer Claude Code permission prompts",
        columns: ["App", "Price", "Source code", "Agents", "Mac"],
        rows: [
          ["Notchme", "Free", "MIT", "6, Claude Code to Pi", "macOS 14+, Apple Silicon"],
          ["Vibe Island", "$19.99 once, 2-day trial", "Closed", "About 30", "macOS 14+, Apple Silicon and Intel"],
          ["CodeIsland", "Free", "MIT", "30+", "macOS 14+"],
          ["Perch", "Free", "Code on GitHub, no license named", "10", "macOS 14+, Apple Silicon"],
          ["NotchViber", "Free", "Not open source", "Claude Code only", "macOS 14+, Apple Silicon"],
          ["Helmo", "$5.99 once, two Macs", "Not stated", "Not listed", "macOS 13+"],
          ["NotchOne", "Free base; Pro $2.99/month or $21 once", "Not stated", "9, in Pro", "macOS 14+, Apple Silicon and Intel"],
        ],
      },
      paragraphs: [pricesNote],
    },
    {
      heading: "Notchme",
      paragraphs: [
        "Notchme is a free, open source (MIT) app in native Swift. It shows the sessions of Claude Code, Codex, Gemini CLI, Antigravity CLI, OpenCode 2.x and Pi. For Claude Code, you can allow or deny a permission (with a reason), always allow, answer questions and approve plans from the notch. It also shows the 5-hour and 7-day limits, tokens, task progress and the files and commands of each session.",
        "It answers through Claude Code's own PermissionRequest hook, so it needs no Accessibility permission. You can restyle it by asking your agent. It has no terminal jump and no sounds.",
      ],
    },
    {
      heading: "Vibe Island",
      paragraphs: [
        "Vibe Island is a paid, closed source app with the widest support: about 30 agents and many terminals, with a jump to the exact tab or split pane. Approvals, questions and multiple sessions need the $19.99 license. It runs on Apple Silicon and Intel. See [Notchme vs Vibe Island](/compare/notchme-vs-vibe-island).",
      ],
    },
    {
      heading: "CodeIsland",
      paragraphs: [
        "CodeIsland is free and open source (MIT) and supports more than 30 coding tools. It approves, denies and always-allows tool calls and answers questions for tools whose hooks wait for a decision. It needs macOS 14 or later.",
      ],
    },
    {
      heading: "Perch",
      paragraphs: [
        "Perch launched in December 2026. It is free, and its code is on GitHub. It supports ten agents, including Claude Code, Codex, Cursor and OpenCode, and lets you allow or deny, answer questions and approve plans. It needs macOS 14 or later and Apple Silicon.",
      ],
    },
    {
      heading: "NotchViber",
      paragraphs: [
        "NotchViber is free and supports Claude Code only. It answers prompts by typing keystrokes into the terminal, so it needs Accessibility permission. It shows usage estimates on the two sides of the notch. See [Notchme vs NotchViber](/compare/notchme-vs-notchviber).",
      ],
    },
    {
      heading: "Helmo and NotchOne",
      paragraphs: [
        "Helmo ($5.99 once) lets you allow or deny a tool request, answer a question or review a Claude plan, and needs macOS 13 or later. NotchOne is a general notch app: its free part covers music, files and the clipboard, and its Pro plan adds coding agents.",
      ],
    },
    {
      heading: "How to choose",
      list: [
        "Only Claude Code, and free: Notchme, CodeIsland, Perch or NotchViber.",
        "Open source with a license that you can check: Notchme or CodeIsland (both MIT).",
        "Cursor or many terminals: Vibe Island or CodeIsland.",
        "An Intel Mac: Vibe Island or NotchOne.",
        "No Accessibility permission: Notchme. Check the others before you install.",
      ],
    },
  ],
  faq: [
    {
      question: "What is the best free Mac notch app for Claude Code?",
      answer:
        "Notchme, CodeIsland and Perch are free and approve Claude Code permissions from the notch. Notchme and CodeIsland are open source under the MIT license. NotchViber is free too, but supports Claude Code only.",
    },
    {
      question: "Can I approve Claude Code permissions from the Mac notch?",
      answer:
        "Yes. A notch app installs a Claude Code hook. When Claude Code asks for a permission, the app shows the request in the notch, and your Allow or Deny goes back to Claude Code.",
    },
    {
      question: "Do I need a Mac with a notch?",
      answer:
        "No. Notchme, Perch, CodeIsland and NotchOne also work on a Mac without a notch or on an external display. Notchme then shows as a small pill at the top center of the screen.",
    },
    {
      question: "Can I run two notch apps at the same time?",
      answer:
        "We do not recommend it, because both apps act on the same Claude Code prompts. Quit one before you use another.",
    },
  ],
};

const approvePermissions: Article = {
  kind: "guides",
  slug: "approve-claude-code-permissions-mac",
  title: "How to approve Claude Code permissions on a Mac without the terminal",
  description:
    "Approve Claude Code permission prompts from the Mac notch, get a notification when Claude Code waits, or let it ask less with allow rules and permission modes. Step by step.",
  heading: "How to approve Claude Code permissions on a Mac",
  answer:
    "Claude Code asks for permission before it runs a command or changes a file, and by default you answer in the terminal. On a Mac, you can answer from the notch instead: install Notchme, start a new Claude Code session, and click Allow, Deny or Always allow when the panel opens. To get fewer prompts, add allow rules to ~/.claude/settings.json or change the permission mode with Shift+Tab.",
  updated,
  sections: [
    {
      heading: "Approve from the notch with Notchme",
      list: [
        "Install Notchme with the command below. It needs macOS 14 or later and Apple Silicon.",
        "Open Notchme. It adds its hooks to ~/.claude/settings.json and saves a backup copy of the file first.",
        "Start a new Claude Code session. The new session shows in the notch.",
        "When Claude Code asks for a permission, the panel opens under the notch with the command or the file change.",
        "Click Allow, Deny (add a reason if you want) or Always allow. Or press ⌃⌥A, ⌃⌥D or ⌃⌥L in any app.",
      ],
      code: siteConfig.installCommand,
      paragraphs: [
        "Questions and plans work the same way: pick one option or several, or type your own answer, and click Approve or Keep planning for a plan. When Notchme is not running, Claude Code asks in the terminal as before.",
      ],
    },
    {
      heading: "How it works",
      paragraphs: [
        "Claude Code has a PermissionRequest hook. Claude Code runs it when it is about to ask you for permission, and if the hook returns allow or deny, Claude Code uses that answer. Notchme's hook sends the request to the app on your Mac and waits for your click. Nothing goes over the network.",
        "Always allow adds the rule that Claude Code itself suggests for that request.",
      ],
    },
    {
      heading: "Get a notification only",
      paragraphs: [
        "If you only want to know that Claude Code waits, add a Notification hook to ~/.claude/settings.json. Claude Code fires it when it waits for input or for a permission. This example shows a macOS notification. You still answer in the terminal.",
      ],
      code: `{
  "hooks": {
    "Notification": [
      {
        "matcher": "",
        "hooks": [
          {
            "type": "command",
            "command": "osascript -e 'display notification \\"Claude Code needs your attention\\" with title \\"Claude Code\\"'"
          }
        ]
      }
    ]
  }
}`,
    },
    {
      heading: "Get fewer prompts",
      paragraphs: [
        "Allow rules in the permissions block of ~/.claude/settings.json let Claude Code run the commands that you trust without a prompt. Deny rules block a tool in every mode. Keep allow rules narrow, such as one test command.",
      ],
      table: {
        caption: "Claude Code permission modes",
        columns: ["Mode", "What runs without a prompt"],
        rows: [
          ["default", "File reads in your working folders, and actions such as starting a subagent"],
          ["acceptEdits", "Reads, file edits and common file commands such as mkdir and mv"],
          ["plan", "Reads, and commands that the auto mode classifier approves"],
          ["auto", "Everything, with background safety checks"],
          ["dontAsk", "Reads and pre-approved tools; anything that would ask is denied"],
          ["bypassPermissions", "Everything, with a few exceptions: for isolated containers and VMs only"],
        ],
      },
    },
    {
      heading: "Change the mode",
      list: [
        "During a session: press Shift+Tab to go to the next mode.",
        "At start: claude --permission-mode plan",
        "As your default: set permissions.defaultMode in a settings file.",
      ],
      paragraphs: [
        "Fewer prompts means less control. A notch app keeps each prompt, but lets you answer it without going back to the terminal. For other apps, read [the best Mac notch apps for Claude Code](/guides/best-mac-notch-apps-for-claude-code).",
      ],
    },
  ],
  faq: [
    {
      question: "How do I approve Claude Code permissions without the terminal?",
      answer:
        "Install a notch app such as Notchme. It adds a PermissionRequest hook to Claude Code. When Claude Code asks for a permission, the panel opens under the notch, and you click Allow, Deny or Always allow.",
    },
    {
      question: "Why does Notchme not show my Claude Code session?",
      answer:
        "Start a new session after you open Notchme. A new session shows in the notch. If it still does not show, open the menu bar item of Notchme and check that the hooks are installed.",
    },
    {
      question: "What happens if Notchme quits while Claude Code waits?",
      answer: "Claude Code asks in the terminal as before, and your agents keep working.",
    },
    {
      question: "How do I stop Claude Code from asking for the same command?",
      answer:
        "Click Always allow in the notch or choose the same option in the terminal, or add a narrow allow rule to the permissions block of ~/.claude/settings.json.",
    },
  ],
};

export const articles: Article[] = [bestApps, approvePermissions, vibeIsland, notchViber];

export const articlePath = ({ kind, slug }: Pick<Article, "kind" | "slug">) => `/${kind}/${slug}`;

export const articlesOf = (kind: ArticleKind) => articles.filter((article) => article.kind === kind);

export const findArticle = (kind: ArticleKind, slug: string) => {
  const article = articles.find((entry) => entry.kind === kind && entry.slug === slug);
  if (!article) throw new Error(`No ${kind} page named ${slug}`);
  return article;
};

/** The labels of the breadcrumb and the structured data. */
export const articleKindLabels: Record<ArticleKind, string> = { compare: "Compare", guides: "Guides" };
