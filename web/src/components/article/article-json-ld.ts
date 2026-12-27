import { articlePath, type Article } from "@/config/articles";
import { siteConfig } from "@/config/site";
import { plainText } from "./inline-text";

/** Article, BreadcrumbList and FAQPage structured data of one page. */
export function articleJsonLd(article: Article) {
  const url = `${siteConfig.url}${articlePath(article)}`;
  const author = { "@type": "Person", ...siteConfig.author };

  return {
    "@context": "https://schema.org",
    "@graph": [
      {
        "@type": "Article",
        headline: article.heading,
        description: article.description,
        url,
        mainEntityOfPage: url,
        image: `${siteConfig.url}/opengraph-image.png`,
        datePublished: article.updated,
        dateModified: article.updated,
        author,
        publisher: author,
      },
      {
        "@type": "BreadcrumbList",
        itemListElement: [
          { "@type": "ListItem", position: 1, name: siteConfig.name, item: siteConfig.url },
          { "@type": "ListItem", position: 2, name: article.heading, item: url },
        ],
      },
      {
        "@type": "FAQPage",
        mainEntity: article.faq.map(({ question, answer }) => ({
          "@type": "Question",
          name: question,
          acceptedAnswer: { "@type": "Answer", text: plainText(answer) },
        })),
      },
    ],
  };
}
