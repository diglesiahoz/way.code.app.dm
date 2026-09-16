#!/usr/bin/env sh
set -e
echo ======================== Info
echo "Running from user: $(whoami)"
echo "Running from path: $(pwd)"
echo "NPM version: $(npm -v)"
echo "NPX version: $(npx -v)"
echo ======================== Print environment
printenv | sort
echo ======================== Install packages
# Scaffold once (keep deployed .env from stack template)
if [ ! -f "$(pwd)/package.json" ]; then
  npx --yes create-next-app -e https://github.com/chapter-three/next-drupal-basic-starter next-drupal-basic-starter
  if [ -f "$(pwd)/.env" ]; then
    cp "$(pwd)/.env" /tmp/next.env.preserve
  fi
  cp -a "$(pwd)/next-drupal-basic-starter/." "$(pwd)/" && rm -rf "$(pwd)/next-drupal-basic-starter"
  if [ -f /tmp/next.env.preserve ]; then
    cp /tmp/next.env.preserve "$(pwd)/.env"
  fi
fi

# Apply stack overlay (auth, login, dashboard, lib/drupal.ts, …)
if [ -d "$(pwd)/overlay" ]; then
  cp -a "$(pwd)/overlay/." "$(pwd)/"
  echo "Applied next/overlay"
fi

# Auth.js + next-intl (UI i18n)
if ! npm ls next-auth >/dev/null 2>&1; then
  npm install next-auth@beta --no-fund --no-audit
fi
if ! npm ls next-intl >/dev/null 2>&1; then
  npm install next-intl --no-fund --no-audit
fi

# Move starter pages under [locale] once (next-intl App Router)
mkdir -p "$(pwd)/app/[locale]"
if [ -f "$(pwd)/app/page.tsx" ] && [ ! -f "$(pwd)/app/[locale]/page.tsx" ]; then
  mv "$(pwd)/app/page.tsx" "$(pwd)/app/[locale]/page.tsx"
fi
if [ -d "$(pwd)/app/[...slug]" ] && [ ! -d "$(pwd)/app/[locale]/[...slug]" ]; then
  mv "$(pwd)/app/[...slug]" "$(pwd)/app/[locale]/[...slug]"
fi
# Drop non-localized / superseded routes (overlay owns [locale] home, login, dashboard)
rm -rf "$(pwd)/app/login" "$(pwd)/app/dashboard"
# Stale root home from starter must not shadow next-intl (and may still request field_image)
if [ -f "$(pwd)/app/[locale]/page.tsx" ] && [ -f "$(pwd)/app/page.tsx" ]; then
  rm -f "$(pwd)/app/page.tsx"
  echo "Removed stale app/page.tsx (locale home wins)"
fi

# Preserve secrets written by headless_setup (AUTH_*, DRUPAL_* credentials)
PRESERVE_ENV_LOCAL=""
if [ -f "$(pwd)/.env.local" ]; then
  PRESERVE_ENV_LOCAL="$(pwd)/.env.local.bak"
  cp "$(pwd)/.env.local" "$PRESERVE_ENV_LOCAL"
fi

# Runtime Drupal URLs for SSR / browser + Auth.js host
if [ -n "${APPSETTING_SERVICE_WWW_DOMAIN}" ]; then
  cat > "$(pwd)/.env.local" <<EOF
DRUPAL_BASE_URL=http://${APPSETTING_SERVICE_WWW_DOMAIN}
DRUPAL_AUTH_URL=https://${APPSETTING_SERVICE_WWW_DOMAIN}
NEXT_PUBLIC_DRUPAL_BASE_URL=https://${APPSETTING_SERVICE_WWW_DOMAIN}
NEXT_IMAGE_DOMAIN=${APPSETTING_SERVICE_WWW_DOMAIN}
AUTH_URL=https://${APPSETTING_SERVICE_NEXT_DOMAIN:-localhost:3000}
AUTH_TRUST_HOST=true
EOF
elif [ -n "${APPSETTING_SERVICE_WWW_HOST}" ]; then
  cat > "$(pwd)/.env.local" <<EOF
DRUPAL_BASE_URL=http://${APPSETTING_SERVICE_WWW_HOST}
DRUPAL_AUTH_URL=http://${APPSETTING_SERVICE_WWW_HOST}
NEXT_PUBLIC_DRUPAL_BASE_URL=http://${APPSETTING_SERVICE_WWW_HOST}
NEXT_IMAGE_DOMAIN=${APPSETTING_SERVICE_WWW_HOST}
AUTH_TRUST_HOST=true
EOF
fi

if [ -n "$PRESERVE_ENV_LOCAL" ] && [ -f "$PRESERVE_ENV_LOCAL" ] && [ -f "$(pwd)/.env.local" ]; then
  for KEY in \
    AUTH_SECRET AUTH_DRUPAL_ID AUTH_DRUPAL_SECRET \
    DRUPAL_PREVIEW_CLIENT_ID DRUPAL_PREVIEW_CLIENT_SECRET \
    DRUPAL_CLIENT_ID DRUPAL_CLIENT_SECRET \
    DRUPAL_REVALIDATE_SECRET DRUPAL_PREVIEW_SECRET
  do
    VAL=$(grep -E "^${KEY}=" "$PRESERVE_ENV_LOCAL" | cut -d= -f2- || true)
    if [ -n "$VAL" ]; then
      # Drop any stub of the same key written above, then append preserved value
      grep -v -E "^${KEY}=" "$(pwd)/.env.local" > "$(pwd)/.env.local.tmp" || true
      mv "$(pwd)/.env.local.tmp" "$(pwd)/.env.local"
      echo "${KEY}=${VAL}" >> "$(pwd)/.env.local"
    fi
  done
  rm -f "$PRESERVE_ENV_LOCAL"
  echo "Merged secrets into .env.local"
fi

if [ -n "${APPSETTING_SERVICE_WWW_DOMAIN}" ]; then
  echo "Wrote .env.local → DRUPAL_BASE_URL=http://${APPSETTING_SERVICE_WWW_DOMAIN}"
fi

npm install
echo ======================== Run app
if [ "$APPSETTING_DEV" = "true" ]; then
  npm run dev
else
  npm run build && npm run start
fi
