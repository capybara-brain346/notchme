import type { MetadataRoute } from "next";
import { articlePath, articles } from "@/config/articles";
import { privacyPolicy, siteConfig } from "@/config/site";

export const dynamic = "force-static";

export default function sitemap(): MetadataRoute.Sitemap {
  return [
    { url: siteConfig.url },
    ...articles.map((article) => ({ url: `${siteConfig.url}${articlePath(article)}`, lastModified: article.updated })),
    { url: `${siteConfig.url}${privacyPolicy.path}` },
  ];
}
