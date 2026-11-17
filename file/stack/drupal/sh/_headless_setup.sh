#!/bin/bash
# Bootstrap Drupal headless ↔ front: OAuth keys, scopes, web+preview consumers,
# Next site, private demo content, app/next/.env.local
# Usage: common.sh headless_setup

set -euo pipefail

if [ -z "${APPSETTING_SERVICE_NEXT_HOST:-}" ] && [ -z "${APPSETTING_SERVICE_NEXT_DOMAIN:-}" ]; then
  warning "Skip headless_setup: servicio next no definido en el perfil"
  exit 0
fi

WWW_DOMAIN="${APPSETTING_SERVICE_WWW_DOMAIN:-}"
NEXT_DOMAIN="${APPSETTING_SERVICE_NEXT_DOMAIN:-}"
APP_ENV="${APPSETTING_ENV:-local}"
# Technology-agnostic product id (tag preferred; no framework names)
PRODUCT="${APPSETTING_TAG:-${APPSETTING_KEY:-app}}"
PRODUCT=$(echo "$PRODUCT" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9._-]/-/g')

if [ -n "${APPSETTING_SERVICE_WWW_TARGET:-}" ] && [ -d "${APPSETTING_SERVICE_WWW_TARGET}/app/next" ]; then
  PROJECT_ROOT="${APPSETTING_SERVICE_WWW_TARGET}"
elif [ -n "${APPSETTING_ROOT:-}" ] && [ -d "${APPSETTING_ROOT}/app/next" ]; then
  PROJECT_ROOT="${APPSETTING_ROOT}"
else
  # common.sh sets CURRENT_SCRIPT_PATH to …/sh
  PROJECT_ROOT="$(dirname "$CURRENT_SCRIPT_PATH")"
fi
NEXT_DIR="${PROJECT_ROOT}/app/next"
DRUSH="./vendor/bin/drush"
SITE_ID="front"

# Channel-oriented client ids (not coupled to Next/Angular/…)
WEB_CLIENT_ID="${PRODUCT}.web.${APP_ENV}"
PREVIEW_CLIENT_ID="${PRODUCT}.preview.${APP_ENV}"

if [ -z "$WWW_DOMAIN" ] || [ -z "$NEXT_DOMAIN" ]; then
  error "Required APPSETTING_SERVICE_WWW_DOMAIN and APPSETTING_SERVICE_NEXT_DOMAIN"
fi

cd "$DRUPAL_ROOT" || error "Cannot cd to DRUPAL_ROOT=$DRUPAL_ROOT"

# Headless deps must exist in the codebase (composer) before custom modules.
if ! ls -d "${DRUPAL_ROOT}/web/modules/contrib"/simple_oauth* >/dev/null 2>&1; then
  error "headless_setup requires drupal/simple_oauth (and consumers/next). Re-run install with profile basic/advanced on @demo.headless (packages must be composer-required)."
fi

log "Ensuring consumers + simple_oauth + dm_oauth_password + dm_content_access"
$DRUSH pm:enable consumers simple_oauth -y 2>&1 | tee -a "$LOG_FILE"
$DRUSH pm:enable dm_oauth_password dm_content_access -y 2>&1 | tee -a "$LOG_FILE"

# --- Content types (public article/page + ownership-gated document) ---
log "Ensuring node types article + page + document"
$DRUSH php:eval '
$storage = \Drupal::entityTypeManager()->getStorage("node_type");
$types = [
  "article" => ["name" => "Article", "new_revision" => TRUE, "preview_mode" => 1, "display_submitted" => TRUE],
  "page" => ["name" => "Basic page", "new_revision" => TRUE, "preview_mode" => 1, "display_submitted" => FALSE],
  "document" => ["name" => "Document", "new_revision" => TRUE, "preview_mode" => 1, "display_submitted" => TRUE],
];
foreach ($types as $id => $info) {
  if ($storage->load($id)) { print $id . ":exists\n"; continue; }
  $storage->create([
    "type" => $id,
    "name" => $info["name"],
    "new_revision" => $info["new_revision"],
    "preview_mode" => $info["preview_mode"],
    "display_submitted" => $info["display_submitted"],
  ])->save();
  print $id . ":created\n";
}
'

PRIVATE_FS="${DRUPAL_ROOT}/web/sites/default/private"
OAUTH_DIR="${PRIVATE_FS}/oauth"
mkdir -p "$OAUTH_DIR"

# --- OAuth keys ---
if [ ! -f "${OAUTH_DIR}/private.key" ] || [ ! -f "${OAUTH_DIR}/public.key" ]; then
  log "Generating Simple OAuth keys in ${OAUTH_DIR}"
  $DRUSH simple-oauth:generate-keys "${OAUTH_DIR}" -y
fi
$DRUSH -y cset simple_oauth.settings public_key "${OAUTH_DIR}/public.key"
$DRUSH -y cset simple_oauth.settings private_key "${OAUTH_DIR}/private.key"
$DRUSH -y cset simple_oauth.settings disable_openid_connect 0

# Reuse secrets from existing .env.local when present
read_env_local() {
  local key="$1"
  if [ -f "${NEXT_DIR}/.env.local" ]; then
    grep -E "^${key}=" "${NEXT_DIR}/.env.local" 2>/dev/null | cut -d= -f2- || true
  fi
}

WEB_CLIENT_SECRET=$(read_env_local AUTH_DRUPAL_SECRET)
PREVIEW_CLIENT_SECRET=$(read_env_local DRUPAL_PREVIEW_CLIENT_SECRET)
AUTH_SECRET=$(read_env_local AUTH_SECRET)
[ -z "$WEB_CLIENT_SECRET" ] && WEB_CLIENT_SECRET=$(openssl rand -base64 32 | tr -d '=/+' | cut -c1-40)
[ -z "$PREVIEW_CLIENT_SECRET" ] && PREVIEW_CLIENT_SECRET=$(openssl rand -base64 32 | tr -d '=/+' | cut -c1-40)
[ -z "$AUTH_SECRET" ] && AUTH_SECRET=$(openssl rand -base64 48 | tr -d '=/+' | cut -c1-48)

export DM_HS_WWW_DOMAIN="$WWW_DOMAIN"
export DM_HS_NEXT_DOMAIN="$NEXT_DOMAIN"
export DM_HS_SITE_ID="$SITE_ID"
export DM_HS_WEB_CLIENT_ID="$WEB_CLIENT_ID"
export DM_HS_WEB_CLIENT_SECRET="$WEB_CLIENT_SECRET"
export DM_HS_PREVIEW_CLIENT_ID="$PREVIEW_CLIENT_ID"
export DM_HS_PREVIEW_CLIENT_SECRET="$PREVIEW_CLIENT_SECRET"
export DM_HS_PRODUCT="$PRODUCT"
export DM_HS_APP_ENV="$APP_ENV"

log "Upserting scopes, consumers (${WEB_CLIENT_ID}, ${PREVIEW_CLIENT_ID}), next_site, ownership demo documents"
SETUP_OUT=$($DRUSH php:eval '
use Drupal\Component\Utility\Crypt;
use Drupal\next\Entity\NextEntityTypeConfig;
use Drupal\next\Entity\NextSite;
use Drupal\simple_oauth\Entity\Oauth2Scope;
use Drupal\user\Entity\Role;
use Drupal\user\Entity\User;
use Drupal\node\Entity\Node;

$www_domain = getenv("DM_HS_WWW_DOMAIN");
$next_domain = getenv("DM_HS_NEXT_DOMAIN");
$site_id = getenv("DM_HS_SITE_ID");
$web_client_id = getenv("DM_HS_WEB_CLIENT_ID");
$web_client_secret = getenv("DM_HS_WEB_CLIENT_SECRET");
$preview_client_id = getenv("DM_HS_PREVIEW_CLIENT_ID");
$preview_client_secret = getenv("DM_HS_PREVIEW_CLIENT_SECRET");

// --- Scopes ---
$scope_defs = [
  "authenticated" => [
    "description" => "Authenticated API access (role: authenticated)",
    // password = BFF login from Next; refresh for silent renew; client_credentials for preview scope reuse.
    "grants" => ["password", "refresh_token", "client_credentials", "authorization_code"],
    "granularity_id" => "role",
    "granularity_configuration" => ["role" => "authenticated"],
  ],
];
foreach ($scope_defs as $sid => $def) {
  $grant_types = [];
  foreach ($def["grants"] as $g) {
    $grant_types[$g] = ["status" => TRUE];
  }
  $scope = \Drupal::entityTypeManager()->getStorage("oauth2_scope")->load($sid);
  $values = [
    "id" => $sid,
    "name" => $sid,
    "description" => $def["description"],
    "grant_types" => $grant_types,
    "umbrella" => FALSE,
    "granularity_id" => $def["granularity_id"],
    "granularity_configuration" => $def["granularity_configuration"],
  ];
  if ($scope) {
    foreach ($values as $k => $v) {
      if ($k !== "id") { $scope->set($k, $v); }
    }
    $scope->save();
    print "scope:updated:$sid\n";
  }
  else {
    Oauth2Scope::create($values)->save();
    print "scope:created:$sid\n";
  }
}

// Drop legacy openid scope if present (BFF password flow does not need browser OIDC).
$openid = \Drupal::entityTypeManager()->getStorage("oauth2_scope")->load("openid");
if ($openid) {
  // Keep entity but unused; no delete to avoid orphans on existing tokens.
  print "scope:kept:openid\n";
}

// --- Role + demo user for private area ---
$role_id = "customer";
if (!Role::load($role_id)) {
  Role::create([
    "id" => $role_id,
    "label" => "Customer",
  ])->save();
  print "role:created:$role_id\n";
}
$role = Role::load($role_id);
foreach ([
  "access content",
  "access user profiles",
  // Required by Simple OAuth even with automatic_authorization.
  "grant simple_oauth codes",
  // Ownership-gated documents: owners see own via dm_content_access; no "view any".
] as $perm) {
  $role->grantPermission($perm);
}
$role->save();

// Authenticated: OAuth codes (Bearer scope uses this role).
$auth_role = Role::load("authenticated");
if ($auth_role) {
  foreach ([
    "grant simple_oauth codes",
  ] as $perm) {
    if (!$auth_role->hasPermission($perm)) {
      $auth_role->grantPermission($perm);
      print "perm:granted:authenticated:$perm\n";
    }
  }
  $auth_role->save();
}

$demo_name = "app.user";
$users = \Drupal::entityTypeManager()->getStorage("user")->loadByProperties(["name" => $demo_name]);
if ($users) {
  $demo_user = reset($users);
  print "user:exists:$demo_name\n";
}
else {
  $demo_user = User::create([
    "name" => $demo_name,
    "mail" => "app.user@" . $www_domain,
    "status" => 1,
    "pass" => "appuser",
  ]);
  $demo_user->addRole($role_id);
  $demo_user->save();
  print "user:created:$demo_name\n";
}
if (!$demo_user->hasRole($role_id)) {
  $demo_user->addRole($role_id);
  $demo_user->save();
}

// Migrate legacy "private = unpublished article" → published document (ownership).
$legacy = \Drupal::entityQuery("node")
  ->accessCheck(FALSE)
  ->condition("type", "article")
  ->condition("title", "Private document", "STARTS_WITH")
  ->execute();
if ($legacy) {
  $nodes = Node::loadMultiple($legacy);
  foreach ($nodes as $node) {
    $node->delete();
  }
  print "legacy_private_articles:deleted:" . count($legacy) . "\n";
}

// Published documents owned by demo user (visibility = ownership, not draft status).
$doc_nids = \Drupal::entityQuery("node")
  ->accessCheck(FALSE)
  ->condition("type", "document")
  ->condition("uid", $demo_user->id())
  ->condition("title", "Private document", "STARTS_WITH")
  ->execute();
if (!$doc_nids) {
  foreach ([1, 2] as $i) {
    Node::create([
      "type" => "document",
      "title" => "Private document $i",
      "uid" => $demo_user->id(),
      "status" => 1,
    ])->save();
  }
  print "document_nodes:created\n";
}
else {
  // Ensure they stay published (no unpublished-as-private hack).
  foreach (Node::loadMultiple($doc_nids) as $node) {
    if (!$node->isPublished()) {
      $node->setPublished()->save();
      print "document_nodes:published:" . $node->id() . "\n";
    }
  }
  print "document_nodes:exists\n";
}

// Ensure at least one public article for the home page.
$public = \Drupal::entityQuery("node")
  ->accessCheck(FALSE)
  ->condition("type", "article")
  ->condition("status", 1)
  ->range(0, 1)
  ->execute();
if (!$public) {
  Node::create([
    "type" => "article",
    "title" => "Public article",
    "uid" => 1,
    "status" => 1,
  ])->save();
  print "public_article:created\n";
}
else {
  print "public_article:exists\n";
}

// --- Next site ---
$site_storage = \Drupal::entityTypeManager()->getStorage("next_site");
$site = $site_storage->load($site_id);
$revalidate_secret = $site ? ($site->getRevalidateSecret() ?: Crypt::randomBytesBase64(32)) : Crypt::randomBytesBase64(32);
$preview_secret = $site ? ($site->getPreviewSecret() ?: Crypt::randomBytesBase64(32)) : Crypt::randomBytesBase64(32);
$site_values = [
  "id" => $site_id,
  "label" => "Front",
  "base_url" => "https://" . $next_domain,
  "preview_url" => "https://" . $next_domain . "/api/preview",
  "preview_secret" => $preview_secret,
  "revalidate_url" => "https://" . $next_domain . "/api/revalidate",
  "revalidate_secret" => $revalidate_secret,
];
if ($site) {
  foreach ($site_values as $k => $v) {
    if ($k !== "id") { $site->set($k, $v); }
  }
  $site->save();
  print "next_site:updated\n";
}
else {
  NextSite::create($site_values)->save();
  print "next_site:created\n";
}

$etc_storage = \Drupal::entityTypeManager()->getStorage("next_entity_type_config");
foreach (["node.article", "node.document"] as $etc_id) {
  $etc = $etc_storage->load($etc_id);
  $etc_values = [
    "id" => $etc_id,
    "site_resolver" => "site_selector",
    "configuration" => ["sites" => [$site_id => $site_id]],
    "revalidator" => "path",
    "revalidator_configuration" => ["revalidate_page" => TRUE, "additional_paths" => "/\n"],
  ];
  if ($etc) {
    foreach ($etc_values as $k => $v) {
      if ($k !== "id") { $etc->set($k, $v); }
    }
    $etc->save();
    print "next_entity_type_config:updated:$etc_id\n";
  }
  else {
    NextEntityTypeConfig::create($etc_values)->save();
    print "next_entity_type_config:created:$etc_id\n";
  }
}

// --- Consumers ---
$consumer_storage = \Drupal::entityTypeManager()->getStorage("consumer");

$upsert_consumer = function (array $data) use ($consumer_storage) {
  $existing = $consumer_storage->loadByProperties(["client_id" => $data["client_id"]]);
  if ($existing) {
    $c = reset($existing);
    foreach ($data as $k => $v) {
      if ($k === "client_id") { continue; }
      if ($c->hasField($k)) { $c->set($k, $v); }
    }
    $c->save();
    print "consumer:updated:" . $data["client_id"] . "\n";
    return $c;
  }
  $c = $consumer_storage->create($data);
  $c->save();
  print "consumer:created:" . $data["client_id"] . "\n";
  return $c;
};

// Web channel (Next BFF): password + refresh. Credentials stay on the Next server.
$upsert_consumer([
  "client_id" => $web_client_id,
  "label" => "Web (" . getenv("DM_HS_PRODUCT") . ")",
  "description" => "Confidential first-party BFF client (Password + Refresh). Channel: web.",
  "is_default" => FALSE,
  "third_party" => FALSE,
  "confidential" => TRUE,
  "secret" => $web_client_secret,
  "user_id" => 1,
  "pkce" => FALSE,
  "automatic_authorization" => TRUE,
  "access_token_expiration" => 3600,
  "refresh_token_expiration" => 1209600,
  "grant_types" => ["password", "refresh_token"],
  "scopes" => ["authenticated"],
]);

// Preview / machine channel (CMS → front revalidation)
$upsert_consumer([
  "client_id" => $preview_client_id,
  "label" => "Preview (" . getenv("DM_HS_PRODUCT") . ")",
  "description" => "Machine client for preview/revalidate. Channel: preview.",
  "is_default" => FALSE,
  "third_party" => TRUE,
  "confidential" => TRUE,
  "secret" => $preview_client_secret,
  "user_id" => 1,
  "access_token_expiration" => 300,
  "refresh_token_expiration" => 1209600,
  "grant_types" => ["client_credentials"],
  "scopes" => ["authenticated"],
]);

print "REVALIDATE_SECRET=" . $revalidate_secret . "\n";
print "PREVIEW_SECRET=" . $preview_secret . "\n";
print "DEMO_USER=" . $demo_name . "\n";
' 2>&1)

echo "$SETUP_OUT" | tee -a "$LOG_FILE"

REVALIDATE_SECRET=$(echo "$SETUP_OUT" | grep '^REVALIDATE_SECRET=' | tail -1 | cut -d= -f2-)
PREVIEW_SECRET=$(echo "$SETUP_OUT" | grep '^PREVIEW_SECRET=' | tail -1 | cut -d= -f2-)
if [ -z "$REVALIDATE_SECRET" ]; then
  error "headless_setup failed to produce REVALIDATE_SECRET"
fi
[ -z "$PREVIEW_SECRET" ] && PREVIEW_SECRET="$REVALIDATE_SECRET"

# --- CORS ---
CORS_FILE="${DRUPAL_ROOT}/web/sites/default/services.headless.local.yml"
log "Writing ${CORS_FILE}"
cat > "$CORS_FILE" <<EOF
parameters:
  cors.config:
    enabled: true
    allowedHeaders:
      - '*'
    allowedMethods:
      - '*'
    allowedOrigins:
      - 'https://${NEXT_DOMAIN}'
      - 'http://${NEXT_DOMAIN}'
    allowedOriginsPatterns: []
    exposedHeaders: false
    maxAge: 1000
    supportsCredentials: true
EOF

# --- app/next/.env.local ---
mkdir -p "$NEXT_DIR"
log "Writing ${NEXT_DIR}/.env.local"
cat > "${NEXT_DIR}/.env.local" <<EOF
# Generated by dm headless_setup — do not commit secrets
# Dual Drupal URLs
DRUPAL_BASE_URL=http://${WWW_DOMAIN}
DRUPAL_AUTH_URL=https://${WWW_DOMAIN}
NEXT_PUBLIC_DRUPAL_BASE_URL=https://${WWW_DOMAIN}
NEXT_IMAGE_DOMAIN=${WWW_DOMAIN}

# Auth.js / NextAuth
AUTH_SECRET=${AUTH_SECRET}
AUTH_URL=https://${NEXT_DOMAIN}
AUTH_TRUST_HOST=true
AUTH_DRUPAL_ID=${WEB_CLIENT_ID}
AUTH_DRUPAL_SECRET=${WEB_CLIENT_SECRET}

# Preview / machine client (not user login)
DRUPAL_PREVIEW_CLIENT_ID=${PREVIEW_CLIENT_ID}
DRUPAL_PREVIEW_CLIENT_SECRET=${PREVIEW_CLIENT_SECRET}
DRUPAL_REVALIDATE_SECRET=${REVALIDATE_SECRET}
DRUPAL_PREVIEW_SECRET=${PREVIEW_SECRET}

# Legacy aliases used by next-drupal preview helpers
DRUPAL_CLIENT_ID=${PREVIEW_CLIENT_ID}
DRUPAL_CLIENT_SECRET=${PREVIEW_CLIENT_SECRET}
EOF

$DRUSH cr -y
success "Headless setup complete"
success "  Web OAuth client : ${WEB_CLIENT_ID}"
success "  Preview client   : ${PREVIEW_CLIENT_ID}"
success "  Front            : https://${NEXT_DOMAIN}"
success "  Login demo user  : app.user / appuser"
success "  Private area     : https://${NEXT_DOMAIN}/en/dashboard"
success "  Documents        : published + owner (dm_content_access)"
