"use client"

import { LoginSpinner } from "@/components/auth/LoginSpinner"
import { useTranslations } from "next-intl"
import { useFormStatus } from "react-dom"

function SubmitButton() {
  const t = useTranslations("Login")
  const { pending } = useFormStatus()

  return (
    <button
      type="submit"
      disabled={pending}
      aria-busy={pending}
      className="relative flex items-center justify-center w-full gap-2 px-6 py-3 font-semibold text-white bg-black rounded hover:bg-gray-800 disabled:opacity-70 disabled:cursor-wait"
    >
      {pending ? (
        <>
          <LoginSpinner className="w-5 h-5 text-white" />
          <span>{t("submitting")}</span>
        </>
      ) : (
        <span>{t("submit")}</span>
      )}
    </button>
  )
}

function PendingOverlay() {
  const t = useTranslations("Login")
  const { pending } = useFormStatus()
  if (!pending) return null

  return (
    <div
      className="absolute inset-0 z-10 flex flex-col items-center justify-center gap-3 rounded bg-white/80 backdrop-blur-[1px]"
      role="status"
      aria-live="polite"
    >
      <LoginSpinner className="w-10 h-10 text-black" />
      <span className="text-sm font-medium text-gray-700">
        {t("validating")}
      </span>
    </div>
  )
}

export function LoginForm({
  action,
  error,
}: {
  action: (formData: FormData) => void | Promise<void>
  error?: "credentials" | "generic" | null
}) {
  const t = useTranslations("Login")

  return (
    <form action={action} className="relative space-y-5">
      <PendingOverlay />

      {error === "credentials" ? (
        <p className="text-red-600" role="alert">
          {t("errorCredentials")}
        </p>
      ) : null}
      {error === "generic" ? (
        <p className="text-red-600" role="alert">
          {t("errorGeneric")}
        </p>
      ) : null}

      <div>
        <label htmlFor="username" className="block mb-1.5 text-sm font-medium">
          {t("username")}
        </label>
        <input
          id="username"
          name="username"
          type="text"
          autoComplete="username"
          required
          className="w-full px-3 py-2.5 border border-gray-300 rounded focus:outline-none focus:ring-2 focus:ring-black/20 focus:border-black"
        />
      </div>

      <div>
        <label htmlFor="password" className="block mb-1.5 text-sm font-medium">
          {t("password")}
        </label>
        <input
          id="password"
          name="password"
          type="password"
          autoComplete="current-password"
          required
          className="w-full px-3 py-2.5 border border-gray-300 rounded focus:outline-none focus:ring-2 focus:ring-black/20 focus:border-black"
        />
      </div>

      <SubmitButton />
    </form>
  )
}
