import NextAuth from "next-auth"
import Credentials from "next-auth/providers/credentials"

/**
 * BFF login: the browser only talks to Next.
 * Next (server) exchanges username/password with Drupal over the private network
 * using OAuth2 Resource Owner Password Credentials + refresh_token.
 *
 * Channel client: {product}.web.{env} (AUTH_DRUPAL_ID / AUTH_DRUPAL_SECRET).
 */
const drupalBaseUrl = (
  process.env.DRUPAL_BASE_URL ||
  process.env.DRUPAL_AUTH_URL ||
  ""
).replace(/\/$/, "")

type DrupalTokenResponse = {
  token_type: string
  expires_in: number
  access_token: string
  refresh_token?: string
}

type DrupalUserInfo = {
  sub?: string
  preferred_username?: string
  name?: string
  email?: string
  mail?: string
}

async function requestDrupalToken(
  body: Record<string, string>
): Promise<DrupalTokenResponse> {
  const clientId = process.env.AUTH_DRUPAL_ID
  const clientSecret = process.env.AUTH_DRUPAL_SECRET
  if (!drupalBaseUrl || !clientId || !clientSecret) {
    throw new Error("Missing Drupal auth configuration")
  }

  const res = await fetch(`${drupalBaseUrl}/oauth/token`, {
    method: "POST",
    headers: {
      "Content-Type": "application/x-www-form-urlencoded",
      Accept: "application/json",
    },
    body: new URLSearchParams({
      client_id: clientId,
      client_secret: clientSecret,
      ...body,
    }),
    cache: "no-store",
  })

  const data = (await res.json().catch(() => ({}))) as DrupalTokenResponse & {
    error?: string
    message?: string
  }

  if (!res.ok || !data.access_token) {
    throw new Error(data.error || data.message || "invalid_credentials")
  }

  return data
}

async function fetchDrupalProfile(
  accessToken: string,
  fallbackUsername: string
): Promise<{ id: string; name: string; email: string | null }> {
  // Prefer userinfo when OIDC is enabled; fall back to JSON:API by name.
  try {
    const res = await fetch(`${drupalBaseUrl}/oauth/userinfo`, {
      headers: {
        Authorization: `Bearer ${accessToken}`,
        Accept: "application/json",
      },
      cache: "no-store",
    })
    if (res.ok) {
      const profile = (await res.json()) as DrupalUserInfo
      return {
        id: String(profile.sub || fallbackUsername),
        name:
          profile.name ||
          profile.preferred_username ||
          fallbackUsername,
        email: profile.email || profile.mail || null,
      }
    }
  } catch {
    // ignore and fall through
  }

  try {
    const url = new URL(`${drupalBaseUrl}/jsonapi/user/user`)
    url.searchParams.set("filter[name][value]", fallbackUsername)
    url.searchParams.set("fields[user--user]", "display_name,mail,name")
    const res = await fetch(url, {
      headers: {
        Authorization: `Bearer ${accessToken}`,
        Accept: "application/vnd.api+json",
      },
      cache: "no-store",
    })
    if (res.ok) {
      const json = (await res.json()) as {
        data?: Array<{
          id: string
          attributes?: { display_name?: string; mail?: string; name?: string }
        }>
      }
      const row = json.data?.[0]
      if (row) {
        return {
          id: row.id,
          name:
            row.attributes?.display_name ||
            row.attributes?.name ||
            fallbackUsername,
          email: row.attributes?.mail || null,
        }
      }
    }
  } catch {
    // ignore
  }

  return { id: fallbackUsername, name: fallbackUsername, email: null }
}

export const { handlers, auth, signIn, signOut } = NextAuth({
  providers: [
    Credentials({
      id: "credentials",
      name: "Credentials",
      credentials: {
        username: { label: "Usuario", type: "text" },
        password: { label: "Contraseña", type: "password" },
      },
      async authorize(credentials) {
        const username = credentials?.username?.toString().trim()
        const password = credentials?.password?.toString()
        if (!username || !password) {
          return null
        }

        try {
          const tokens = await requestDrupalToken({
            grant_type: "password",
            username,
            password,
            scope: "authenticated",
          })
          const profile = await fetchDrupalProfile(
            tokens.access_token,
            username
          )

          return {
            id: profile.id,
            name: profile.name,
            email: profile.email,
            accessToken: tokens.access_token,
            refreshToken: tokens.refresh_token,
            expiresAt: Math.floor(Date.now() / 1000) + (tokens.expires_in || 3600),
          }
        } catch {
          // Generic failure — do not leak whether the user exists.
          return null
        }
      },
    }),
  ],
  session: {
    strategy: "jwt",
    // Keep Next session aligned with refresh window (14d consumer default).
    maxAge: 60 * 60 * 24 * 14,
  },
  pages: {
    signIn: "/en/login",
  },
  callbacks: {
    async jwt({ token, user }) {
      if (user) {
        token.accessToken = user.accessToken
        token.refreshToken = user.refreshToken
        token.expiresAt = user.expiresAt
        token.error = undefined
        return token
      }

      const expiresAt = token.expiresAt as number | undefined
      // Renew one minute before expiry.
      if (expiresAt && Date.now() < expiresAt * 1000 - 60_000) {
        return token
      }

      if (!token.refreshToken) {
        return { ...token, error: "RefreshTokenError" }
      }

      try {
        const tokens = await requestDrupalToken({
          grant_type: "refresh_token",
          refresh_token: String(token.refreshToken),
          scope: "authenticated",
        })
        return {
          ...token,
          accessToken: tokens.access_token,
          refreshToken: tokens.refresh_token ?? token.refreshToken,
          expiresAt:
            Math.floor(Date.now() / 1000) + (tokens.expires_in || 3600),
          error: undefined,
        }
      } catch {
        return { ...token, error: "RefreshTokenError" }
      }
    },
    async session({ session, token }) {
      return {
        ...session,
        accessToken: token.accessToken as string | undefined,
        error: token.error as string | undefined,
      }
    },
  },
  trustHost: true,
})
