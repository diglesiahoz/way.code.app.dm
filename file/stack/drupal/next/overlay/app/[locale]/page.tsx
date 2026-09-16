import { ArticleTeaser } from "@/components/drupal/ArticleTeaser"
import { drupal } from "@/lib/drupal"
import { getTranslations, setRequestLocale } from "next-intl/server"
import type { Metadata } from "next"
import type { DrupalNode } from "next-drupal"

export async function generateMetadata({
  params,
}: {
  params: Promise<{ locale: string }>
}): Promise<Metadata> {
  const { locale } = await params
  const t = await getTranslations({ locale, namespace: "Home" })
  return { description: t("description") }
}

export default async function Home({
  params,
}: {
  params: Promise<{ locale: string }>
}) {
  const { locale } = await params
  setRequestLocale(locale)
  const t = await getTranslations("Home")

  // Only request fields that exist on the minimal article bundle.
  // (Standard-profile field_image is optional and often absent.)
  const nodes = await drupal.getResourceCollection<DrupalNode[]>(
    "node--article",
    {
      params: {
        "filter[status]": 1,
        "fields[node--article]": "title,path,uid,created",
        include: "uid",
        sort: "-created",
      },
      // Avoid long-lived stale empty responses after content changes.
      cache: "no-store",
    }
  )

  return (
    <>
      <h1 className="mb-10 text-6xl font-black">{t("title")}</h1>
      {nodes?.length ? (
        nodes.map((node) => (
          <div key={node.id}>
            <ArticleTeaser node={node} />
            <hr className="my-20" />
          </div>
        ))
      ) : (
        <p className="py-4">{t("empty")}</p>
      )}
    </>
  )
}
