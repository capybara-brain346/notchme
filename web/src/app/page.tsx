import { Answers } from "@/components/landing/answers";
import { Faq } from "@/components/landing/faq";
import { Fleet } from "@/components/landing/fleet";
import { Footer } from "@/components/landing/footer";
import { GazeArea } from "@/components/landing/gaze-area";
import { Header } from "@/components/landing/header";
import { Hero } from "@/components/landing/hero";
import { Install } from "@/components/landing/install";
import { Privacy } from "@/components/landing/privacy";
import { Themes } from "@/components/landing/themes";
import { Notch } from "@/components/notch/notch";
import { answerText, faq, siteConfig } from "@/config/site";

const jsonLd = {
  "@context": "https://schema.org",
  "@graph": [
    {
      "@type": "WebSite",
      name: siteConfig.name,
      url: siteConfig.url,
    },
    {
      "@type": "SoftwareApplication",
      name: siteConfig.name,
      description: siteConfig.description,
      url: siteConfig.url,
      image: `${siteConfig.url}/opengraph-image.png`,
      sameAs: siteConfig.githubUrl,
      license: siteConfig.licenseUrl,
      author: { "@type": "Person", ...siteConfig.author },
      installUrl: siteConfig.installUrl,
      operatingSystem: siteConfig.minimumOs,
      applicationCategory: "DeveloperApplication",
      offers: { "@type": "Offer", price: 0, priceCurrency: "USD" },
    },
    {
      "@type": "FAQPage",
      mainEntity: faq.map((entry) => ({
        "@type": "Question",
        name: entry.question,
        acceptedAnswer: { "@type": "Answer", text: answerText(entry) },
      })),
    },
  ],
};

export default function Home() {
  return (
    <GazeArea>
      <script
        type="application/ld+json"
        dangerouslySetInnerHTML={{ __html: JSON.stringify(jsonLd).replace(/</g, "\\u003c") }}
      />

      <Header>
        <Notch />
      </Header>

      <div className="relative mx-auto max-w-6xl border-x">
        <main>
          <Hero />
          <Fleet />
          <Answers />
          <Themes />
          <Privacy />
          <Faq />
          <Install />
        </main>

        <Footer />
      </div>
    </GazeArea>
  );
}
