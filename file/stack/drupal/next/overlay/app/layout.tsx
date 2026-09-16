import type { ReactNode } from "react"

/**
 * Root layout required by Next.js. Locale-specific <html> lives under [locale].
 */
export default function RootLayout({ children }: { children: ReactNode }) {
  return children
}
