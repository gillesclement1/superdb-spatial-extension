#!/bin/sh
# shellcheck disable=SC2086  # $L is split on purpose (super -I options)
# usage: sh validation/fixes/validate.sh [LIB]   (exit 1 on a difference; about 20 s)
# Needs: super on the PATH or $SUPER.  LIB: the library directory (default lib/; the scripts are taken next to it).
# One case for each fixed defect, each giving its result on one line: the result must equal
# validation/fixes/expected.sup (with the library before its fix, every case differs).
set -eu
cd "$(dirname "$0")/../.."
S=${SUPER:-super}
B=${1:-lib}
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
L="-I $B/geo.spq -I $B/geo-rel.spq -I $B/st.spq -I $B/st-extra.spq -I $B/geo-hull.spq -I $B/geo-compare.spq -I $B/geo-lines.spq -I $B/geo-area.spq -I $B/geo-de9im.spq"
{
# each case alone, so that a failing case does not hide the others (see cases.tsv: label, expression)
C='const gc = {type:"GeometryCollection",geometries:[{type:"Point",coordinates:[-71.2,46.8]}]}
const sq = {type:"Polygon",coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}
const ln = {type:"LineString",coordinates:[[-71.3,46.8],[-71.2,46.9]]}'
# L1: PostGIS ST_ContainsProperly is T**FF*FF*: b strictly inside a ("212FF1FF2") is true, a = b ("2FFF1FFF2") false
tab=$(printf '\t')
while IFS="$tab" read -r label expr; do
  r=$($S $L -s -c "$C values {fix:\"$label\", r:$expr}" 2>&1 | tr '\n' ' ' | sed 's/ *$//') || true
  case $r in "{fix:"*) echo "$r" ;; *) echo "{fix:\"$label\",failed:true}" ;; esac
done < validation/fixes/cases.tsv
# L2: a layer prepared by two operators (geo_prepare_locate, then geo_prepare_area) locates its points once
A="-attach $T/lake"
$S db init -q "$T/lake" > /dev/null
for t in "key geo_bands" "fid geo_boxes" "eid geo_aedges" "key geo_acells" "fid r" "pid p"; do $S db create $A -q -orderby $t; done
echo '{"layer":"r","fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]]}}' | $S db $A load -q -use r -
printf '%s\n' '{"pid":1,"lon":-71.25,"lat":46.85}' '{"pid":2,"lon":-71.2,"lat":46.85}' | $S db $A load -q -use p -
$S db $A -I $B/geo-rel.spq -o /dev/null -c "from r | geo_prepare_locate"
$S db $A -I $B/geo.spq -I $B/geo-rel.spq -I $B/geo-area.spq -o /dev/null -c "from r | geo_prepare_area"
$S db $A -I $B/geo-rel.spq -s -c "from p | geo_locate 'r' | sort pid | values {fix:'L2 locate after two preparations', r:this}" 2>&1
# L9: the concave hull of a GeometryCollection is an error, the other features are built
printf '%s\n' '{"fid":1,"geometry":{"type":"GeometryCollection","geometries":[{"type":"Point","coordinates":[0,0]}]}}' \
  '{"fid":2,"geometry":{"type":"MultiPoint","coordinates":[[0,0],[1,0],[1,1],[0,1],[0.5,0.5]]}}' > "$T/cv.json"
SUPER=$S GEO_LIB=$PWD/$B sh "$B/../scripts/geo-concavehull.sh" 1 "$T/cv.json" "$T/cv.bsup" > /dev/null 2>&1 || echo '{fix:"L9 concavehull",r:"script failed"}'
[ -s "$T/cv.bsup" ] && $S -s -c "values {fix:'L9 concavehull', r:{fid, error:is_error(geometry)}}" "$T/cv.bsup"
} > "$T/out.sup"
if cmp -s "$T/out.sup" validation/fixes/expected.sup; then echo "fixes: same results"; else diff "$T/out.sup" validation/fixes/expected.sup | head -80; exit 1; fi
