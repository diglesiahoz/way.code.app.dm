import { auth, signIn } from "@/auth"
import { LoginForm } from "@/components/auth/LoginForm"
import { AuthError } from "next-auth"
import { getTranslations, setRequestLocale } from "next-intl/server"
import { redirect } from "next/navigation"

export default async function LoginPage({
  params,
  searchParams,
}: {
  params: Promise<{ locale: string }>
  searchParams: Promise<{ callbackUrl?: string; error?: string }>
}) {
  const { locale } = await params
  setRequestLocale(locale)

  const session = await auth()
  const query = await searchParams
  const safeCallback = query.callbackUrl || `/${locale}/dashboard`

  if (session?.user && !session.error) {
    redirect(safeCallback)
  }

  const t = await getTranslations("Login")
  const error =
    query.error === "CredentialsSignin"
      ? "credentials"
      : query.error
        ? "generic"
        : null

  async function loginAction(formData: FormData) {
    "use server"
    const username = String(formData.get("username") || "").trim()
    const password = String(formData.get("password") || "")
    try {
      await signIn("credentials", {
        username,
        password,
        redirectTo: safeCallback,
      })
    } catch (err) {
      if (err instanceof AuthError) {
        redirect(
          `/${locale}/login?error=CredentialsSignin&callbackUrl=${encodeURIComponent(safeCallback)}`
        )
      }
      throw err
    }
  }

  return (
    <div className="max-w-md mx-auto py-16">
      <h1 className="mb-3 text-4xl font-black tracking-tight">{t("title")}</h1>
      <p className="mb-8 text-gray-600">{t("intro")}</p>
      <LoginForm action={loginAction} error={error} />
      <p className="mt-8 text-sm text-gray-500">
        {t("demoHint", { username: "app.user", password: "appuser" })}
      </p>
    </div>
  )
}
