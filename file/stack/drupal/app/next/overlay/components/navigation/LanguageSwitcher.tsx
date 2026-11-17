"use client"

import { usePathname, useRouter } from "@/i18n/navigation"
import { routing, type AppLocale } from "@/i18n/routing"
import { useLocale, useTranslations } from "next-intl"
import {
  useEffect,
  useId,
  useRef,
  useState,
  type ComponentType,
} from "react"

function FlagGb({ className }: { className?: string }) {
  return (
    <svg
      className={className}
      viewBox="0 0 60 40"
      xmlns="http://www.w3.org/2000/svg"
      aria-hidden="true"
    >
      <rect width="60" height="40" fill="#012169" />
      <path d="M0 0 L60 40 M60 0 L0 40" stroke="#fff" strokeWidth="8" />
      <path d="M0 0 L60 40 M60 0 L0 40" stroke="#C8102E" strokeWidth="5" />
      <path d="M30 0 V40 M0 20 H60" stroke="#fff" strokeWidth="14" />
      <path d="M30 0 V40 M0 20 H60" stroke="#C8102E" strokeWidth="8" />
    </svg>
  )
}

function FlagEs({ className }: { className?: string }) {
  return (
    <svg
      className={className}
      viewBox="0 0 60 40"
      xmlns="http://www.w3.org/2000/svg"
      aria-hidden="true"
    >
      <rect width="60" height="40" fill="#AA151B" />
      <rect y="10" width="60" height="20" fill="#F1BF00" />
    </svg>
  )
}

const LOCALES: Record<
  AppLocale,
  {
    label: string
    short: string
    Flag: ComponentType<{ className?: string }>
  }
> = {
  en: { label: "English", short: "EN", Flag: FlagGb },
  es: { label: "Español", short: "ES", Flag: FlagEs },
}

export function LanguageSwitcher() {
  const t = useTranslations("Nav")
  const locale = useLocale() as AppLocale
  const pathname = usePathname()
  const router = useRouter()
  const [open, setOpen] = useState(false)
  const rootRef = useRef<HTMLDivElement>(null)
  const listId = useId()
  const current = LOCALES[locale] ?? LOCALES.en
  const CurrentFlag = current.Flag

  useEffect(() => {
    if (!open) return

    function onPointerDown(event: MouseEvent) {
      if (!rootRef.current?.contains(event.target as Node)) {
        setOpen(false)
      }
    }

    function onKeyDown(event: KeyboardEvent) {
      if (event.key === "Escape") setOpen(false)
    }

    document.addEventListener("mousedown", onPointerDown)
    document.addEventListener("keydown", onKeyDown)
    return () => {
      document.removeEventListener("mousedown", onPointerDown)
      document.removeEventListener("keydown", onKeyDown)
    }
  }, [open])

  function selectLocale(next: AppLocale) {
    setOpen(false)
    if (next === locale) return
    router.replace(pathname, { locale: next })
  }

  return (
    <div ref={rootRef} className="relative z-20 inline-block text-sm">
      <button
        type="button"
        className="inline-flex items-center gap-2 px-2.5 py-1.5 border border-gray-300 rounded bg-white hover:bg-gray-50"
        aria-label={t("language")}
        aria-haspopup="listbox"
        aria-expanded={open}
        aria-controls={listId}
        onClick={() => setOpen((value) => !value)}
      >
        <CurrentFlag className="w-5 h-3.5 rounded-[2px] ring-1 ring-black/10 shrink-0" />
        <span className="font-medium text-gray-800">{current.short}</span>
        <svg
          className={`w-3.5 h-3.5 text-gray-500 transition-transform ${open ? "rotate-180" : ""}`}
          viewBox="0 0 20 20"
          fill="currentColor"
          aria-hidden="true"
        >
          <path
            fillRule="evenodd"
            d="M5.23 7.21a.75.75 0 011.06.02L10 11.17l3.71-3.94a.75.75 0 111.08 1.04l-4.25 4.5a.75.75 0 01-1.08 0l-4.25-4.5a.75.75 0 01.02-1.06z"
            clipRule="evenodd"
          />
        </svg>
      </button>

      {open ? (
        <ul
          id={listId}
          role="listbox"
          aria-label={t("language")}
          className="absolute left-0 top-full z-30 mt-1 min-w-[10.5rem] overflow-hidden rounded border border-gray-200 bg-white py-1 shadow-md"
        >
          {routing.locales.map((code) => {
            const item = LOCALES[code]
            const Flag = item.Flag
            const selected = code === locale
            return (
              <li key={code} role="option" aria-selected={selected}>
                <button
                  type="button"
                  className={`flex w-full items-center gap-2.5 px-3 py-2 text-left hover:bg-gray-50 ${
                    selected ? "bg-gray-50 font-medium" : ""
                  }`}
                  onClick={() => selectLocale(code)}
                >
                  <Flag className="w-5 h-3.5 rounded-[2px] ring-1 ring-black/10 shrink-0" />
                  <span className="text-gray-800">{item.label}</span>
                  <span className="ml-auto text-xs text-gray-400">
                    {item.short}
                  </span>
                </button>
              </li>
            )
          })}
        </ul>
      ) : null}
    </div>
  )
}
