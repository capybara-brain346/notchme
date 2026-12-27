import type { Metadata } from "next";
import { articlePath, type Article } from "@/config/articles";
import { siteConfig } from "@/config/site";

export function articleMetadata(article: Article): Metadata {
  const path = articlePath(article);

  return {
    title: article.title,
    description: article.description,
    alternates: { canonical: path },
    openGraph: {
      type: "article",
      locale: siteConfig.locale,
      siteName: siteConfig.name,
      url: path,
      title: article.title,
      description: article.description,
      modifiedTime: article.updated,
      images: "/opengraph-image.png",
    },
  };
}
