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
L="-I $B/geo-types.spq -I $B/geo.spq -I $B/geo-rel.spq -I $B/st.spq -I $B/st-extra.spq -I $B/geo-hull.spq -I $B/geo-compare.spq -I $B/geo-lines.spq -I $B/geo-area.spq -I $B/geo-de9im.spq -I $B/geo-formats.spq"
{
# each case alone, so that a failing case does not hide the others (see cases.tsv: label, expression)
C='const gc = {type:"GeometryCollection",geometries:[{type:"Point",coordinates:[-71.2,46.8]}]}
const sq = {type:"Polygon",coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}
const ln = {type:"LineString",coordinates:[[-71.3,46.8],[-71.2,46.9]]}'
# (2.0: the readers return the typed form; the cases that read a geometry back compare its GeoJSON, geo_untyped, as
# 1.x gave it: these cases check values, the form is checked by validation/types/validate.sh)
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
$S db $A -I $B/geo-types.spq -I $B/geo.spq -I $B/geo-rel.spq -I $B/geo-area.spq -o /dev/null -c "from r | geo_prepare_area"
$S db $A -I $B/geo-rel.spq -s -c "from p | geo_locate 'r' | sort pid | values {fix:'L2 locate after two preparations', r:this}" 2>&1
# L9: the concave hull of a GeometryCollection is an error, the other features are built
printf '%s\n' '{"fid":1,"geometry":{"type":"GeometryCollection","geometries":[{"type":"Point","coordinates":[0,0]}]}}' \
  '{"fid":2,"geometry":{"type":"MultiPoint","coordinates":[[0,0],[1,0],[1,1],[0,1],[0.5,0.5]]}}' > "$T/cv.json"
SUPER=$S sh "$B/../scripts/geo-concavehull.sh" 1 "$T/cv.json" "$T/cv.bsup" > /dev/null 2>&1 || echo '{fix:"L9 concavehull",r:"script failed"}'
[ -s "$T/cv.bsup" ] && $S -s -c "values {fix:'L9 concavehull', r:{fid, error:is_error(geometry)}}" "$T/cv.bsup"
# L10: equal edge lengths (a lattice): the largest triangle goes first, as GEOS (the tie-break read a name its
# subquery could not see, and never acted); the hull's area in m², which equals GEOS's concaveHull 0.3 on this cloud
echo '{"fid":1,"geometry":{"type":"MultiPoint","coordinates":[[-71.0,46.0],[-70.99,46.02],[-71.0,46.04],[-71.0,46.08],[-70.99,46.1],[-70.98,46.0],[-70.97,46.06],[-70.98,46.08],[-70.96,46.0],[-70.95,46.02],[-70.96,46.04],[-70.95,46.06],[-70.96,46.08],[-70.95,46.1],[-70.94,46.0],[-70.93,46.02],[-70.94,46.04],[-70.93,46.06],[-70.93,46.1],[-70.92,46.0],[-70.91,46.02],[-70.91,46.06],[-70.92,46.08],[-70.91,46.1],[-70.9,46.04],[-70.89,46.06],[-70.9,46.08],[-70.89,46.1],[-70.88,46.0],[-70.88,46.04],[-70.88,46.08]]}}' > "$T/lat.json"
SUPER=$S sh "$B/../scripts/geo-concavehull.sh" 0.3 "$T/lat.json" "$T/lat.bsup" > /dev/null 2>&1 || echo '{fix:"L10 concavehull ties",r:"script failed"}'
[ -s "$T/lat.bsup" ] && $S $L -s -c "values {fix:'L10 concavehull ties', r:round(st_area(geometry))}" "$T/lat.bsup"
# T2 (2.0): the same cloud typed gives the same hull, typed (before: its convex hull, without a signal)
$S $L -o "$T/latt.bsup" -c "values {fid, geometry:geo_typed(geometry)}" "$T/lat.json"
SUPER=$S sh "$B/../scripts/geo-concavehull.sh" 0.3 "$T/latt.bsup" "$T/latt.out.bsup" > /dev/null 2>&1 || echo '{fix:"T2 concavehull typed",r:"script failed"}'
[ -s "$T/latt.out.bsup" ] && $S $L -s -c "values {fix:'T2 concavehull typed', r:{typed:is(geometry, <Geometry>), m2:round(st_area(geometry))}}" "$T/latt.out.bsup"
# L11: holes touching in a chain (each hole touches the next at one point).  fid 1: 20 holes, apart from the shell:
# valid, as GEOS; fid 2: the same chain touching the shell at both ends: the interior is disconnected; fid 3 and 4:
# the same with 40 holes, in random order.  The 12 propagation steps followed chains of 6 rings only, and declared
# fid 1 and 3 disconnected.  With geosop on the PATH, its isValid must agree.
V="-attach $T/vlake"
$S db init -q "$T/vlake" > /dev/null
for t in "fid geo_vrings" "fid geo_vedges" "key geo_vcells" "key geo_vbands" "fid geo_vpairs" "fid h"; do $S db create $V -q -orderby $t; done
$S db $V load -q -use h validation/fixes/holes.jsonl
$S db $V -I $B/geo-rel.spq -I $B/geo-valid.spq -o /dev/null -c "from h | values {layer:'h', fid, geometry} | geo_prepare_valid"
$S db $V -I $B/geo-rel.spq -I $B/geo-valid.spq -o /dev/null -c "geo_valid_pairs 'h', 0, 100 | load geo_vpairs"
$S db $V -I $B/geo-rel.spq -I $B/geo-valid.spq -s -c "geo_validate 'h' | sort fid | values {fix:'L11 chain of holes', r:{fid, valid, reason}}" 2>&1
if command -v geosop > /dev/null 2>&1; then
  $S -I $B/geo-types.spq -I $B/geo.spq -I $B/geo-rel.spq -I $B/st.spq -f line \
     -c "sort fid | values f'{fid} {st_astext(st_geometryn(geometry, 1))}'" validation/fixes/holes.jsonl > "$T/h.txt"
  $S db $V -I $B/geo-rel.spq -I $B/geo-valid.spq -f line -c "geo_validate 'h' | sort fid | values f'{fid} {valid}'" > "$T/ours.txt"
  while read -r fid wkt; do echo "$wkt" > "$T/h.wkt"; echo "$fid $(geosop -a "$T/h.wkt" isValid | head -1)"; done < "$T/h.txt" > "$T/geos.txt"
  cmp -s "$T/ours.txt" "$T/geos.txt" || { echo "L11: differs from GEOS"; paste "$T/ours.txt" "$T/geos.txt"; }
fi
# L12: geo_knn beyond the 96-degree block of level 0: a layer of three points, two of them far away (100 E; 40 S); the
# three nearest of a point in Quebec, and of a point in Europe whose blocks are all empty (before: 1 row, and none)
K="-attach $T/klake"
$S db init -q "$T/klake" > /dev/null
for t in "key geo_knn_points" "key geo_knn_counts" "tid kp"; do $S db create $K -q -orderby $t; done
printf '%s\n' '{layer:"k",tid:1,lon:100.0,lat:10.0}' '{layer:"k",tid:2,lon:-75.0,lat:-40.0}' '{layer:"k",tid:3,lon:-70.0,lat:46.0}' \
  | $S db $K load -q -use kp -
$S db $K -I $B/geo-types.spq -I $B/geo.spq -I $B/geo-knn.spq -o /dev/null -c "from kp | geo_prepare_knn"
$S db $K -I $B/geo-types.spq -I $B/geo.spq -I $B/geo-knn.spq -s -c "values {pid:1,lon:-71.0,lat:46.0}, {pid:2,lon:10.0,lat:50.0}
  | geo_knn 'k', 3 | sort pid, rang | values {fix:'L12 knn beyond the block', r:{pid, tid, rang, d:round(d)}}" 2>&1
# L13: WKB of a NaN or infinite coordinate is IEEE 754's, as PostGIS writes POINT(1 NaN) (before: an error), and reads
# back; NaN is found whatever the build (SuperDB makes NaN equal to itself and above the numbers, as Postgres, since
# super #7687; older builds follow IEEE 754)
$S -I $B/geo-types.spq -I $B/geo.spq -I $B/st.spq -I $B/st-extra.spq -I $B/geo-formats.spq -s -c "values {fix:'L13 WKB of NaN and infinities',
  r:{nan:st_asbinary({type:'Point',coordinates:[1.0, 0.0 / 0.0]}), inf:st_asbinary({type:'Point',coordinates:[1e308 * 10.0, -1e308 * 10.0]}),
     back:geo_untyped(st_geomfromwkb(st_asbinary({type:'Point',coordinates:[1.0, 0.0 / 0.0]})))}}" 2>&1
# L14: WKB of -0.0 (sign kept), of the smallest numbers and the subnormals (2^1074 was +Inf: "cannot cast to int64"):
# _wb_hf64 against Python's struct.pack('<d') on 400 doubles (validation/fixes/f64.jsonl: powers of 2 and their
# neighbours from 2^-1074 to 2^1023, random bit patterns, coordinates; before: 18 different or errors)
$S -I $B/geo-types.spq -I $B/geo.spq -I $B/st.spq -I $B/st-extra.spq -I $B/geo-formats.spq -s -c "values {ok:_wb_hf64(x) == hex}
  | aggregate n:=count(), bad:=count() filter (is_error(ok) or not ok)
  | values {fix:'L14 WKB of -0.0 and subnormals', r:{n, bad,
     neg0:st_asbinary({type:'Point',coordinates:[-0.0, 5e-324]})}}" validation/fixes/f64.jsonl 2>&1
# L15: geo_intersection_area when the parts of one MultiPolygon share an edge (an invalid input that simplified or
# dissolved layers often have): a 1 x 0.5 degree rectangle across the shared edge of two adjacent squares.  The
# coincident edges, one in each direction, broke the alternation of the crossings: 253,189 km2 for a rectangle of
# 4,266 km2.  Now the two copies cancel (the boundary of the union), and a ∩ b is the rectangle, as GEOS.
# L16: the net, the excess check alone (the depth checks see every invalid input above): a row whose m2 exceeds the
# smaller area by more than 1 % and 1 m² is an error, by 1 % less 1 m² is kept
I="-attach $T/ialake"
$S db init -q "$T/ialake" > /dev/null
for t in "eid geo_aedges" "key geo_acells" "key geo_bands" "fid geo_boxes" "a geo_across" "fid ia"; do $S db create $I -q -orderby $t; done
printf '%s\n' \
  '{"layer":"r","fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.0,46.25],[-70.0,46.25],[-70.0,46.75],[-71.0,46.75],[-71.0,46.25]]]]}}' \
  '{"layer":"s","fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.5,46.0],[-70.5,46.0],[-70.5,47.0],[-71.5,47.0],[-71.5,46.0]]],[[[-70.5,46.0],[-69.5,46.0],[-69.5,47.0],[-70.5,47.0],[-70.5,46.0]]]]}}' \
  '{"layer":"t","fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.5,46.0],[-69.5,46.0],[-69.5,47.0],[-71.5,47.0],[-71.5,46.0]]],[[[-70.8,46.4],[-70.2,46.4],[-70.2,46.6],[-70.8,46.6],[-70.8,46.4]]]]}}' \
  | $S db $I load -q -use ia -
GA="-I $B/geo.spq -I $B/geo-rel.spq -I $B/geo-area.spq"
for l in r s t; do $S db $I $GA -o /dev/null -c "from ia | where layer == '$l' | geo_prepare_area"; done
for l in s t; do $S db $I $GA -o /dev/null -c "geo_crossings 'r', '$l' | load geo_across" 2> /dev/null || true; done
$S db $I $GA -s -c "geo_intersection_area 'r', 's' | values {fix:'L15 parts sharing an edge', r:{a, b, km2:round(m2 / 1e6)}}" 2>&1
$S $GA -s -c "values {a:1, b:1, m2:1.01e6 + 2.0, aa:1e6, ab:5e6, da:0, db:0, ama:false, amb:false}, {a:1, b:1, m2:1.01e6, aa:1e6, ab:5e6, da:0, db:0, ama:false, amb:false}
  | values _geo_ia_check(this, 'x', 'y', 'geo_intersection_area')
  | values {fix:'L16 a ∩ b above the smaller area', r:is_error(this) ? under(this).message[0:48] : 'kept'}" 2>&1
# L17: twelve inputs, valid and invalid (validation/fixes/area-cases.jsonl: for case c, layer ca the polygon a, layer
# cb fid 1 the input, fid 2 the same region as one valid polygon).  Each input gives the area of its valid form, or
# an error; never another number.  c1 parts sharing an edge, c2 and c2b sharing part of an edge, c3 a part inside
# another, c3b overlapping parts, c4 a hole filled by an island, c5 a ring that runs twice along a cut, c6 parts
# touching at a vertex (valid), c7 a spike, c8 a part twice, c9 a part twice and a neighbour, c10 a hole touching the
# shell (valid), c11 three squares in a row, the middle one's ring cut in two pieces that cross nothing, a around
# one of them only, c12 a part inside a part, inside a (no crossing: a known limit, documented, its area counts
# twice, 4 % more, under the 1 % net since b's area counts it twice too), c13 parts on both
# sides of the antimeridian (refused; before: 1,231 km2 for 3,693).  Before: c3b gave 1,707 km2 for 4,266, c9 2,133, both without an error.  The valid form has
# other vertices than some inputs (the shared edges cut a's edges: their pieces follow other geodesics): to 1e-4.
X="-attach $T/xlake"
$S db init -q "$T/xlake" > /dev/null
for t in "eid geo_aedges" "key geo_acells" "key geo_bands" "fid geo_boxes" "a geo_across" "fid xc"; do $S db create $X -q -orderby $t; done
$S db $X load -q -use xc validation/fixes/area-cases.jsonl
$S db $X $GA -o /dev/null -c "from xc | geo_prepare_area"
for c in c1 c2 c2b c3 c3b c4 c5 c6 c7 c8 c9 c10 c11 c12 c13; do
  $S db $X $GA -o /dev/null -c "geo_crossings '${c}a', '${c}b' | load geo_across" 2> /dev/null || true
  $S db $X $GA -s -c "geo_intersection_area '${c}a', '${c}b' | values is_error(this) ? {b:under(this).on.b, e:under(this).message[0:48], m2:0.0} : {b, e:null, m2}
    | aggregate r:=any(e) filter (b == 1), m2:=any(m2) filter (b == 1), u:=any(m2) filter (b == 2)
    | values {fix:'L17 $c', r:r is not null ? r : abs(m2 - u) <= 1e-4 * u ? 'the area of its valid form' : f'{round(m2 / 1e6)} km2, not {round(u / 1e6)}'}" 2>&1
done
# L18: a valid pair whose a ∩ b exceeds b by 0.12 %: b has 4 vertices, its long edges are cut where a's boundary
# runs along them (geodesic edges, crossings on the straight line in longitude and latitude; SpatiaLite gives the
# same ratio).  No error: the excess check has a slack of 1 %
printf '%s\n' \
  '{"layer":"la","fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[-74.4454,47.15],[-73.987,47.15],[-73.9106,47.099],[-73.9,47.1086],[-73.9,46.65],[-74.5026,46.65],[-74.5145,46.6792],[-74.4881,46.7147],[-74.5,46.7598],[-74.4717,46.7898],[-74.4847,46.867],[-74.4274,46.8966],[-74.5747,46.9975],[-74.4152,47.1007],[-74.4661,47.1357],[-74.4454,47.15]]]]}}' \
  '{"layer":"lb","fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[-74.5747,46.9975],[-74.4152,47.1007],[-73.9755,46.8004],[-74.1308,46.6928],[-74.5747,46.9975]]]]}}' \
  | $S db $X load -q -use xc -
$S db $X $GA -o /dev/null -c "from xc | where layer == 'la' or layer == 'lb' | geo_prepare_area"
$S db $X $GA -o /dev/null -c "geo_crossings 'la', 'lb' | load geo_across" 2> /dev/null || true
$S db $X $GA -s -c "geo_area_shares 'la', 'lb' | values {fix:'L18 long edges, valid', r:is_error(this) ? under(this).message[0:48] : f'pb {round(pb * 10000) / 10000}'}" 2>&1
# T1 (2.0): a typed window (st_makeenvelope, geo_typed of a GeoJSON MultiPolygon) gives the results of the same window
# in GeoJSON, in geo_kest, geo_quadrat_test and geo_relrisk_bw (before: refused, "the window is a rectangle ...")
LP="-I $B/geo-types.spq -I $B/geo.spq -I $B/geo-rel.spq -I $B/geo-knn.spq -I $B/st.spq -I $B/st-extra.spq -I $B/geo-stats.spq -I $B/geo-points.spq -I $B/geo-pattern.spq -I $B/geo-relrisk.spq"
PP="values {pid:1,lon:-71.25,lat:46.85,case:true},{pid:2,lon:-71.22,lat:46.82,case:false},{pid:3,lon:-71.28,lat:46.88,case:true},{pid:4,lon:-71.23,lat:46.87,case:false},{pid:5,lon:-71.26,lat:46.83,case:false}"
for w in "GeoJSON|{type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}" \
         "st_makeenvelope|st_makeenvelope(-71.3,46.8,-71.2,46.9)" \
         "geo_typed|geo_typed({type:'MultiPolygon',coordinates:[[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]]})"; do
  wn=${w%%|*}; wv=${w#*|}
  $S $LP -s -c "$PP | fork
    ( geo_kest 32198, $wv, 4000.0, 1 | aggregate s:=sum(un) | values {k:'kest', v:s} )
    ( geo_quadrat_test 32198, $wv, 2, 2 | values {k:'quadrat', v:X2} )
    ( geo_relrisk_bw 32198, $wv, 'leastsquares' | values {k:'relrisk_bw', v:is_error(this) ? under(this).message : 'ok'} )
    | sort k | aggregate r:=collect(is_error(this) ? under(this).message[0:40] : v)
    | values {fix:'T1 typed window, $wn', r}" 2>&1 | grep -v '^type '
done
# T3 (2.0): the table operators that take polygons, on a LineString, a Polygon whose bbox is not an array, null, an
# empty polygon and a valid square: an error {message, on} for the first two (in the value fields of geo_area,
# geo_point_on_surface and geo_maximum_inscribed_circle, the row itself for the two stages), no row for null and empty (before:
# no row at all for the first two, and {x: null, y: null} of geo_point_on_surface for the LineString and the empty one)
LT="$L -I $B/geo-simplify.spq -I $B/geo-repair.spq"
TI="values {pid:1, geometry:{type:'LineString',coordinates:[[0,0],[1,1]]}}, {pid:2, geometry:{type:'Polygon',bbox:'x',coordinates:[[[0,0],[1,0],[1,1],[0,0]]]}}, {pid:3, geometry:null}, {pid:4, geometry:{type:'Polygon',coordinates:[]}}, {pid:5, geometry:{type:'Polygon',coordinates:[[[0,0],[1,0],[1,1],[0,0]]]}}"
for op in "geo_area|values this|is_error(a) ? {pid, e:under(a).message} : pid" \
          "geo_point_on_surface|values this|is_error(x) and is_error(y) ? {pid, e:under(x).message} : pid" \
          "geo_maximum_inscribed_circle|values {fid:pid, geometry}|is_error(radius) and is_error(center) and is_error(nearest) ? {fid, e:under(radius).message} : fid" \
          "geo_dp_vertices|values {fid:pid, geometry}|fid" "geo_makevalid_segments|values {fid:pid, geometry}|f"; do
  o=${op%%|*}; r=${op#*|}; pre=${r%%|*}; k=${r#*|}
  $S $LT -s -c "$TI | $pre | $o | values is_error(this) ? under(this).message : $k
    | aggregate r:=union(this) | values {fix:'T3 $o', r:[unnest r | sort this]}" 2>&1
done
# T5 (2.0): geo-makevalid.sh on a bow tie, a Polygon whose bbox is not an array, a LineString and a null geometry: the
# repaired bow tie, the error {message, on} in the geometry of fid 2, nothing for the other kinds and null, as
# documented (before: fid 2 left out without a signal)
printf '%s\n' '{"fid":1,"geometry":{"type":"Polygon","coordinates":[[[0,0],[0.002,0.002],[0.002,0],[0,0.002],[0,0]]]}}' \
  '{"fid":2,"geometry":{"type":"Polygon","bbox":"x","coordinates":[[[0,0],[0.001,0],[0.001,0.001],[0,0]]]}}' \
  '{"fid":3,"geometry":{"type":"LineString","coordinates":[[0,0],[1,1]]}}' '{"fid":4,"geometry":null}' > "$T/mv.json"
SUPER=$S sh "$B/../scripts/geo-makevalid.sh" "$T/mv.json" "$T/mv.bsup" > /dev/null 2>&1 || echo '{fix:"T5 makevalid",r:"script failed"}'
$S $L -s -c "values {fid, r:is_error(geometry) ? under(geometry).message : geo_kind(geometry)}
  | aggregate r:=collect(this) | values {fix:'T5 makevalid', r}" "$T/mv.bsup"
# T6 (2.0): geo-frechet.sh on a valid pair and invalid ones (a position [x], a string): the valid pair has its distance,
# each invalid one the error of geo_typed (before: the check of the end did not compile, the loop stopped without a
# word, and the valid pair got d null)
printf '%s\n' '{"id":1,"a":{"type":"LineString","coordinates":[[0,0],[1,1],[2,0]]},"b":{"type":"LineString","coordinates":[[0,0.5],[1,1.5],[2,0.2]]}}' \
  '{"id":2,"a":{"type":"LineString","coordinates":[[0,0],[1]]},"b":{"type":"LineString","coordinates":[[0,0.5],[1,1.5]]}}' \
  '{"id":3,"a":"x","b":{"type":"Point","coordinates":[0,0]}}' > "$T/fr.json"
SUPER=$S sh "$B/../scripts/geo-frechet.sh" "$T/fr.json" "$T/fr.bsup" > /dev/null 2>&1 || echo '{fix:"T6 frechet",r:"script failed"}'
[ -s "$T/fr.bsup" ] && $S -s -c "sort id | values {id, d:is_error(d) ? under(d).message : d} | aggregate r:=collect(this) | values {fix:'T6 frechet', r}" "$T/fr.bsup"
# T7: a query of a driver's loop that fails stops the driver (exit 1, a message on stderr), never a wrong result
# (before: geo_repeat and the loops on geo_count read the failure as "nothing left to do")
mkdir -p "$T/t7"
printf '%s\n' '. "$GEO_SCRIPTS/geo-lib.sh"' 'geo_libs geo-types' 'echo "{x:1}" > "$T7/in.sup"' \
  'geo_repeat t7 10 "no_such_function(x)" "$T7/in.sup" "values this"' 'echo reached' > "$T/t7/t7.sh"
BA=$(cd "$B" && pwd)
r7=$( (T7="$T/t7" GEO_SCRIPTS="$BA/../scripts" GEO_LIB="$BA" SUPER=$S sh "$T/t7/t7.sh" 2> /dev/null) && echo "exit 0" || echo "exit $?")
echo "{fix:\"T7 failed query in a loop\",r:\"$(echo $r7)\"}"
# T8 (2.0): geo-buffer.sh and geo-subdivide.sh on a square, a Polygon with a position [x], null, a line and a string:
# each invalid geometry gives its row {fid, geometry: the error}, null gives no row (before: both left out)
printf '%s\n' '{"fid":1,"geometry":{"type":"Polygon","coordinates":[[[-71.2,46.8],[-71.19,46.8],[-71.19,46.81],[-71.2,46.81],[-71.2,46.8]]]}}' \
  '{"fid":2,"geometry":{"type":"Polygon","coordinates":[[[-71.2,46.8],[-71.19],[-71.19,46.81],[-71.2,46.8]]]}}' '{"fid":3,"geometry":null}' \
  '{"fid":4,"geometry":{"type":"LineString","coordinates":[[-71.2,46.8],[-71.19,46.81],[-71.18,46.8]]}}' '{"fid":5,"geometry":"x"}' > "$T/bd.json"
for d in "buffer|geo-buffer.sh 100 4" "subdivide|geo-subdivide.sh 12"; do
  dn=${d%%|*}; dc=${d#*|}
  # shellcheck disable=SC2086
  SUPER=$S sh "$B/../scripts/"$dc "$T/bd.json" "$T/bd.bsup" > /dev/null 2>&1 || echo "{fix:\"T8 $dn\",r:\"script failed\"}"
  $S $L -s -c "values {fid, r:is_error(geometry) ? under(geometry).message : geo_kind(geometry)} | uniq
    | aggregate r:=collect(this) | values {fix:'T8 $dn', r}" "$T/bd.bsup"
done
# T9 (2.0): the recipe of geo_simplify on the book's two polygons and a Polygon with a position [x]: the two simplified
# polygons, then the error row of geo_dp_vertices as it is, and the repair checks (before: geo_dp_degrees did not
# compile, "no such field X applied to error")
printf '%s\n' '{"fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[0.0,0.0],[1.0,0.02],[2.0,-0.02],[3.0,0.01],[4.0,0.0],[4.0,4.0],[2.0,4.05],[0.0,4.0],[0.0,0.0]]]]}}' \
  '{"fid":2,"geometry":{"type":"MultiPolygon","coordinates":[[[[0.0,0.0],[0.0,-4.0],[4.0,-4.0],[4.0,0.0],[3.0,0.01],[2.0,-0.02],[1.0,0.02],[0.0,0.0]]]]}}' \
  '{"fid":3,"geometry":{"type":"Polygon","coordinates":[[[5,5],[6],[6,6],[5,5]]]}}' > "$T/dp.json"
r9=$(SUPER=$S sh validation/fixes/dp-recipe.sh "$B" "$T/dp.json" 2>&1 | tr '\n' ' ' | sed 's/"/\\"/g; s/ *$//') || r9="recipe failed: $r9"
echo "{fix:\"T9 simplify recipe with an invalid row\",r:\"$r9\"}"
# T10 (2.0): geo_maximum_inscribed_circle gives center and nearest in the form of its argument (GeoJSON for GeoJSON,
# typed for typed; before: typed for both)
$S $L -I $B/geo-simplify.spq -s -c "values {fid:1, geometry:{type:'Polygon', coordinates:[[[0,0],[4,0],[4,2],[0,2],[0,0]]]}}, {fid:2, geometry:geo_typed({type:'Polygon', coordinates:[[[0,0],[4,0],[4,2],[0,2],[0,0]]]})}
  | geo_maximum_inscribed_circle | sort fid | values {fid, c:is(center, <Point>) ? 'typed' : center.type, n:is(nearest, <Point>) ? 'typed' : nearest.type}
  | aggregate r:=collect(this) | values {fix:'T10 inscribed circle in the form of its argument', r}" 2>&1 | grep -v '^type '
# T11 (2.0): a typed layer with a value that is not a geometry (a string) stays typed through a driver: geo_form
# reads GeoJSON only from a record with a "type" field (before: the string made the whole output GeoJSON)
$S $L -o "$T/ts.bsup" -c "values {fid, geometry:fid == 5 ? geometry : geo_typed(geometry)} | where fid == 1 or fid == 5" "$T/bd.json"
SUPER=$S sh "$B/../scripts/geo-buffer.sh" 100 4 "$T/ts.bsup" "$T/ts.out.bsup" > /dev/null 2>&1 || echo '{fix:"T11 form of a typed layer",r:"script failed"}'
$S $L -s -c "values {fid, r:is_error(geometry) ? 'error' : is(geometry, <Geometry>) ? 'typed' : 'GeoJSON'}
  | aggregate r:=collect(this) | values {fix:'T11 form of a typed layer', r}" "$T/ts.out.bsup"
# T13 (2.0): geo_area gives its rows in the order of pid, error rows included (before: the errors after the areas)
$S $L -s -c "values {pid:1, geometry:{type:'LineString',coordinates:[[0,0],[1,1]]}}, {pid:2, geometry:{type:'Polygon',coordinates:[[[0,0],[1,0],[1,1],[0,0]]]}}, {pid:0, geometry:{type:'Polygon',coordinates:[[[0,0],[1,0],[1,1],[0,0]]]}}
  | geo_area | aggregate r:=collect(pid) | values {fix:'T13 geo_area in the order of pid', r}"
# T14 (2.0): geo-overlay.sh gives a row {a or b, geometry: the error} for a geometry that is not a valid polygon (a
# string, null, a Point, a position [x], a wrong depth), in A and in B, in both forms (before: no row, no signal)
cat > "$T/ovA.json" <<'EOF2'
{"fid":1,"geometry":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}
{"fid":101,"geometry":"POLYGON((0 0,1 0,1 1,0 0))"}
{"fid":102,"geometry":null}
{"fid":103,"geometry":{"type":"Point","coordinates":[1,2]}}
{"fid":104,"geometry":{"type":"Polygon","coordinates":[[[0,0],[1],[1,1],[0,0]]]}}
{"fid":105,"geometry":{"type":"Polygon","coordinates":[[0,0],[1,0],[1,1],[0,0]]}}
EOF2
cat > "$T/ovB.json" <<'EOF2'
{"fid":10,"geometry":{"type":"Polygon","coordinates":[[[-71.27,46.83],[-71.17,46.83],[-71.17,46.88],[-71.27,46.88],[-71.27,46.83]]]}}
{"fid":11,"geometry":{"type":"LineString","coordinates":[[0,0],[1,1]]}}
EOF2
$S $L -o "$T/ovAt.bsup" -c "values {fid, geometry:geometry is null ? null : geo_typed(geometry)}" "$T/ovA.json"
for ov in "intersection $T/ovA.json $T/ovB.json" "difference $T/ovAt.bsup -" "union $T/ovA.json -"; do
  # shellcheck disable=SC2086
  SUPER=$S sh "$B/../scripts/geo-overlay.sh" $ov "$T/ov.bsup" > /dev/null 2>&1 || echo "{fix:\"T14 overlay ${ov%% *}\",r:\"script failed\"}"
  $S $L -s -c "where is_error(geometry) | values {...this, geometry:under(geometry).message}
    | sort this | aggregate r:=collect(this) | values {fix:'T14 overlay ${ov%% *}', r}" "$T/ov.bsup"
done
# T15 (2.0): geo-concavehull.sh on a typed layer with stored errors gives each error as it is (before: "st: null
# geometry", on:null, the message lost)
SUPER=$S sh "$B/../scripts/geo-concavehull.sh" 0.3 "$T/ovAt.bsup" "$T/cc.bsup" > /dev/null 2>&1 || echo '{fix:"T15 concave hull of stored errors",r:"script failed"}'
$S $L -s -c "where is_error(geometry) | values {fid, m:under(geometry).message} | aggregate r:=collect(this)
  | values {fix:'T15 concave hull of stored errors', r}" "$T/cc.bsup"
# T18 (2.0): one rule for the drivers: a null or absent geometry, and a kind the driver does not handle, give a row
# with an error, never a lost row (before: no row for null, for a Point in geo-makevalid.sh, for a GeometryCollection
# in geo-buffer.sh; geo-overlay.sh failed on an absent field)
cat > "$T/nul.json" <<'EOF2'
{"fid":1,"geometry":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}
{"fid":2,"geometry":null}
{"fid":3}
{"fid":4,"geometry":{"type":"Point","coordinates":[-71.25,46.85]}}
{"fid":5,"geometry":{"type":"LineString","coordinates":[[-71.3,46.8],[-71.2,46.9]]}}
{"fid":6,"geometry":{"type":"GeometryCollection","geometries":[{"type":"Point","coordinates":[-71.25,46.85]}]}}
{"fid":7,"geometry":{"type":"MultiPoint","coordinates":[[-71.25,46.85],[-71.2,46.8],[-71.3,46.9]]}}
EOF2
for dv in "makevalid|fid|geo-makevalid.sh|" "buffer|fid|geo-buffer.sh 100 4|" "subdivide|fid|geo-subdivide.sh 12|" \
          "concavehull|fid|geo-concavehull.sh 0.3|" "overlay|a|geo-overlay.sh difference|-"; do
  dn=${dv%%|*}; dv=${dv#*|}; dk=${dv%%|*}; dv=${dv#*|}; dc=${dv%%|*}; da=${dv#*|}
  rm -f "$T/nul.bsup"
  # shellcheck disable=SC2086
  SUPER=$S sh "$B/../scripts/"$dc "$T/nul.json" $da "$T/nul.bsup" > /dev/null 2>&1 || echo "{fix:\"T18 $dn\",r:\"script failed\"}"
  [ -f "$T/nul.bsup" ] && $S $L -s -c "values {k:$dk, r:is_error(geometry) ? 'error' : 'ok'} | sort k | aggregate r:=collect(f'{k}:{r}')
    | values {fix:'T18 $dn', r}" "$T/nul.bsup"
done
# T19 (2.0): geo-frechet.sh with a null or absent geometry: d is an error (before: null, as for an empty geometry, or
# the error of a missing field)
printf '%s\n' '{"id":1,"a":{"type":"LineString","coordinates":[[0,0],[1,0]]},"b":{"type":"LineString","coordinates":[[0,0.5],[1,0.5]]}}' \
  '{"id":2,"a":null,"b":{"type":"LineString","coordinates":[[0,0],[1,0]]}}' '{"id":3,"b":{"type":"LineString","coordinates":[[0,0],[1,0]]}}' \
  '{"id":4,"a":{"type":"Point","coordinates":[]},"b":{"type":"LineString","coordinates":[[0,0],[1,0]]}}' > "$T/frn.json"
SUPER=$S sh "$B/../scripts/geo-frechet.sh" "$T/frn.json" "$T/frn.bsup" > /dev/null 2>&1 || echo '{fix:"T19 frechet of null",r:"script failed"}'
$S $L -s -c "values {id, d:is_error(d) ? under(d).message : d} | sort id | aggregate r:=collect(this) | values {fix:'T19 frechet of null', r}" "$T/frn.bsup"
# T20 (2.0): geo-overlay.sh when a side has only invalid rows, or none left: the result of the other side alone
# (nothing for an intersection, A for a difference, ...), then the error rows, exit 0 (before, as in 1.x: exit 1,
# "empty transaction", no output)
printf '%s\n' '{"fid":1,"geometry":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}' \
  '{"fid":2,"geometry":null}' > "$T/s20a.json"
printf '%s\n' '{"fid":10,"geometry":null}' '{"fid":11,"geometry":{"type":"Point","coordinates":[1,2]}}' > "$T/s20b.json"
printf '%s\n' '{"fid":5,"geometry":null}' > "$T/s20n.json"
for ov in "intersection s20a s20b" "difference s20a s20b" "union s20a s20b" "symdifference s20n s20a" "difference s20n s20a"; do
  set -- $ov
  rm -f "$T/s20.bsup"
  if SUPER=$S sh "$B/../scripts/geo-overlay.sh" "$1" "$T/$2.json" "$T/$3.json" "$T/s20.bsup" > /dev/null 2>&1; then
    $S $L -s -c "values {...this, geometry:is_error(geometry) ? 'E' : geo_kind(geometry)} | aggregate r:=collect(this)
      | values {fix:'T20 overlay $1 $2 $3', r}" "$T/s20.bsup"
  else echo "{fix:\"T20 overlay $1 $2 $3\",r:\"exit 1\"}"; fi
done
# T21 (2.0): geo-build.sh -polygons gives {g, geometry: the error} for a geometry null, absent, not a polygon, not a
# geometry or empty, after the polygons (before, as in 1.x: no row)
printf '%s\n' '{"g":1,"geometry":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}' \
  '{"g":2,"geometry":null}' '{"g":3}' '{"g":4,"geometry":{"type":"Point","coordinates":[1,2]}}' '{"g":5,"geometry":"POLYGON((0 0,1 0,1 1,0 0))"}' \
  '{"g":6,"geometry":{"type":"Polygon","coordinates":[]}}' > "$T/b21.json"
SUPER=$S sh "$B/../scripts/geo-build.sh" -polygons "$T/b21.json" "$T/b21.bsup" > /dev/null 2>&1 || echo '{fix:"T21 build -polygons",r:"script failed"}'
$S $L -s -c "values {g, r:is_error(geometry) ? under(geometry).message : geo_kind(geometry)} | aggregate r:=collect(this)
  | values {fix:'T21 build -polygons', r}" "$T/b21.bsup"
# T22 (2.0): the error rows of geo-overlay.sh in the same order in both forms (by side, then fid; before: sorted by
# their value, whose type differs from one form to the other)
SUPER=$S sh "$B/../scripts/geo-overlay.sh" intersection "$T/ovA.json" "$T/ovB.json" "$T/o22g.bsup" > /dev/null 2>&1 || true
$S $L -o "$T/ovBt.bsup" -c "values {fid, geometry:geometry is null ? null : geo_typed(geometry)}" "$T/ovB.json"
SUPER=$S sh "$B/../scripts/geo-overlay.sh" intersection "$T/ovAt.bsup" "$T/ovBt.bsup" "$T/o22t.bsup" > /dev/null 2>&1 || true
g22=$($S -f line -c "where is_error(geometry) | drop geometry | values f'{this}' | aggregate r:=collect(this) | values f'{r}'" "$T/o22g.bsup" 2>/dev/null)
t22=$($S -f line -c "where is_error(geometry) | drop geometry | values f'{this}' | aggregate r:=collect(this) | values f'{r}'" "$T/o22t.bsup" 2>/dev/null)
$S -s -c "values {fix:'T22 overlay errors in the same order in both forms', r:'$g22' == '$t22', g:'$g22'}"
# T23 (2.0): geo-concavehull.sh on empty geometries: the row with the error "an empty geometry" (before: an internal
# error wrapped, or the driver failed on a layer of empty geometries only)
printf '%s\n' '{"fid":1,"geometry":{"type":"Polygon","coordinates":[]}}' '{"fid":2,"geometry":{"type":"Point","coordinates":[]}}' > "$T/c23.json"
SUPER=$S sh "$B/../scripts/geo-concavehull.sh" 0.3 "$T/c23.json" "$T/c23.bsup" > /dev/null 2>&1 || echo '{fix:"T23 concave hull of empty geometries",r:"script failed"}'
$S $L -s -c "values {fid, r:is_error(geometry) ? under(geometry).message : geo_kind(geometry)} | aggregate r:=collect(this)
  | values {fix:'T23 concave hull of empty geometries', r}" "$T/c23.bsup" 2>/dev/null || true
# T24 (2.0): the polygons of a MultiPolygon built by geo-build.sh in the order of their shell, the same bytes on every
# run (before: in the order collect gave them, which changed from run to run, 1 run in 3 on this union)
$S -j -c 'where geometry.type == "Polygon" | values {fid, geometry} | head 6' validation/buffer/sample.jsonl > "$T/u24.json"
for i in 1 2 3 4 5 6 7 8; do
  SUPER=$S sh "$B/../scripts/geo-overlay.sh" union "$T/u24.json" - "$T/u24.$i.bsup" > /dev/null 2>&1 || true
done
n24=$(cksum "$T"/u24.*.bsup | awk '{print $1}' | sort -u | wc -l | tr -d ' ')
$S -s -c "values {fix:'T24 union: the same bytes on 8 runs', r:$n24 == 1}"
# T25 (2.0): a GeoJSON layer with a row without the field geometry: the other rows keep their geometry as given (the
# bbox before coordinates, the int64 numbers), the bytes of 1.x (before: written again from the typed form)
printf '%s\n' '{"fid":1,"geometry":{"type":"Polygon","bbox":[0,0,4,4],"coordinates":[[[0,0],[4,0],[4,4],[0,4],[0,0]]],"id":"x"}}' \
  '{"fid":3,"name":"absent"}' > "$T/s25.json"
SUPER=$S sh "$B/../scripts/geo-subdivide.sh" 256 "$T/s25.json" "$T/s25.bsup" > /dev/null 2>&1 || echo '{fix:"T25 a row without geometry",r:"script failed"}'
$S -s -c "where fid == 1 | values {fix:'T25 a row without geometry', r:f'{geometry}'}" "$T/s25.bsup"
# T26: the two diagonals of one grid cell (1e-7 degree), one in each layer: snap rounding with closed hot pixels sent
# each diagonal through the four pixels of the cell, two of them at the same position along it, and the zigzags still
# crossed (geo-build: segments without a successor; a layer of 7,191 polygons overlaid with one of 1,342).
# Half-open pixels: each operation builds, and the intersection is the triangle the crossing snaps to
printf '%s\n' '{"fid":1,"geometry":{"type":"Polygon","coordinates":[[[-70,45],[-69.9999999,45.0000001],[-70.000005,45.00001],[-70,45]]]}}' > "$T/d26a.json"
printf '%s\n' '{"fid":1,"geometry":{"type":"Polygon","coordinates":[[[-70,45.0000001],[-69.9999999,45],[-69.999994,45.00001],[-70,45.0000001]]]}}' > "$T/d26b.json"
for op in intersection difference union symdifference; do
  if SUPER=$S sh "$B/../scripts/geo-overlay.sh" $op "$T/d26a.json" "$T/d26b.json" "$T/d26.bsup" > /dev/null 2>&1; then
    $S $L -s -c "aggregate n:=count(), m2:=sum(round(st_area(geometry) * 1000.0) / 1000.0) | values {fix:'T26 diagonals of one cell: $op', r:this}" "$T/d26.bsup"
  else echo "{fix:\"T26 diagonals of one cell: $op\",r:\"script failed\"}"; fi
done
SUPER=$S sh "$B/../scripts/geo-overlay.sh" intersection "$T/d26a.json" "$T/d26b.json" "$T/d26i.bsup" > /dev/null 2>&1 && \
  $S $L -s -c "values {fix:'T26 intersection', r:geo_untyped(geometry).coordinates}" "$T/d26i.bsup"
# T27: the measures on projected coordinates (EPSG:32198, metres) were geodesic, on values taken for degrees, and
# gave wrong answers without an error; now planar (a coordinate beyond 360): a square of 1 km with a hole of 100 m
P27='const sq = {type:"Polygon",coordinates:[[[-500000.0,200000.0],[-499000.0,200000.0],[-499000.0,201000.0],[-500000.0,201000.0],[-500000.0,200000.0]],[[-499800.0,200200.0],[-499700.0,200200.0],[-499700.0,200300.0],[-499800.0,200300.0],[-499800.0,200200.0]]]}
const pt = {type:"Point",coordinates:[-498000.0,200500.0]}'
$S $L -s -c "$P27 values {fix:'T27 measures on EPSG:32198', r:[st_area(sq), st_perimeter(sq), st_length({type:'LineString',coordinates:[[-500000.0,200000.0],[-497000.0,204000.0]]}), st_distance(sq, pt), st_distance(pt, sq), st_distancesphere(pt, sq), st_distance({type:'Point',coordinates:[-499750.0,200250.0]}, sq), st_distance({type:'Point',coordinates:[-499900.0,200500.0]}, sq)], w:[st_dwithin(sq, pt, 1000.0), st_dwithin(sq, pt, 999.0)], c:geo_untyped(st_closestpoint(sq, pt)).coordinates}"
# T28: on projected coordinates, st_azimuth, st_project, the linear referencing functions, st_linelocatepoint,
# st_segmentize, geo_area, geo_near_boxes and geo_point_distance were still geodesic; now planar (a coordinate beyond 360)
P28='const t28l = {type:"LineString",coordinates:[[-500000.0,200000.0],[-499000.0,200000.0],[-499000.0,201000.0]]}
const t28p = {type:"Point",coordinates:[-500000.0,200000.0]}'
$S $L -s -c "$P28 values {fix:'T28 lines and directions on EPSG:32198', i:st_lineinterpolatepoint(t28l, 0.25).coordinates, s:st_linesubstring(t28l, 0.25, 0.75).coordinates, l:st_linelocatepoint(t28l, {type:'Point',coordinates:[-498900.0,200500.0]}), z:[st_azimuth(t28p, {type:'Point',coordinates:[-499000.0,201000.0]}), st_azimuth(t28p, {type:'Point',coordinates:[-500000.0,199000.0]})], p:st_project(t28p, 1000.0, pi() / 2.0).coordinates, g:len(st_segmentize(t28l, 400.0).coordinates)}"
Q28='{type:"Polygon",coordinates:[[[-500000.0,200000.0],[-499000.0,200000.0],[-499000.0,201000.0],[-500000.0,201000.0],[-500000.0,200000.0]],[[-499800.0,200200.0],[-499700.0,200200.0],[-499700.0,200300.0],[-499800.0,200300.0],[-499800.0,200200.0]]]}'
$S $L -o "$T/p28.bsup" -c "values {code:'sq', geometry:$Q28} | geo_polygons"
$S $L -o "$T/e28.bsup" -c "geo_edge_rows" "$T/p28.bsup"
$S $L -s -c "values {pid:1, geometry:$Q28} | geo_area | values {fix:'T28 geo_area on EPSG:32198', r:a}"
$S $L -s -c "values {pid:1, lon:-498000.0, lat:200500.0}, {pid:2, lon:-499750.0, lat:200250.0}, {pid:3, lon:-499900.0, lat:200500.0}
  | join (from '$T/p28.bsup' | values {fid, xmin, ymin, xmax, ymax}) as {P, B} on true
  | values {...P, ...B} | geo_near_boxes
  | join (from '$T/e28.bsup') as {N, E} on N.fid = E.fid
  | values {pid:N.pid, fid:N.fid, lon:N.lon, lat:N.lat, cy:E.cy, x1:E.x1, y1:E.y1, x2:E.x2, y2:E.y2}
  | geo_point_distance | sort pid | aggregate d:=collect(d) | values {fix:'T28 geo_point_distance on EPSG:32198', r:d}"
# T29: st_makepolygon of a line that is not closed gave a polygon, and st_area a wrong area without an error (a
# triangle of 42.4 km2, its last position left out: 25 745 km2); now the error of st_polygon
P29='const t29o = {type:"LineString",coordinates:[[-71.3,46.8],[-71.2,46.8],[-71.25,46.9]]}
const t29c = {type:"LineString",coordinates:[[-71.3,46.8],[-71.2,46.8],[-71.25,46.9],[-71.3,46.8]]}'
$S $L -s -c "$P29 values {fix:'T29 st_makepolygon of a ring not closed', open:under(st_makepolygon(t29o)).message, short:under(st_makepolygon({type:'LineString',coordinates:[[0,0],[1,0],[0,0]]})).message, area:is_error(st_area(st_makepolygon(t29o))), closed_km2:round(st_area(st_makepolygon(t29c)) / 1e4) / 100, polygon:under(st_polygon(t29o, 4326)).message}"
# T30: geo_prepare_knn, geo_knn, geo_knn_others, geo_dbscan, geo_voronoi and geo_delaunay take longitude and
# latitude; on projected coordinates (EPSG:32198) they gave wrong neighbours, distances, clusters and cells without
# an error; now an error that names the row (and the row is left out of the tables)
K="-attach $T/k30"
KL="-I $B/geo-types.spq -I $B/geo.spq -I $B/geo-rel.spq -I $B/st.spq -I $B/st-extra.spq -I $B/geo-knn.spq -I $B/geo-voronoi.spq"
$S db init -q "$T/k30" > /dev/null
for t in "key geo_knn_points" "key geo_knn_counts" "tid k"; do $S db create $K -q -orderby $t; done
printf '%s\n' '{"layer":"ll","tid":1,"lon":-71.21,"lat":46.81}' '{"layer":"ll","tid":2,"lon":-71.25,"lat":46.8}' \
  '{"layer":"ll","tid":3,"lon":-71.19,"lat":46.85}' '{"layer":"pj","tid":1,"lon":-206469.09,"lat":316633.56}' \
  '{"layer":"pj","tid":2,"lon":-209557.76,"lat":315640.7}' | $S db $K load -q -use k -
$S db $K $KL -s -c "from k | geo_prepare_knn | where is_error(this) | sort under(this).on.tid
  | values {fix:'T30 geo_prepare_knn on EPSG:32198', r:under(this).message, tid:under(this).on.tid}"
$S db $K $KL -s -c "from geo_knn_points | aggregate n:=count() by layer | sort layer | values {fix:'T30 prepared layers', r:this}"
$S db $K $KL -s -c "from k | where layer == 'pj' | values {pid:tid, lon, lat} | geo_knn 'll', 1 | sort under(this).on.pid
  | values {fix:'T30 geo_knn on EPSG:32198', r:under(this).message, pid:under(this).on.pid}"
$S db $K $KL -s -c "from k | where layer == 'pj' | values {pid:tid, lon, lat} | geo_knn_others 'll', 1 | where is_error(this) | count()
  | values {fix:'T30 geo_knn_others on EPSG:32198', errors:this}"
$S db $K $KL -s -c "from k | where layer == 'pj' | values {pid:tid, lon, lat} | geo_dbscan 'll', 3300, 2 | where is_error(this) | count()
  | values {fix:'T30 geo_dbscan on EPSG:32198', errors:this}"
$S db $K $KL -s -c "from k | where layer == 'pj' and tid == 1 | values {pid:tid, lon, lat} | geo_voronoi 'll', [-71.4,46.7,-71.0,46.95], 0
  | values {fix:'T30 geo_voronoi on EPSG:32198', r:under(this).message}"
$S db $K $KL -s -c "from k | where layer == 'll' and tid == 1 | values {pid:tid, lon, lat} | geo_delaunay 'll', [-210000.0,313000.0,-200000.0,322000.0]
  | values {fix:'T30 geo_delaunay with a box in metres', r:under(this).message}"
$S db $K $KL -s -c "from k | where layer == 'll' | values {pid:tid, lon, lat} | geo_knn_others 'll', 1
  | values {fix:'T30 geo_knn in longitude and latitude', r:{pid, tid, km:round(d / 10.0) / 100}}"
# T31: the query and the files of -I share one scope, and a declared name comes before a field of the same name: a
# constant declared at the top of a query (const b = 1) replaced the field b inside the library (st_contains of the
# unit square and its centre gave false; geo-formats.spq would not even compile with const k).  A constant declared in
# a scope of its own, between parentheses, is seen by the query alone: the same answers with 26 constants a to z
C31=$(for n in a b c d e f g h i j k l m n o p q r s t u v w x y z; do printf 'const %s = 7 ' $n; done)
Q31="values {fix:'T31 constants in a scope of their own', r:[st_contains(st_makeenvelope(0, 0, 1, 1), st_point(0.5, 0.5)), round(st_area(st_makeenvelope(-71.3, 46.8, -71.2, 46.9))), geo_untyped(st_geomfromwkb(st_asbinary(st_makeenvelope(0, 0, 1, 1)))).coordinates, round(st_distance(st_point(-71.2, 46.8), st_point(-71.3, 46.9)))]}"
$S $L -s -c "$Q31"
$S $L -s -c "( $C31 $Q31 )"
# T32: geo_knn with N = 0 stopped the query (head 0 is refused when the query is compiled) instead of giving the
# error on N
$S db $K -I $B/geo-types.spq -I $B/geo.spq -I $B/geo-knn.spq -s -c "values {pid:1,lon:-71.0,lat:46.0} | geo_knn 'll', 0
  | values {fix:'T32 geo_knn with N = 0', r:under(this).message}" 2> /dev/null || echo '{fix:"T32 geo_knn with N = 0",failed:true}'
# T33: geo_prepare_area and geo_prepare_lines took projected coordinates (EPSG:32198) for degrees: geo_crossings found
# no crossing and geo_intersection_area gave no row, without an error (2,133 km2 in longitude and latitude); now an
# error that names the polygon or the line, which is left out of the tables
$S db $I $GA -s -c "values {layer:'rp', fid:1, geometry:{type:'MultiPolygon',coordinates:[[[[-192648.49,253903.14],[-115604.14,251749.3],[-114440.0,307000.0],[-191000.0,309000.0],[-192648.49,253903.14]]]]}},
  {layer:'rp', fid:2, geometry:{type:'MultiPolygon',coordinates:[[[[-71.0,46.25],[-70.0,46.25],[-70.0,46.75],[-71.0,46.75],[-71.0,46.25]]]]}}
  | geo_prepare_area | where is_error(this) | values {fix:'T33 geo_prepare_area on EPSG:32198', r:under(this)}" 2> /dev/null || true
$S db $I $GA -s -c "values {layer:'lp', fid:1, geometry:{type:'MultiLineString',coordinates:[[[-200000.0,250000.0],[-100000.0,260000.0]]]}}
  | geo_prepare_lines | where is_error(this) | values {fix:'T33 geo_prepare_lines on EPSG:32198', r:under(this)}" 2> /dev/null || true
$S db $I $GA -s -c "from geo_aedges | where layer == 'rp' or layer == 'lp' | aggregate n:=count() by layer | sort layer | values {fix:'T33 prepared', r:this}"
# T34: geo_prepare_locate, geo_prepare and geo_prepare_valid took projected coordinates (EPSG:32198) for degrees:
# geo_locate found no polygon for the centre of a square, and geo_validate found the hole of a 100 km square outside
# its shell (the orientation tests overflow int64), without an error; now an error that names the polygon, left out
# of the tables.  geo_locate on the layer in degrees finds the point in degrees
for t in "fid geo_rings" "eid geo_edges" "key geo_cells" "fid geo_vrings" "fid geo_vedges" "key geo_vcells" "key geo_vbands" "fid geo_vpairs"; do $S db create $I -q -orderby $t; done
P34="values {layer:'l34', fid:1, geometry:{type:'MultiPolygon',coordinates:[[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]]}},
  {layer:'p34', fid:1, geometry:{type:'MultiPolygon',coordinates:[[[[-600000.0,200000.0],[-500000.0,200000.0],[-500000.0,300000.0],[-600000.0,300000.0],[-600000.0,200000.0]],[[-560000.0,250000.0],[-540000.0,250000.0],[-540000.0,260000.0],[-560000.0,260000.0],[-560000.0,250000.0]]]]}}"
for op in geo_prepare_locate geo_prepare; do
  $S db $I -I $B/geo-rel.spq -s -c "$P34 | $op | where is_error(this) | values {fix:'T34 $op on EPSG:32198', r:under(this)}" 2> /dev/null || true
done
$S db $I -I $B/geo-rel.spq -I $B/geo-valid.spq -s -c "$P34 | geo_prepare_valid | where is_error(this) | values {fix:'T34 geo_prepare_valid on EPSG:32198', r:under(this)}" 2> /dev/null || true
$S db $I -I $B/geo-rel.spq -s -c "values {pid:1, lon:-71.25, lat:46.85} | geo_locate 'l34'
  | values {fix:'T34 geo_locate', r:this}" 2>&1
$S db $I -I $B/geo-rel.spq -s -c "from geo_boxes | where layer == 'l34' or layer == 'p34' | aggregate n:=count() by layer | sort layer | values {fix:'T34 prepared', r:this}"
# T35: geo_prepare_area of several layers in one query took the orientation of a ring from the rings of the same rid
# in every layer, and its hole flag from any of them (grouped by rid, which is unique within a layer only).  a: a
# square of 0.2 degree with a hole; b, fid 1 too: two squares, the second across a and its hole.  Ring 2 is a's hole
# and b's second shell: before, in this order, an error (crossings that do not alternate); a ∩ b is 127.3 km2
printf '%s\n' \
  '{"layer":"o35a","fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.3,46.7],[-71.1,46.7],[-71.1,46.9],[-71.3,46.9],[-71.3,46.7]],[[-71.25,46.75],[-71.25,46.85],[-71.15,46.85],[-71.15,46.75],[-71.25,46.75]]]]}}' \
  '{"layer":"o35b","fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.5,46.7],[-71.4,46.7],[-71.4,46.8],[-71.5,46.8],[-71.5,46.7]]],[[[-71.2,46.6],[-71.0,46.6],[-71.0,47.0],[-71.2,47.0],[-71.2,46.6]]]]}}' \
  > "$T/o35.json"
O="-attach $T/o35"
$S db init -q "$T/o35" > /dev/null
for t in "eid geo_aedges" "key geo_acells" "key geo_bands" "fid geo_boxes" "a geo_across" "fid ia"; do $S db create $O -q -orderby $t; done
$S db $O load -q -use ia "$T/o35.json"
$S db $O $GA -o /dev/null -c "from ia | geo_prepare_area"
$S db $O $GA -o /dev/null -c "geo_crossings 'o35a', 'o35b' | load geo_across" 2> /dev/null || true
$S db $O $GA -s -c "geo_intersection_area 'o35a', 'o35b' | values {fix:'T35 two layers prepared together', r:is_error(this) ? under(this).message[0:48] : {a, b, km2:round(m2 / 1e4) / 100}}" 2>&1 || true
# T36: the readers of WKT and WKB read a ring that is not closed, or of fewer than 4 positions, and st_area gave a
# wrong area without an error; now an error that names the function, as PostGIS.  GeoJSON is read as it is, as
# PostGIS's ST_GeomFromGeoJSON (no check of closure in liblwgeom's GeoJSON reader)
L36="-I $B/geo-types.spq -I $B/geo.spq -I $B/geo-rel.spq -I $B/st.spq -I $B/st-extra.spq -I $B/geo-formats.spq"
$S $L36 -s -c "const t36 = {type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.25,46.9]]]}
  values {fix:'T36 WKT and WKB of a ring not closed',
    wkt:under(st_geomfromtext('POLYGON((-71.3 46.8,-71.2 46.8,-71.25 46.9))')).message,
    short:under(st_geomfromtext('POLYGON((0 0,1 0,0 0))')).message,
    ewkt:under(st_geomfromewkt('SRID=4326;MULTIPOLYGON(((0 0,1 0,1 1,0 0)),((5 5,6 5,6 6)))')).message,
    gc:under(st_geomfromtext('GEOMETRYCOLLECTION(POINT(1 2),POLYGON((0 0,1 0,1 1)))')).message,
    wkb:under(st_geomfromwkb(st_asbinary(t36))).message, ewkb:under(st_geomfromewkb(st_asewkb(t36))).message,
    closed_km2:round(st_area(st_geomfromtext('POLYGON((-71.3 46.8,-71.2 46.8,-71.25 46.9,-71.3 46.8))')) / 1e4) / 100,
    empty:geo_untyped(st_geomfromtext('POLYGON EMPTY')).coordinates,
    geojson:is_error(st_geomfromgeojson('{\"type\":\"Polygon\",\"coordinates\":[[[0,0],[1,0],[1,1]]]}'))}"
} > "$T/out.sup"
if cmp -s "$T/out.sup" validation/fixes/expected.sup; then echo "fixes: same results"; else diff "$T/out.sup" validation/fixes/expected.sup | head -80; exit 1; fi
