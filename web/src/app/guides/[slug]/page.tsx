import { ArticlePage } from "@/components/article/article-page";
import { articleMetadata } from "@/components/article/article-metadata";
import { articlesOf, findArticle } from "@/config/articles";

export const dynamicParams = false;

export function generateStaticParams() {
  return articlesOf("guides").map(({ slug }) => ({ slug }));
}

export async function generateMetadata({ params }: PageProps<"/guides/[slug]">) {
  const { slug } = await params;
  return articleMetadata(findArticle("guides", slug));
}

export default async function Page({ params }: PageProps<"/guides/[slug]">) {
  const { slug } = await params;
  return <ArticlePage article={findArticle("guides", slug)} />;
}
