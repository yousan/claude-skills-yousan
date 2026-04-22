#!/bin/bash
# sc-compare — Compare two periods (default: current 30d vs previous 30d).

set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_common.sh"

DIM="total"
CUR_START=""
CUR_END=""
PREV_START=""
PREV_END=""
LIMIT=15
SITE_KEY=""

usage() {
  cat <<EOF
sc-compare — Compare two periods

Options:
  --dim DIM            query|page|total (default: total)
  --current-start DATE
  --current-end DATE
  --previous-start DATE
  --previous-end DATE
  --limit N            rows for dim=query|page (default: 15)
  --site KEY
  -h, --help
Defaults: current = 33..3 days ago; previous = 63..34 days ago.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dim) DIM="$2"; shift 2;;
    --current-start) CUR_START="$2"; shift 2;;
    --current-end) CUR_END="$2"; shift 2;;
    --previous-start) PREV_START="$2"; shift 2;;
    --previous-end) PREV_END="$2"; shift 2;;
    --limit) LIMIT="$2"; shift 2;;
    --site) SITE_KEY="$2"; shift 2;;
    -h|--help) usage; exit 0;;
    *) sc_err "unknown option: $1"; usage; exit 2;;
  esac
done

CUR_START="${CUR_START:-$(sc_date_offset 33)}"
CUR_END="${CUR_END:-$(sc_date_offset 3)}"
PREV_START="${PREV_START:-$(sc_date_offset 63)}"
PREV_END="${PREV_END:-$(sc_date_offset 34)}"

sc_resolve_site "$SITE_KEY"

build_body() {
  local s="$1" e="$2" dim="$3"
  if [[ "$dim" == "total" ]]; then
    jq -n --arg s "$s" --arg e "$e" '{startDate:$s, endDate:$e, type:"web"}'
  else
    jq -n --arg s "$s" --arg e "$e" --arg d "$dim" --argjson l "$LIMIT" \
      '{startDate:$s, endDate:$e, dimensions:[$d], rowLimit:($l*2),
        orderBy:[{fieldName:"clicks", sortOrder:"DESCENDING"}]}'
  fi
}

CUR=$(sc_api_post "searchAnalytics/query" "$(build_body "$CUR_START" "$CUR_END" "$DIM")")
PREV=$(sc_api_post "searchAnalytics/query" "$(build_body "$PREV_START" "$PREV_END" "$DIM")")

for r in "$CUR" "$PREV"; do
  if echo "$r" | jq -e '.error' >/dev/null 2>&1; then
    echo "$r" | jq . >&2
    exit 1
  fi
done

if [[ "$DIM" == "total" ]]; then
  echo "period              clicks     impressions     ctr       position"
  for label in current previous; do
    if [[ "$label" == "current" ]]; then r="$CUR"; s="$CUR_START"; e="$CUR_END"; else r="$PREV"; s="$PREV_START"; e="$PREV_END"; fi
    echo "$r" | jq -r --arg s "$s" --arg e "$e" --arg lbl "$label" '
      .rows[0] // {clicks:0,impressions:0,ctr:0,position:0} |
      [$lbl, ($s+".."+$e), .clicks, .impressions, (.ctr*1000|floor/10), (.position*10|floor/10)] | @tsv' \
      | awk -F'\t' '{printf "%-9s %s  %7s   %11s   %5s%%    %6s\n", $1, $2, $3, $4, $5, $6}'
  done
  # Show deltas
  echo
  python3 <<PY
import json,sys
cur=json.loads('''$CUR''').get('rows',[{}])[0] or {}
prev=json.loads('''$PREV''').get('rows',[{}])[0] or {}
def pct(a,b):
    if not b: return 'n/a'
    return f"{(a-b)/b*100:+.1f}%"
for k in ('clicks','impressions'):
    a=cur.get(k,0); b=prev.get(k,0)
    print(f"Δ {k:11s}  {a} vs {b}  ({pct(a,b)})")
PY
else
  # Merge by key
  echo "key, current_clicks, previous_clicks, delta%, current_impressions, current_ctr%, current_position"
  python3 <<PY
import json
cur=json.loads('''$CUR''').get('rows',[])
prev=json.loads('''$PREV''').get('rows',[])
p={r['keys'][0]:r for r in prev}
merged=[]
for r in cur:
    k=r['keys'][0]
    pr=p.get(k,{})
    pc=pr.get('clicks',0)
    cc=r['clicks']
    delta=f"{(cc-pc)/pc*100:+.0f}%" if pc else 'NEW'
    merged.append((cc, k, cc, pc, delta, r['impressions'], round(r['ctr']*100,1), round(r['position'],1)))
merged.sort(key=lambda x:-x[0])
for _,k,cc,pc,d,imp,ctr,pos in merged[:$LIMIT]:
    k_disp=(k[:60]+'…') if len(k)>61 else k
    print(f"{k_disp:62s}  {cc:>5}  {pc:>5}  {d:>6}  {imp:>6}  {ctr:>5}%  {pos:>5}")
PY
fi
