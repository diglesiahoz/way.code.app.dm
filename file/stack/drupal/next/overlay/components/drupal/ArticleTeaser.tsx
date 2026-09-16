import { Link } from "@/components/navigation/Link"
import { formatDate } from "@/lib/utils"
import type { DrupalNode } from "next-drupal"

interface ArticleTeaserProps {
  node: DrupalNode
}

function nodeHref(node: DrupalNode): string {
  const alias = node.path?.alias
  if (alias) return alias
  const nid = node.drupal_internal__nid
  return nid ? `/node/${nid}` : "/"
}

export function ArticleTeaser({ node, ...props }: ArticleTeaserProps) {
  const href = nodeHref(node)

  return (
    <article {...props}>
      <Link href={href} className="no-underline hover:text-blue-600">
        <h2 className="mb-4 text-4xl font-bold">{node.title}</h2>
      </Link>
      <div className="mb-4 text-gray-600">
        {node.uid?.display_name ? (
          <span>
            Posted by{" "}
            <span className="font-semibold">{node.uid.display_name}</span>
          </span>
        ) : null}
        {node.created ? <span> - {formatDate(node.created)}</span> : null}
      </div>
      <Link
        href={href}
        className="inline-flex items-center px-6 py-2 border border-gray-600 rounded-full hover:bg-gray-100"
      >
        Read article
        <svg
          viewBox="0 0 24 24"
          fill="none"
          stroke="currentColor"
          strokeWidth="2"
          strokeLinecap="round"
          strokeLinejoin="round"
          className="w-4 h-4 ml-2"
        >
          <path d="M5 12h14M12 5l7 7-7 7" />
        </svg>
      </Link>
    </article>
  )
}
