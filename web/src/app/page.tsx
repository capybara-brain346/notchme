import { Answers } from "@/components/landing/answers";
import { Download } from "@/components/landing/download";
import { Faq } from "@/components/landing/faq";
import { Fleet } from "@/components/landing/fleet";
import { Footer } from "@/components/landing/footer";
import { GazeArea } from "@/components/landing/gaze-area";
import { Header } from "@/components/landing/header";
import { Hero } from "@/components/landing/hero";
import { Privacy } from "@/components/landing/privacy";
import { faq, siteConfig } from "@/config/site";

const jsonLd = {
  "@context": "https://schema.org",
  "@graph": [
    {
      "@type": "SoftwareApplication",
      name: siteConfig.name,
      description: siteConfig.description,
      url: siteConfig.url,
      downloadUrl: siteConfig.downloadUrl,
      operatingSystem: siteConfig.minimumOs,
      applicationCategory: "DeveloperApplication",
      offers: { "@type": "Offer", price: 0, priceCurrency: "USD" },
    },
    {
      "@type": "FAQPage",
      mainEntity: faq.map(({ question, answer }) => ({
        "@type": "Question",
        name: question,
        acceptedAnswer: { "@type": "Answer", text: answer },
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

      <Header />

      <div className="relative mx-auto max-w-6xl border-x">
        <main>
          <Hero />
          <Fleet />
          <Answers />
          <Privacy />
          <Download />
          <Faq />
        </main>

        <Footer />
      </div>
    </GazeArea>
  );
}
