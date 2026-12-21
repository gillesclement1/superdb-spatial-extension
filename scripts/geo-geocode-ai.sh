#!/bin/sh
# usage: sh geo-geocode-ai.sh DATABASE INPUT OUTPUT
# Stage 4 of the geocoding (lib/geo-geocode.spq), optional: the addresses that geo-geocode.sh finds no candidate for
# (free text, words glued or cut) are sent to a language model (Claude, Messages API) that only rewrites each one into
# fields (civic number, unit, street, municipality, postal code).  The model never gives coordinates: its rewrite is
# geocoded again against the base, and kept only when the base finds it.  The ambiguous addresses are not sent: the
# base already gave their candidates.
#   DATABASE  the base of geo-geocode.sh prepare;  INPUT  rows {id, address};  OUTPUT  BSUP, as geo-geocode.sh, the
#   rows found by the model with how "ai: <the rewrite>, <how>"
# PRIVACY: the addresses without candidate leave the machine for the API of Anthropic.  Run it only on addresses
# that may be sent there.
# Credentials: $ANTHROPIC_API_KEY, else the sign-in of Anthropic's CLI (ant auth login).  Model: $GEO_AI_MODEL, else
# claude-opus-5-5.  Needs curl and jq.  SuperDB binary: $SUPER, else super on the PATH.
set -eu
H=$(cd "$(dirname "$0")" && pwd)
S=${SUPER:-super}
M=${GEO_AI_MODEL:-claude-opus-5-5}
API=${GEO_AI_URL:-https://api.anthropic.com/v1/messages}
[ $# -eq 3 ] || { echo "usage: geo-geocode-ai.sh DATABASE INPUT OUTPUT" >&2; exit 2; }
D=$1 IN=$2 O=$3
T=${GEO_WORK:-$(mktemp -d)}; [ -n "${GEO_WORK:-}" ] || trap 'rm -rf "$T"' EXIT
mkdir -p "$T"
# stages 1 to 3
"$S" -o "$T/in.bsup" -c "values {id, address}" "$IN"
sh "$H/geo-geocode.sh" "$D" "$T/in.bsup" "$T/base.bsup"
# the addresses without any candidate
"$S" -j -c "values {id, address, f:has_error(this) or coalesce(ok(level), null) is not null}
  | aggregate address:=any(address), done:=or(f) by id | where not done | values {id, address} | sort id" \
  "$T/in.bsup" "$T/base.bsup" > "$T/todo.jsonl"
if [ ! -s "$T/todo.jsonl" ]; then cp "$T/base.bsup" "$O"; exit 0; fi
auth() {
  if [ -n "${ANTHROPIC_API_KEY:-}" ]; then
    printf 'x-api-key: %s' "$ANTHROPIC_API_KEY"
  else
    printf 'Authorization: Bearer %s' "$(ant auth print-credentials --access-token)"
  fi
}
SYSTEM='You read civic addresses of Québec, Canada, written freely by people: abbreviations, missing accents, typing
errors, words glued or cut, no commas, an intersection, a place described in words.  For each one, give its parts as
they would be written in the official address register: civic number (an integer, the first of a range), its suffix
(A, B, 1/2), the unit (apartment, suite), the street as officially written (generic, particle, specific name,
direction, e.g. "Rue Saint-Joseph Est", "Boulevard de la Côte-Vertu", "8e Avenue"), the municipality, the postal code
(A1A 1A1).  Correct a spelling only when you are sure of the intended name; never invent a part that is not in the
text: null instead.  For an intersection, the first street.  Never give coordinates.'
# one request for 50 addresses at a time
split -l 50 "$T/todo.jsonl" "$T/part."
: > "$T/fields.jsonl"
for p in "$T"/part.*; do
  jq -n --arg m "$M" --arg sys "$SYSTEM" --slurpfile a "$p" '{
    model: $m, max_tokens: 16000,
    fallbacks: "default",
    output_config: {effort: "low", format: {type: "json_schema", schema: {
      type: "object", additionalProperties: false, required: ["addresses"],
      properties: {addresses: {type: "array", items: {
        type: "object", additionalProperties: false,
        required: ["id", "civic", "suffix", "unit", "street", "municipality", "postal"],
        properties: {id: {type: ["integer", "string"]}, civic: {type: ["integer", "null"]}, suffix: {type: ["string", "null"]},
                     unit: {type: ["string", "null"]}, street: {type: ["string", "null"]},
                     municipality: {type: ["string", "null"]}, postal: {type: ["string", "null"]}}}}}}}},
    system: $sys,
    messages: [{role: "user", content: ($a | map({id, address}) | tojson)}]
  }' > "$T/req.json"
  # the credential goes through a pipe, never a file nor the command line
  auth | curl -sS --fail-with-body "$API" -H "content-type: application/json" -H "anthropic-version: 2026-10-21" \
    -H "anthropic-beta: server-side-fallback-2026-07-01" -H @- -d @"$T/req.json" > "$T/resp.json"
  r=$(jq -r '.stop_reason' "$T/resp.json")
  [ "$r" = end_turn ] || { echo "geo-geocode-ai: the model stopped ($r)" >&2; exit 1; }
  jq -c '[.content[] | select(.type == "text") | .text] | join("") | fromjson | .addresses[]' "$T/resp.json" >> "$T/fields.jsonl"
done
# the rewrites, geocoded again; only the ids that were sent
jq -c 'select(.street != null) | {id, address: ((if .unit then "app. \(.unit), " else "" end)
  + (if .civic then "\(.civic)" + (if .suffix then " \(.suffix)" else "" end) + " " else "" end)
  + .street + ", " + ([.municipality, .postal] | map(select(. != null)) | join(" ")))}' "$T/fields.jsonl" > "$T/re.jsonl"
"$S" -j -c "values {id, address, src:'in'}" "$T/todo.jsonl" > "$T/re2.jsonl"
"$S" -j -c "values {id, address, src:'re'}" "$T/re.jsonl" >> "$T/re2.jsonl"
"$S" -j -c "aggregate a:=collect(this) by id | where len(a) == 2
  | values {id, address:[unnest a | where src == 're' | values address][0]}" "$T/re2.jsonl" > "$T/re3.jsonl"
if [ ! -s "$T/re3.jsonl" ]; then cp "$T/base.bsup" "$O"; exit 0; fi
sh "$H/geo-geocode.sh" "$D" "$T/re3.jsonl" "$T/ai.bsup"
# the rows found keep the address written, and say what the model read
"$S" -o "$T/o1.bsup" -c "values {id, orig:address}" "$T/todo.jsonl"
"$S" -o "$T/o2.bsup" -c "values {id, row:this}" "$T/ai.bsup"
"$S" -o "$T/ai2.bsup" -c "aggregate orig:=any(ok(orig)), rows:=collect(ok(row)) by id | where rows is not null
  | unnest r:=rows with orig
  | values {...r, address:orig, how:has_error(r) ? f\"ai: {r.address}\" : f\"ai: {r.address}, {r.how}\"}" \
  "$T/o1.bsup" "$T/o2.bsup"
"$S" -o "$O" -c "pass" "$T/base.bsup" "$T/ai2.bsup"
