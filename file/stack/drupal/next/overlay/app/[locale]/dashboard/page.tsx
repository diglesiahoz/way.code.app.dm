import { auth, signOut } from "@/auth"
import { getDrupalForUser } from "@/lib/drupal"
import { Link } from "@/i18n/navigation"
import { getTranslations, setRequestLocale } from "next-intl/server"
import type { Metadata } from "next"
import type { DrupalNode } from "next-drupal"
import { redirect } from "next/navigation"

export async function generateMetadata({
  params,
}: {
  params: Promise<{ locale: string }>
}): Promise<Metadata> {
  const { locale } = await params
  const t = await getTranslations({ locale, namespace: "Dashboard" })
  return { title: t("title") }
}

export default async function DashboardPage({
  params,
}: {
  params: Promise<{ locale: string }>
}) {
  const { locale } = await params
  setRequestLocale(locale)

  const t = await getTranslations("Dashboard")
  const session = await auth()
  if (!session?.user) {
    redirect(
      `/${locale}/login?callbackUrl=${encodeURIComponent(`/${locale}/dashboard`)}`
    )
  }

  let privateNodes: DrupalNode[] = []
  let loadError: string | null = null

  if (session.accessToken) {
    try {
      const client = getDrupalForUser(session.accessToken)
      // Published documents; JSON:API + dm_content_access filter to owner (or view-any role).
      privateNodes = await client.getResourceCollection<DrupalNode[]>(
        "node--document",
        {
          params: {
            "filter[status]": 1,
            "fields[node--document]": "title,path,created,status",
            sort: "-created",
          },
          cache: "no-store",
        }
      )
    } catch (e) {
      loadError = e instanceof Error ? e.message : t("loadError")
    }
  }

  const emailSuffix = session.user.email ? ` (${session.user.email})` : ""

  return (
    <div>
      <div className="flex items-start justify-between gap-4 mb-10">
        <div>
          <h1 className="text-5xl font-black">{t("title")}</h1>
          <p className="mt-2 text-gray-600">
            {t("intro", {
              name: session.user.name || session.user.email || "",
              email: emailSuffix,
            })}
          </p>
        </div>
        <form
          action={async () => {
            "use server"
            await signOut({ redirectTo: `/${locale}` })
          }}
        >
          <button
            type="submit"
            className="px-4 py-2 text-sm border border-gray-400 rounded hover:bg-gray-100"
          >
            {t("signOut")}
          </button>
        </form>
      </div>

      <nav className="flex flex-wrap gap-4 mb-10 text-sm">
        <Link className="underline" href="/dashboard">
          {t("overview")}
        </Link>
        <span className="text-gray-400">{t("profileSoon")}</span>
        <span className="text-gray-400">{t("ordersSoon")}</span>
        <span className="text-gray-400">{t("documentsSoon")}</span>
      </nav>

      <section className="mb-12">
        <h2 className="mb-4 text-2xl font-bold">{t("privateDocs")}</h2>
        <p className="mb-4 text-gray-600">{t("privateDocsIntro")}</p>
        {loadError ? (
          <p className="text-red-600">{loadError}</p>
        ) : !session.accessToken ? (
          <p className="text-amber-700">{t("missingToken")}</p>
        ) : privateNodes?.length ? (
          <ul className="space-y-3">
            {privateNodes.map((node) => (
              <li
                key={node.id}
                className="p-4 border border-gray-200 rounded bg-gray-50"
              >
                <div className="font-semibold">{node.title}</div>
                <div className="text-sm text-gray-500">
                  {node.status ? t("published") : t("unpublished")} ·{" "}
                  {node.created
                    ? new Date(node.created).toLocaleString(locale)
                    : null}
                </div>
              </li>
            ))}
          </ul>
        ) : (
          <p className="text-gray-500">{t("empty")}</p>
        )}
      </section>
    </div>
  )
}
