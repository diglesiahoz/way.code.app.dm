import { NextDrupal } from "next-drupal"

/**
 * Dual URL:
 * - DRUPAL_BASE_URL → SSR fetch inside Docker (http + www network alias)
 * - NEXT_PUBLIC_DRUPAL_BASE_URL → browser / absolute URLs (https via Traefik)
 *
 * Preview/machine credentials (*.preview.*) are optional for revalidate helpers.
 * User Bearer tokens come from Auth.js session (see getDrupalForUser).
 */
const baseUrl = (process.env.DRUPAL_BASE_URL ||
  process.env.NEXT_PUBLIC_DRUPAL_BASE_URL) as string

const previewClientId = (process.env.DRUPAL_PREVIEW_CLIENT_ID ||
  process.env.DRUPAL_CLIENT_ID) as string | undefined
const previewClientSecret = (process.env.DRUPAL_PREVIEW_CLIENT_SECRET ||
  process.env.DRUPAL_CLIENT_SECRET) as string | undefined

const options: ConstructorParameters<typeof NextDrupal>[1] = {}

if (previewClientId && previewClientSecret) {
  options.auth = {
    clientId: previewClientId,
    clientSecret: previewClientSecret,
  }
}

export const drupal = new NextDrupal(baseUrl, options)

/** Drupal client authenticated as the end-user (Authorization Code token). */
export function getDrupalForUser(accessToken: string) {
  return new NextDrupal(baseUrl, {
    auth: {
      access_token: accessToken,
      token_type: "Bearer",
    },
    withAuth: true,
  })
}
