import type { Metadata } from "next";
import type { ReactNode } from "react";
import { Footer } from "@/components/landing/footer";
import { GazeArea } from "@/components/landing/gaze-area";
import { Header } from "@/components/landing/header";
import { privacyPolicy, siteConfig } from "@/config/site";

const title = `Privacy Policy - ${siteConfig.name}`;

export const metadata: Metadata = {
  title,
  description: privacyPolicy.description,
  alternates: { canonical: privacyPolicy.path },
  openGraph: {
    type: "website",
    locale: siteConfig.locale,
    siteName: siteConfig.name,
    url: privacyPolicy.path,
    title,
    description: privacyPolicy.description,
    images: "/opengraph-image.png",
  },
};

function PolicyLink({ href, children }: { href: string; children: ReactNode }) {
  return (
    <a href={href} className="text-(--link) underline underline-offset-4">
      {children}
    </a>
  );
}

const sections: { title: string; body: ReactNode }[] = [
  {
    title: "1. Scope",
    body: (
      <>
        <p>
          This Privacy Policy explains how {siteConfig.name} (“we”, “us”) handles information when you use the{" "}
          {siteConfig.name} app for macOS (the “App”) and the website <PolicyLink href="/">notchme.xyz</PolicyLink> (the
          “Website”). {siteConfig.name} is an open source project by {privacyPolicy.controller}, who is the data
          controller for the information in this policy.
        </p>
        <p>
          This policy does not cover the agents that you use with the App, or other third-party services. They have
          their own privacy policies.
        </p>
      </>
    ),
  },
  {
    title: "2. The App",
    body: (
      <>
        <p>
          We do not collect any information from the App. It has no accounts, analytics, advertising or crash reports,
          and it does not send your data to us.
        </p>
        <p>To work, the App processes this information on your Mac only:</p>
        <ul>
          <li>
            <strong>Session content.</strong> Prompts, messages, commands, file changes, questions, plans, session titles
            and folder names that your agents give to the App. The App keeps them in memory, and they are gone when you
            quit the App.
          </li>
          <li>
            <strong>Session files of your agents.</strong> The App reads the session files and the local session database
            that your agents keep on your Mac. It uses them to show session titles, models, limits, tokens and cost, and
            to see if Codex reviews a request automatically. It also reads the git branch of the project folder. It does
            not change these files, and it keeps the results in memory only.
          </li>
          <li>
            <strong>Claude Code status line.</strong> Claude Code gives your limits and the cost of a session only to its
            status line. The App puts notch-hook in front of your status line command to read them. notch-hook then runs
            your own command with the same input.
          </li>
          <li>
            <strong>Agent settings.</strong> The App adds its hooks to the settings of your agents. Before it first
            changes an existing settings file, it saves a backup copy next to that file. It also asks if you
            want a skill for your agents, which tells them how to change the theme of the App. It adds the skill
            only for the agents that you select.
          </li>
          <li>
            <strong>App files.</strong> The App keeps notch-hook (the program that your agents call), a local socket,
            your preferences, a copy of your original Claude Code status line setting and, if you make one, your theme
            file in your macOS user account. It can write technical errors to the macOS system log.
          </li>
        </ul>
        <p>
          When you answer a request, the App gives your answer to the agent that asked. The agent can then send it to its
          own provider, under the privacy policy of that provider.
        </p>
      </>
    ),
  },
  {
    title: "3. The Website",
    body: (
      <>
        <p>When you visit the Website, we and our service providers automatically collect:</p>
        <ul>
          <li>
            <strong>Usage data.</strong> Pages you view, links and buttons you click, pointer positions, scrolling, page
            load performance, the page that referred you, and whether you copied the install command.
          </li>
          <li>
            <strong>Device data.</strong> Browser, operating system, device type, language, and screen and window size.
          </li>
          <li>
            <strong>IP address and approximate location.</strong> We derive the location, such as city and country, from
            the IP address.
          </li>
        </ul>
        <p>
          We do not ask for your name, email address or payment details. We do not record your screen or the text that you
          type on the Website.
        </p>
      </>
    ),
  },
  {
    title: "4. Cookies and similar technologies",
    body: (
      <p>
        Our analytics does not use cookies or browser storage. It uses a random identifier that is kept in memory and
        changes each time the Website loads, so we do not recognize you when you come back. The Website does not respond
        to “Do Not Track” signals. You can block analytics with a content blocker, and the Website still works.
      </p>
    ),
  },
  {
    title: "5. How we use information",
    body: (
      <>
        <p>We use the information from the Website to:</p>
        <ul>
          <li>deliver the Website and the install script, and keep them secure;</li>
          <li>understand how visitors find and use the Website;</li>
          <li>find problems and improve the Website.</li>
        </ul>
        <p>
          Where the GDPR or similar laws apply, our legal basis is our legitimate interest in these purposes. We do not
          use the information for advertising, or for automated decisions about you.
        </p>
      </>
    ),
  },
  {
    title: "6. How we share information",
    body: (
      <>
        <p>
          We do not sell your personal information, and we do not share it for cross-context behavioral advertising. These
          service providers process information when you use the Website or install the App:
        </p>
        <ul>
          <li>
            <strong>PostHog</strong> provides analytics for the Website (
            <PolicyLink href="https://posthog.com/privacy">privacy policy</PolicyLink>).
          </li>
          <li>
            <strong>Cloudflare</strong> hosts the Website and the install script (
            <PolicyLink href="https://www.cloudflare.com/privacypolicy/">privacy policy</PolicyLink>).
          </li>
          <li>
            <strong>GitHub</strong> hosts the source code and the App downloads. The install command downloads the App
            from GitHub, which receives your IP address (
            <PolicyLink href="https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement">
              privacy statement
            </PolicyLink>
            ).
          </li>
        </ul>
        <p>We can also disclose information if the law requires it.</p>
      </>
    ),
  },
  {
    title: "7. International transfers",
    body: (
      <p>
        Our analytics data is stored in the United States. Our service providers can process information in other
        countries, where data protection laws can differ from the laws of your country.
      </p>
    ),
  },
  {
    title: "8. Data retention",
    body: (
      <p>
        We keep Website analytics events for {privacyPolicy.analyticsRetention}. After that, they expire and PostHog
        deletes them in batches. Cloudflare and GitHub keep their own logs under their own policies. Information in the
        App stays on your Mac, under your control.
      </p>
    ),
  },
  {
    title: "9. Your rights",
    body: (
      <>
        <p>
          Depending on where you live, you can have the right to access, correct, delete or receive a copy of your
          personal information, and to object to or restrict its use. You can also complain to your local data protection
          authority. We do not treat you differently if you use these rights.
        </p>
        <p>
          To make a request, contact us. We do not know who our visitors are, so we can ask for details, such as your IP
          address and the time of your visit, to find your information.
        </p>
      </>
    ),
  },
  {
    title: "10. Security",
    body: (
      <p>
        The Website uses HTTPS. Only your macOS user can open the local socket of the App. No method of transmission or
        storage is fully secure, so we cannot guarantee absolute security.
      </p>
    ),
  },
  {
    title: "11. Children",
    body: (
      <p>
        The App and the Website are not directed to children under 13, or under 16 where the law sets that age. We do not
        knowingly collect their personal information. If you think that a child gave us information, contact us and we
        will delete it.
      </p>
    ),
  },
  {
    title: "12. Changes to this policy",
    body: (
      <p>
        We can update this policy. We will post the new version on this page and change the date at the top. Earlier
        versions stay in the public history of our <PolicyLink href={siteConfig.githubUrl}>GitHub repository</PolicyLink>.
      </p>
    ),
  },
  {
    title: "13. Contact",
    body: (
      <p>
        For privacy questions and requests, send an email to{" "}
        <PolicyLink href={`mailto:${privacyPolicy.contactEmail}`}>{privacyPolicy.contactEmail}</PolicyLink>. For general
        questions, you can open an issue on <PolicyLink href={siteConfig.issuesUrl}>GitHub</PolicyLink>. Issues are public, so do not
        include personal information.
      </p>
    ),
  },
];

export default function PrivacyPolicy() {
  return (
    <GazeArea>
      <Header />

      <div className="relative mx-auto w-full max-w-6xl border-x">
        <main className="px-[clamp(1.5rem,4vw,2.5rem)] py-[clamp(3rem,7.5vw,6rem)]">
          <article className="mx-auto max-w-2xl">
            <h1 className="text-[clamp(1.875rem,4.5vw,3rem)] leading-[1.12] font-bold tracking-[-0.03em]">
              Privacy Policy
            </h1>
            <p className="mt-4 text-muted-foreground">Effective date: {privacyPolicy.effectiveDate}</p>

            {sections.map(({ title, body }) => (
              <section key={title} className="mt-10">
                <h2 className="text-xl font-semibold tracking-[-0.01em]">{title}</h2>
                <div className="mt-3 space-y-4 leading-7 text-pretty [&_ul]:list-disc [&_ul]:space-y-2 [&_ul]:pl-6">
                  {body}
                </div>
              </section>
            ))}
          </article>
        </main>

        <Footer />
      </div>
    </GazeArea>
  );
}
