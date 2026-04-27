#!/bin/bash
# sc-join-titles — Join page URLs from stdin (sc-query --dim page --format json) with WP post titles.
# Usage: sc-query.sh --dim page --format json | sc-join-titles.sh [--site KEY]

set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_common.sh"

SITE_KEY=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --site) SITE_KEY="$2"; shift 2;;
    -h|--help) echo "Usage: ... | sc-join-titles [--site KEY]"; exit 0;;
    *) sc_err "unknown: $1"; exit 2;;
  esac
done

sc_resolve_site "$SITE_KEY"

if [[ -z "$WP_SSH" ]]; then
  sc_err "wp_ssh not configured. Set SC_WP_SSH or config.json"
  exit 1
fi

INPUT=$(cat)

# Extract post IDs from URLs matching /archives/<ID> or /archives/<cpt>/<ID>
mapfile -t ROWS < <(echo "$INPUT" | jq -r '.[]? | [.keys[0], .clicks, .impressions, (.ctr*1000|floor/10), (.position*10|floor/10)] | @tsv')

# Collect unique IDs
declare -A ID_OF_URL=()
declare -A TITLE_OF_ID=()
IDS=()
for row in "${ROWS[@]}"; do
  url="${row%%$'\t'*}"
  id=$(echo "$url" | grep -oE '/archives/([a-z_]+/)?[0-9]+' | grep -oE '[0-9]+$' || true)
  if [[ -n "$id" ]]; then
    ID_OF_URL["$url"]="$id"
    IDS+=("$id")
  fi
done

# Dedupe IDs and fetch titles in one SSH session
if [[ ${#IDS[@]} -gt 0 ]]; then
  UNIQ_IDS=$(printf "%s\n" "${IDS[@]}" | sort -u | tr '\n' ' ')
  WP_PATH_REMOTE="${WP_PATH:-}"
  if [[ -z "$WP_PATH_REMOTE" ]]; then
    sc_err "wp_path not configured. Set SC_WP_PATH or add wp_path to config.json"
    exit 1
  fi
  PATH_PREFIX=""
  if [[ -n "${WP_BIN_PATH:-}" ]]; then
    PATH_PREFIX='export PATH='"$WP_BIN_PATH"':$PATH; '
  fi
  REMOTE_CMD='cd '"$WP_PATH_REMOTE"' 2>/dev/null || cd "$(pwd)"; '"$PATH_PREFIX"'for id in '"$UNIQ_IDS"'; do t=$(wp post get $id --field=title 2>/dev/null); echo "$id|$t"; done'
  while IFS='|' read -r id title; do
    TITLE_OF_ID["$id"]="$title"
  done < <(ssh "$WP_SSH" "$REMOTE_CMD")
fi

printf "%-50s  %7s  %7s  %6s  %6s  %s\n" "URL" "CLICKS" "IMPRS" "CTR%" "POS" "TITLE"
for row in "${ROWS[@]}"; do
  IFS=$'\t' read -r url c i ctr p <<< "$row"
  id="${ID_OF_URL[$url]:-}"
  if [[ -n "$id" ]]; then title="${TITLE_OF_ID[$id]:-}"; else title=""; fi
  short_url=$(echo "$url" | sed 's|https://[^/]*||')
  if (( ${#short_url} > 48 )); then short_url="${short_url:0:47}…"; fi
  printf "%-50s  %7s  %7s  %5s%%  %6s  %s\n" "$short_url" "$c" "$i" "$ctr" "$p" "$title"
done
