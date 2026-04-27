#!/bin/bash
# Common helpers for search-console skill scripts.
# Source this from other scripts: `source "$(dirname "$0")/_common.sh"`

set -euo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIG_FILE="${SC_CONFIG:-$SKILL_DIR/config.json}"
GCLOUD_BIN="${GCLOUD_BIN:-$(command -v gcloud 2>/dev/null || echo "$HOME/google-cloud-sdk/bin/gcloud")}"

sc_err() { echo "error: $*" >&2; }

sc_resolve_site() {
  # Resolves SITE_URL, QUOTA_PROJECT, WP_SSH from env or config.
  # Usage: sc_resolve_site [site_key]
  local site_key="${1:-${SC_SITE:-}}"

  SITE_URL="${SC_SITE_URL:-}"
  QUOTA_PROJECT="${SC_QUOTA_PROJECT:-}"
  WP_SSH="${SC_WP_SSH:-}"
  WP_PATH="${SC_WP_PATH:-}"
  WP_BIN_PATH="${SC_WP_BIN_PATH:-}"

  if [[ -f "$CONFIG_FILE" ]]; then
    if [[ -z "$site_key" ]]; then
      site_key=$(jq -r '.default_site // empty' "$CONFIG_FILE")
    fi
    if [[ -n "$site_key" ]]; then
      local cfg
      cfg=$(jq -r --arg k "$site_key" '.sites[$k] // empty' "$CONFIG_FILE")
      if [[ -n "$cfg" && "$cfg" != "null" ]]; then
        SITE_URL="${SITE_URL:-$(echo "$cfg" | jq -r '.url // empty')}"
        QUOTA_PROJECT="${QUOTA_PROJECT:-$(echo "$cfg" | jq -r '.quota_project // empty')}"
        WP_SSH="${WP_SSH:-$(echo "$cfg" | jq -r '.wp_ssh // empty')}"
        WP_PATH="${WP_PATH:-$(echo "$cfg" | jq -r '.wp_path // empty')}"
        WP_BIN_PATH="${WP_BIN_PATH:-$(echo "$cfg" | jq -r '.wp_bin_path // empty')}"
      fi
    fi
  fi

  if [[ -z "$QUOTA_PROJECT" ]]; then
    QUOTA_PROJECT=$("$GCLOUD_BIN" config get-value project 2>/dev/null || true)
  fi

  if [[ -z "$SITE_URL" ]]; then
    sc_err "site URL not configured. Set SC_SITE_URL env or add to $CONFIG_FILE"
    return 1
  fi
  if [[ -z "$QUOTA_PROJECT" ]]; then
    sc_err "quota project not configured. Set SC_QUOTA_PROJECT env, config.json, or run: gcloud config set project <ID>"
    return 1
  fi

  export SITE_URL QUOTA_PROJECT WP_SSH WP_PATH WP_BIN_PATH
}

sc_token() {
  local token
  token=$("$GCLOUD_BIN" auth application-default print-access-token 2>/dev/null) || {
    sc_err "failed to get access token. Run: $GCLOUD_BIN auth application-default login --scopes=\"https://www.googleapis.com/auth/webmasters.readonly,https://www.googleapis.com/auth/cloud-platform\""
    return 1
  }
  echo "$token"
}

sc_site_enc() {
  python3 -c "import urllib.parse,sys;print(urllib.parse.quote(sys.argv[1],safe=''))" "$1"
}

sc_api_post() {
  # Usage: sc_api_post <endpoint_suffix> <json_body>
  local suffix="$1" body="$2"
  local token site_enc
  token=$(sc_token) || return 1
  site_enc=$(sc_site_enc "$SITE_URL")
  curl -sS -X POST "https://www.googleapis.com/webmasters/v3/sites/$site_enc/$suffix" \
    -H "Authorization: Bearer $token" \
    -H "Content-Type: application/json" \
    -H "x-goog-user-project: $QUOTA_PROJECT" \
    -d "$body"
}

sc_date_offset() {
  # Usage: sc_date_offset <N_days_ago>
  date -u -d "$1 days ago" +%Y-%m-%d
}
