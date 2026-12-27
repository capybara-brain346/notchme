import Link from "next/link";

const linkPattern = /\[([^\]]+)\]\((\/[^)\s]*)\)/g;

/** Plain text with internal links written as [words](/path). */
export function InlineText({ text }: { text: string }) {
  const parts = [];
  let last = 0;

  for (const match of text.matchAll(linkPattern)) {
    const [whole, words, href] = match;
    parts.push(text.slice(last, match.index));
    parts.push(
      <Link key={match.index} href={href} className="text-(--link) underline underline-offset-4">
        {words}
      </Link>,
    );
    last = match.index + whole.length;
  }

  parts.push(text.slice(last));
  return <>{parts}</>;
}

/** The same text without the link syntax, for metadata and structured data. */
export const plainText = (text: string) => text.replace(linkPattern, "$1");
