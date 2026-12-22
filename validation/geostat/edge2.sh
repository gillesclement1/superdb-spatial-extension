#!/bin/sh
# shellcheck disable=SC2086  # $L is split on purpose (super -I options)
# usage: sh validation/geostat/edge2.sh WORKDIR   (prints one line per case; validate2.sh compares them with
# expected-edge2.sup)
# Edge cases of lot 2 (lib/geo-perm.spq and the files after it): null and NaN values, variance 0, islands, bad
# parameters, seeds, a unit its own neighbour, too few units.
set -eu
cd "$(dirname "$0")/../.."
S=${SUPER:-super}
L="-I lib/geo.spq -I lib/geo-rel.spq -I lib/geo-knn.spq -I lib/st.spq -I lib/st-extra.spq -I lib/geo-stats.spq -I lib/geo-points.spq -I lib/geo-perm.spq -I lib/geo-pattern.spq -I lib/geo-autocorr.spq"
T=$1/edge2
rm -rf "$T"; mkdir -p "$T"
A="-attach $T/lake"
$S db init -q "$T/lake" > /dev/null
for t in "wid geo_weights" "key geo_knn_points" "key geo_knn_counts"; do $S db create $A -q -orderby $t; done
# a chain 1-2-3-4-5-6 (both directions), 7 an island, and a pair (8, 99) whose 99 has no value
for p in "1 2" "2 3" "3 4" "4 5" "5 6" "8 99"; do
  set -- $p
  echo "{wid:\"c\",i:$1,j:$2,w:1.}"; echo "{wid:\"c\",i:$2,j:$1,w:1.}"
done > "$T/w.sup"
# the chain with each unit its own neighbour
for k in 1 2 3 4 5 6; do echo "{wid:\"cs\",i:$k,j:$k,w:1.}"; done >> "$T/w.sup"
grep '"c"' "$T/w.sup" | sed 's/"c"/"cs"/' >> "$T/w.sup"
$S db $A load -q -use geo_weights "$T/w.sup"
c() { printf '%s\t' "$1"; shift; $S db $A $L -s -c "$@" 2>&1 | tr '\n' ' ' | sed 's/ *$//'; echo; }
V='values {id:1,v:1.},{id:2,v:2.},{id:3,v:4.},{id:4,v:3.},{id:5,v:6.},{id:6,v:5.},{id:7,v:9.},{id:8,v:2.}'
T01='values {id:1,v:0.1},{id:2,v:0.1},{id:3,v:0.1},{id:4,v:0.1},{id:5,v:0.1},{id:6,v:0.1}'
# ---------------------------------------------------------------- permutations
c "moran_mc: NSIM 0, 10000, 2.5, '9'" "$V | geo_moran_mc 'c', 0, 1"
c "moran_mc: NSIM 10000" "$V | geo_moran_mc 'c', 10000, 1"
c "moran_mc: NSIM 2.5" "$V | geo_moran_mc 'c', 2.5, 1"
c "moran_mc: seed 0, seed 1.5, seed '1'" "$V | geo_moran_mc 'c', 9, 0"
c "moran_mc: seed 1.5" "$V | geo_moran_mc 'c', 9, 1.5"
c "moran_mc: seed '1'" "$V | geo_moran_mc 'c', 9, '1'"
c "moran_mc: a null and a NaN value (errors), the rest tested" "$V, {id:9,v:null}, {id:10,v:0.0 / 0.0} | geo_moran_mc 'c', 9, 1 | values is_error(this) ? this : {n, nsim}"
c "moran_mc: six times 0.1 (variance 0)" "$T01 | geo_moran_mc 'c', 9, 1"
c "moran_mc: no unit with a neighbour" "values {id:7,v:1.},{id:20,v:2.} | geo_moran_mc 'c', 9, 1"
c "moran_mc: unknown weights" "$V | geo_moran_mc 'nothing', 9, 1"
c "moran_mc: no value" "$V | where false | geo_moran_mc 'c', 9, 1"
c "moran_mc: NSIM 1 (p_greater 0.5 or 1)" "$V | geo_moran_mc 'c', 1, 1 | values {nsim, rank, p_greater, var}"
c "moran_mc: the same seed twice, another seed" "$V | geo_moran_mc 'c', 99, 4 | values mean | fork (pass) (values 0 | join ($V | geo_moran_mc 'c', 99, 4) on true | values right.mean) (values 0 | join ($V | geo_moran_mc 'c', 99, 5) on true | values right.mean) | aggregate s:=collect(this) | values {same:s[0] == s[1] or s[0] == s[2] or s[1] == s[2], n:len(s)}"
c "moran_mc: n 6 with islands 7 and 8 left out of n (spdep adjust.n)" "$V | geo_moran_mc 'c', 99, 4 | values {n, I:round(I * 1e9) / 1e9}"
c "moran_mc: all the permutations of 1..4 on a chain (24 < NSIM: draws with repetitions)" "values {id:1,v:1.},{id:2,v:2.},{id:3,v:3.},{id:4,v:4.} | geo_moran_mc 'c', 999, 2 | values {rank, p_greater:round(p_greater * 1e6) / 1e6}"
c "lisa_perm: NSIM 0, seed 0 (one error each)" "$V | geo_lisa_perm 'c', 0, 1"
c "lisa_perm: seed 0" "$V | geo_lisa_perm 'c', 9, 0"
c "lisa_perm: the island 7 (no simulation: nulls)" "$V | geo_lisa_perm 'c', 99, 1 | where id == 7"
c "lisa_perm: six times 0.1 (variance 0)" "$T01 | geo_lisa_perm 'c', 9, 1"
c "lisa_perm: two units" "values {id:1,v:1.},{id:2,v:2.} | geo_lisa_perm 'c', 9, 1"
c "lisa_perm: a unit its own neighbour" "$V | geo_lisa_perm 'cs', 9, 1"
c "lisa_perm: a null value (error), the rest tested" "$V, {id:9,v:null} | geo_lisa_perm 'c', 9, 1 | values is_error(this) ? this : {id} | count()"
c "lisa_perm: the same seed twice" "$V | geo_lisa_perm 'c', 99, 4 | aggregate s:=sum(e_ii) | values s | fork (pass) (values 0 | join ($V | geo_lisa_perm 'c', 99, 4 | aggregate s:=sum(e_ii)) on true | values right.s) | aggregate a:=collect(this) | values a[0] == a[1]"
c "lisa_perm: p_sim and p_folded in (0, 1], NSIM 9" "$V | geo_lisa_perm 'c', 9, 3 | where id < 7 | aggregate bad:=count() filter (p_sim <= 0.0 or p_sim > 1.0 or p_folded <= 0.0 or p_folded > 1.0), n:=count()"
c "lisa_perm: no value (no row)" "$V | where false | geo_lisa_perm 'c', 9, 1 | count()"
# ---------------------------------------------------------------- Ripley's K
R='{xmin:-206749.0, ymin:314995.0, xmax:-204749.0, ymax:315995.0}'
P3='values {lon:-71.2, lat:46.8}, {lon:-71.201, lat:46.8}, {lon:-71.2, lat:46.801}'
c "kest: RMAX 0, NaN, '1'" "$P3 | geo_kest 32198, $R, 0.0, 4"
c "kest: RMAX NaN" "$P3 | geo_kest 32198, $R, 0.0 / 0.0, 4"
c "kest: NR 0, 1001, 2.5" "$P3 | geo_kest 32198, $R, 100.0, 0"
c "kest: NR 1001" "$P3 | geo_kest 32198, $R, 100.0, 1001"
c "kest: NR 2.5" "$P3 | geo_kest 32198, $R, 100.0, 2.5"
c "kest: unknown EPSG (one error)" "$P3 | geo_kest 9999, $R, 100.0, 4"
c "kest: unknown EPSG, a polygon window (one error)" "$P3 | geo_kest 9999, {type:'Polygon',coordinates:[[[-71.3,46.7],[-71.1,46.7],[-71.1,46.9],[-71.3,46.7]]]}, 100.0, 4"
c "kest: a window not a window (one error)" "$P3 | geo_kest 32198, 'x', 100.0, 4"
c "kest: xmin >= xmax" "$P3 | geo_kest 32198, {xmin:1.0, ymin:0.0, xmax:1.0, ymax:2.0}, 100.0, 4"
c "kest: a polygon of no area" "$P3 | geo_kest 32198, {type:'Polygon',coordinates:[[[-71.3,46.7],[-71.1,46.7],[-71.3,46.7],[-71.3,46.7]]]}, 100.0, 4"
c "kest: a ring of 3 positions" "$P3 | geo_kest 32198, {type:'Polygon',coordinates:[[[-71.3,46.7],[-71.1,46.7],[-71.3,46.7]]]}, 100.0, 4"
c "kest: a point outside, a null and a string coordinate (errors), 3 left" "$P3, {lon:-70.0, lat:46.8}, {lon:null, lat:46.8}, {lon:'a', lat:46.8} | geo_kest 32198, $R, 200.0, 2 | values is_error(this) ? this : {r, n}"
c "kest: a single point" "values {lon:-71.2, lat:46.8} | geo_kest 32198, $R, 100.0, 4"
c "kest: no point" "$P3 | where false | geo_kest 32198, $R, 100.0, 4"
c "kest: two points at the same place (d = 0 counts at r = 0)" "values {lon:-71.2, lat:46.8}, {lon:-71.2, lat:46.8}, {lon:-71.201, lat:46.8} | geo_kest 32198, $R, 100.0, 1 | values {r, un, border, trans, iso}"
c "kest: the border correction with no point far enough from the edge (null; R NaN)" "$P3 | geo_kest 32198, $R, 1000.0, 2 | values {r, border}"
c "kest: r beyond half the diagonal (trans and iso null)" "$P3 | geo_kest 32198, $R, 1200.0, 2 | values {r, trans, iso}"
c "kest: a polygon window (trans and iso null)" "$P3 | geo_kest 32198, {type:'Polygon',coordinates:[[[-71.3,46.7],[-71.1,46.7],[-71.1,46.9],[-71.3,46.9],[-71.3,46.7]]]}, 100.0, 1 | values {r, n, un, trans, iso}"
c "kest: a MultiPolygon of two squares, a point in each" "values {lon:-71.25, lat:46.75}, {lon:-71.15, lat:46.85} | geo_kest 32198, {type:'MultiPolygon',coordinates:[[[[-71.3,46.7],[-71.2,46.7],[-71.2,46.8],[-71.3,46.8],[-71.3,46.7]]],[[[-71.2,46.8],[-71.1,46.8],[-71.1,46.9],[-71.2,46.9],[-71.2,46.8]]]]}, 100.0, 1 | values {r, n, area:round(area / 1e6)}"
c "kest: a point in the hole (error), one in the polygon (fewer than 2)" "values {lon:-71.2, lat:46.8}, {lon:-71.25, lat:46.75} | geo_kest 32198, {type:'Polygon',coordinates:[[[-71.3,46.7],[-71.1,46.7],[-71.1,46.9],[-71.3,46.9],[-71.3,46.7]],[[-71.22,46.78],[-71.22,46.82],[-71.18,46.82],[-71.18,46.78],[-71.22,46.78]]]}, 100.0, 1 | values is_error(this) ? this : {n}"
c "kest: 4,500 points at one place (more than 20,000,000 pairs: refused at once)" "values _st_range(4500) | unnest this | values {lon:-71.2, lat:46.8} | geo_kest 32198, $R, 100.0, 4"
# ---------------------------------------------------------------- quadrats and the chi-squared distribution
c "quadrat: NX 0, NX 2.5, 101 x 100 quadrats (one error each)" "$P3 | geo_quadrat_test 32198, $R, 0, 2"
c "quadrat: NX 2.5" "$P3 | geo_quadrat_test 32198, $R, 2.5, 2"
c "quadrat: 101 x 100" "$P3 | geo_quadrat_test 32198, $R, 101, 100"
c "quadrat: a single quadrat (df 0)" "$P3 | geo_quadrat_test 32198, $R, 1, 1"
c "quadrat: unknown EPSG (one error)" "$P3 | geo_quadrat_test 9999, $R, 2, 2"
c "quadrat: no point" "$P3 | where false | geo_quadrat_test 32198, $R, 2, 2"
c "quadrat: a point outside (error), 3 in 2 x 1 (2 and 1)" "$P3, {lon:-70.0, lat:46.8} | geo_quadrat_test 32198, $R, 2, 1 | values is_error(this) ? this : {n, tiles, X2, df, p:round(p * 1e9) / 1e9, quadrats:[unnest quadrats | values {i, j, observed, expected}]}"
c "quadrat: an L-shaped polygon, 2 x 2 (the empty corner quadrat left out: 3 quadrats, df 2), a point in each" "values {lon:-71.28, lat:46.72}, {lon:-71.15, lat:46.72}, {lon:-71.28, lat:46.88} | geo_quadrat_test 32198, {type:'Polygon',coordinates:[[[-71.3,46.7],[-71.1,46.7],[-71.1,46.78],[-71.25,46.78],[-71.25,46.9],[-71.3,46.9],[-71.3,46.7]]]}, 2, 2 | values {n, tiles, df, quadrats:[unnest quadrats | values {i, j, observed}]}"
c "chisq: null, df 0, df -1, x < 0, x 0, x Inf, NaN" "values geo_chisq_sf(null, 3), geo_chisq_sf(1.0, 0), geo_chisq_sf(1.0, -1), geo_chisq_sf(-1.0, 3), geo_chisq_cdf(0.0, 3), geo_chisq_sf(1.0 / 0.0, 3), geo_chisq_sf(0.0 / 0.0, 3)"
c "chisq: df 2 is exp(-x / 2) (x = 4: 0.1353352832366127)" "values geo_chisq_sf(4.0, 2)"
# ---------------------------------------------------------------- Geary, join counts, Lee
c "geary: islands 7 and 8 left out of n" "$V | geo_geary 'c' | values {n, n_islands, C:round(C * 1e9) / 1e9}"
c "geary: six times 0.1 (variance 0)" "$T01 | geo_geary 'c'"
c "geary: a null and a NaN value (errors), the rest tested" "$V, {id:9,v:null}, {id:10,v:0.0 / 0.0} | geo_geary 'c' | values is_error(this) ? this : {n}"
c "geary: fewer than 4 ids with a neighbour" "values {id:1,v:1.},{id:2,v:2.},{id:3,v:4.},{id:7,v:5.} | geo_geary 'c'"
c "geary: unknown weights" "$V | geo_geary 'nothing'"
c "geary: 1e9 + small values, as the small values (centred)" "values {id:1,v:1000000001.},{id:2,v:1000000002.},{id:3,v:1000000004.},{id:4,v:1000000003.},{id:5,v:1000000006.},{id:6,v:1000000005.} | geo_geary 'c' | values round(C * 1e12) / 1e12 | fork (pass) (values 0 | join (values {id:1,v:1.},{id:2,v:2.},{id:3,v:4.},{id:4,v:3.},{id:5,v:6.},{id:6,v:5.} | geo_geary 'c') on true | values round(right.C * 1e12) / 1e12) | aggregate a:=collect(this) | values a[0] == a[1]"
c "joincount: a null, a NaN and a record category (errors)" "$V, {id:9,v:null}, {id:10,v:0.0 / 0.0}, {id:11,v:{a:1}} | values {id, v:v is null ? null : kind(v) == 'record' or _ga_isnan(v) ? v : v > 3.0 ? 'a' : 'b'} | geo_joincount 'c' | values is_error(this) ? this : {v, n_v, jc}"
c "joincount: a category of one unit (jc 0, as spdep)" "values {id:1,v:'a'},{id:2,v:'b'},{id:3,v:'b'},{id:4,v:'b'},{id:5,v:'b'},{id:6,v:'b'} | geo_joincount 'c' | values {v, n_v, jc, E}"
c "joincount: numbers and bools as categories" "values {id:1,v:true},{id:2,v:true},{id:3,v:false},{id:4,v:false},{id:5,v:true},{id:6,v:true} | geo_joincount 'c' | values {v, n_v, jc}"
c "joincount: no pair among the rows" "values {id:7,v:'a'},{id:20,v:'b'} | geo_joincount 'c'"
c "lee: x constant (variance 0)" "values {id:1,x:1.,y:1.},{id:2,x:1.,y:2.},{id:3,x:1.,y:3.},{id:4,x:1.,y:4.} | geo_lee 'c'"
c "lee: a null, a string and a NaN (errors), the rest tested" "values {id:1,x:1.,y:2.},{id:2,x:2.,y:1.},{id:3,x:4.,y:3.},{id:4,x:3.,y:5.},{id:5,x:6.,y:4.},{id:6,x:5.,y:6.},{id:7,x:null,y:1.},{id:8,x:'a',y:1.},{id:9,x:1.,y:0.0 / 0.0} | geo_lee 'c' | values is_error(this) ? this : {n, L:round(L * 1e9) / 1e9}"
c "lee: 3 units" "values {id:1,x:1.,y:2.},{id:2,x:2.,y:1.},{id:3,x:4.,y:3.} | geo_lee 'c'"
c "lee: no unit with a neighbour" "values {id:7,x:1.,y:2.},{id:20,x:2.,y:1.},{id:21,x:4.,y:3.},{id:22,x:3.,y:3.} | geo_lee 'c'"
c "lee: x = y (L is Moran-like, positive here)" "values {id:1,x:1.,y:1.},{id:2,x:2.,y:2.},{id:3,x:4.,y:4.},{id:4,x:3.,y:3.},{id:5,x:6.,y:6.},{id:6,x:5.,y:5.} | geo_lee 'c' | values {n, L:round(L * 1e9) / 1e9}"
