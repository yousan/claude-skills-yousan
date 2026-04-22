#!/bin/bash
# sc-query — Query Google Search Console Search Analytics.
# Usage: sc-query [--dim DIM] [--start DATE] [--end DATE] [--limit N] [--site KEY] [--format table|json|csv] [--raw]

set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_common.sh"

DIM="query"
START=""
END=""
LIMIT=25
SITE_KEY=""
FORMAT="table"
RAW=0

usage() {
  cat <<EOF
sc-query — Google Search Console Search Analytics query

Options:
  --dim DIM       query|page|country|device|date (default: query)
  --start DATE    YYYY-MM-DD (default: 33 days ago)
  --end DATE      YYYY-MM-DD (default: 3 days ago)
  --limit N       row limit (default: 25)
  --site KEY      site key from config.json
  --format FMT    table|json|csv (default: table)
  --raw           output raw API response
  -h, --help
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dim) DIM="$2"; shift 2;;
    --start) START="$2"; shift 2;;
    --end) END="$2"; shift 2;;
    --limit) LIMIT="$2"; shift 2;;
    --site) SITE_KEY="$2"; shift 2;;
    --format) FORMAT="$2"; shift 2;;
    --raw) RAW=1; shift;;
    -h|--help) usage; exit 0;;
    *) sc_err "unknown option: $1"; usage; exit 2;;
  esac
done

START="${START:-$(sc_date_offset 33)}"
END="${END:-$(sc_date_offset 3)}"

sc_resolve_site "$SITE_KEY"

BODY=$(jq -n \
  --arg s "$START" --arg e "$END" --arg d "$DIM" --argjson l "$LIMIT" \
  '{startDate:$s, endDate:$e, dimensions:[$d], rowLimit:$l,
    orderBy:[{fieldName:"clicks", sortOrder:"DESCENDING"}]}')

RESP=$(sc_api_post "searchAnalytics/query" "$BODY")

# Detect API errors
if echo "$RESP" | jq -e '.error' >/dev/null 2>&1; then
  echo "$RESP" | jq . >&2
  exit 1
fi

if [[ $RAW -eq 1 ]]; then
  echo "$RESP" | jq .
  exit 0
fi

case "$FORMAT" in
  json)
    echo "$RESP" | jq '.rows // []'
    ;;
  csv)
    echo "key,clicks,impressions,ctr,position"
    echo "$RESP" | jq -r '.rows[]? | [(.keys[0] // ""), .clicks, .impressions, (.ctr*100|floor/100), (.position*10|floor/10)] | @csv'
    ;;
  table|*)
    printf "%-60s  %7s  %7s  %6s  %6s\n" "KEY" "CLICKS" "IMPRS" "CTR%" "POS"
    echo "$RESP" | jq -r '.rows[]? | [(.keys[0] // ""), .clicks, .impressions, (.ctr*1000|floor/10), (.position*10|floor/10)] | @tsv' \
      | while IFS=$'\t' read -r k c i ctr p; do
          if (( ${#k} > 58 )); then k="${k:0:57}…"; fi
          printf "%-60s  %7s  %7s  %5s%%  %6s\n" "$k" "$c" "$i" "$ctr" "$p"
        done
    ;;
esac
