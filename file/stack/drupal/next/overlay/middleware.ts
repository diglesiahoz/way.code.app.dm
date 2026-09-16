import { auth } from "@/auth"
import { routing } from "@/i18n/routing"
import createMiddleware from "next-intl/middleware"
import { NextResponse } from "next/server"

const intlMiddleware = createMiddleware(routing)

function localeFromPath(pathname: string): string {
  const segment = pathname.split("/")[1]
  return routing.locales.includes(segment as "en" | "es")
    ? segment
    : routing.defaultLocale
}

function stripLocale(pathname: string) {
  for (const locale of routing.locales) {
    if (pathname === `/${locale}` || pathname.startsWith(`/${locale}/`)) {
      return pathname.slice(locale.length + 1) || "/"
    }
  }
  return pathname
}

export default auth((req) => {
  const pathname = req.nextUrl.pathname
  const pathWithoutLocale = stripLocale(pathname)
  const locale = localeFromPath(pathname)

  if (
    pathWithoutLocale === "/dashboard" ||
    pathWithoutLocale.startsWith("/dashboard/")
  ) {
    if (!req.auth) {
      const login = new URL(`/${locale}/login`, req.nextUrl.origin)
      login.searchParams.set("callbackUrl", pathname)
      return NextResponse.redirect(login)
    }
  }

  return intlMiddleware(req)
})

export const config = {
  matcher: ["/((?!api|_next|_vercel|.*\\..*).*)"],
}
