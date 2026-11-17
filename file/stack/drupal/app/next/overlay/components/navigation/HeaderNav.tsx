import { auth } from "@/auth"
import { LanguageSwitcher } from "@/components/navigation/LanguageSwitcher"
import { Link } from "@/i18n/navigation"
import { getTranslations } from "next-intl/server"

export async function HeaderNav() {
  const session = await auth()
  const t = await getTranslations("Nav")

  return (
    <header className="flex flex-col gap-4 py-4 md:items-center md:justify-between md:py-6 md:flex-row">
      <Link href="/" className="text-2xl no-underline font-black">
        {t("home")}
      </Link>
      <nav className="flex flex-wrap items-center gap-4 text-sm">
        {session?.user ? (
          <>
            <Link href="/dashboard" className="underline">
              {t("dashboard")}
            </Link>
            <span className="text-gray-500">{session.user.name}</span>
          </>
        ) : (
          <Link href="/login" className="underline">
            {t("signIn")}
          </Link>
        )}
        <LanguageSwitcher />
      </nav>
    </header>
  )
}
