import Link from "next/link";
import { Footer } from "@/components/landing/footer";
import { GazeArea } from "@/components/landing/gaze-area";
import { Header } from "@/components/landing/header";
import { articleKindLabels, articlePath, articles, type Article } from "@/config/articles";
import { siteConfig } from "@/config/site";
import { articleJsonLd } from "./article-json-ld";
import { ArticleTable } from "./article-table";
import { InlineText } from "./inline-text";

const dateFormat = new Intl.DateTimeFormat("en-US", { dateStyle: "long", timeZone: "UTC" });

/** A compare or guide page: the answer first, then the sections, the FAQ and the other pages. */
export function ArticlePage({ article }: { article: Article }) {
  const others = articles.filter((entry) => entry !== article);
  const jsonLd = JSON.stringify(articleJsonLd(article)).replace(/</g, "\\u003c");

  return (
    <GazeArea>
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: jsonLd }} />

      <Header />

      <div className="relative mx-auto w-full max-w-6xl border-x">
        <main className="px-[clamp(1.5rem,4vw,2.5rem)] py-[clamp(3rem,7.5vw,6rem)]">
          <article className="mx-auto max-w-3xl">
            <nav aria-label="Breadcrumb" className="text-sm text-muted-foreground">
              <Link href="/" className="underline-offset-4 hover:underline">
                {siteConfig.name}
              </Link>
              <span aria-hidden> / </span>
              <span>{articleKindLabels[article.kind]}</span>
            </nav>

            <h1 className="mt-4 text-[clamp(1.875rem,4.5vw,3rem)] leading-[1.12] font-bold tracking-[-0.03em] text-balance">
              {article.heading}
            </h1>
            <p className="mt-4 text-sm text-muted-foreground">
              Updated <time dateTime={article.updated}>{dateFormat.format(new Date(article.updated))}</time>
            </p>
            <p className="mt-6 text-lg leading-8 text-pretty">
              <InlineText text={article.answer} />
            </p>

            {article.sections.map(({ heading, paragraphs = [], list, table, code }) => (
              <section key={heading} className="mt-12">
                <h2 className="text-2xl font-semibold tracking-[-0.01em]">{heading}</h2>
                {table && <ArticleTable {...table} />}
                {list && (
                  <ul className="mt-4 list-disc space-y-2 pl-6 leading-7">
                    {list.map((item) => (
                      <li key={item}>
                        <InlineText text={item} />
                      </li>
                    ))}
                  </ul>
                )}
                {code && (
                  <pre className="mt-4 overflow-x-auto rounded-[10px] bg-panel-raised p-4 font-mono text-sm leading-6 text-panel-text">
                    <code>{code}</code>
                  </pre>
                )}
                {paragraphs.map((paragraph) => (
                  <p key={paragraph} className="mt-4 leading-7 text-pretty">
                    <InlineText text={paragraph} />
                  </p>
                ))}
              </section>
            ))}

            <section className="mt-12">
              <h2 className="text-2xl font-semibold tracking-[-0.01em]">Common questions</h2>
              {article.faq.map(({ question, answer }) => (
                <div key={question} className="mt-6">
                  <h3 className="text-lg font-medium">{question}</h3>
                  <p className="mt-2 leading-7 text-muted-foreground">
                    <InlineText text={answer} />
                  </p>
                </div>
              ))}
            </section>

            <section className="mt-12 border-t pt-8">
              <h2 className="text-lg font-semibold">More from {siteConfig.name}</h2>
              <ul className="mt-4 space-y-2">
                {others.map((entry) => (
                  <li key={entry.slug}>
                    <Link href={articlePath(entry)} className="text-(--link) underline underline-offset-4">
                      {entry.heading}
                    </Link>
                  </li>
                ))}
                <li>
                  <Link href="/#install" className="text-(--link) underline underline-offset-4">
                    Install {siteConfig.name}
                  </Link>
                </li>
              </ul>
            </section>
          </article>
        </main>

        <Footer />
      </div>
    </GazeArea>
  );
}
