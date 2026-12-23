#!/bin/sh
# shellcheck disable=SC2086  # $L is split on purpose (super -I options)
# usage: sh validation/geostat/edge2.sh WORKDIR   (prints one line per case; validate2.sh compares them with
# expected-edge2.sup)
# Edge cases of lot 2 (lib/geo-perm.spq and the files after it): null and NaN values, variance 0, islands, bad
# parameters, seeds, a unit its own neighbour, too few units.
set -eu
cd "$(dirname "$0")/../.."
S=${SUPER:-super}
L="-I lib/geo-types.spq -I lib/geo.spq -I lib/geo-rel.spq -I lib/geo-knn.spq -I lib/st.spq -I lib/st-extra.spq -I lib/geo-stats.spq -I lib/geo-points.spq -I lib/geo-perm.spq -I lib/geo-pattern.spq -I lib/geo-autocorr.spq -I lib/geo-interp.spq -I lib/geo-gw.spq -I lib/geo-emerging.spq"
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
# weights summing to 0: all 0 ("z0"), +1 and -1 ("pm")
for p in "1 2" "2 3" "3 4" "4 5" "5 6"; do
  set -- $p
  echo "{wid:\"z0\",i:$1,j:$2,w:0.}"; echo "{wid:\"z0\",i:$2,j:$1,w:0.}"
  echo "{wid:\"pm\",i:$1,j:$2,w:1.}"; echo "{wid:\"pm\",i:$2,j:$1,w:-1.}"
done >> "$T/w.sup"
# a star: unit 1 and 10,000 units around it (Cmax 10,000)
awk 'BEGIN { for (j = 2; j <= 10001; j++) { printf "{wid:\"star\",i:1,j:%d,w:1.}\n{wid:\"star\",i:%d,j:1,w:1.}\n", j, j } }' >> "$T/w.sup"
# the chain with subnormal weights (1e-320)
grep '"c"' "$T/w.sup" | sed 's/"c"/"tn"/; s/w:1\./w:1e-320/' >> "$T/w.sup"
# and with weights of 1e-160, normal numbers whose squares are subnormal
grep '"c"' "$T/w.sup" | sed 's/"c"/"tq"/; s/w:1\./w:1e-160/' >> "$T/w.sup"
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
m1=$($S db $A $L -s -c "$V | geo_moran_mc 'c', 99, 4" | tr '\n' ' ')
m2=$($S db $A $L -s -c "$V | geo_moran_mc 'c', 99, 4" | tr '\n' ' ')
m3=$($S db $A $L -s -c "$V | geo_moran_mc 'c', 99, 5" | tr '\n' ' ')
printf 'moran_mc: the same seed twice, another seed\t%s %s\n' "$([ "$m1" = "$m2" ] && echo same)" "$([ "$m1" != "$m3" ] && echo other)"
c "moran_mc: n 6 with islands 7 and 8 left out of n (spdep adjust.n)" "$V | geo_moran_mc 'c', 99, 4 | values {n, I:round(I * 1e9) / 1e9}"
c "moran_mc: all the permutations of 1..4 on a chain (24 < NSIM: draws with repetitions)" "values {id:1,v:1.},{id:2,v:2.},{id:3,v:3.},{id:4,v:4.} | geo_moran_mc 'c', 999, 2 | values {rank, p_greater:round(p_greater * 1e6) / 1e6}"
c "lisa_perm: NSIM 0, seed 0 (one error each)" "$V | geo_lisa_perm 'c', 0, 1"
c "lisa_perm: seed 0" "$V | geo_lisa_perm 'c', 9, 0"
c "lisa_perm: the island 7 (no simulation: nulls)" "$V | geo_lisa_perm 'c', 99, 1 | where id == 7"
c "lisa_perm: six times 0.1 (variance 0)" "$T01 | geo_lisa_perm 'c', 9, 1"
c "lisa_perm: two units" "values {id:1,v:1.},{id:2,v:2.} | geo_lisa_perm 'c', 9, 1"
c "lisa_perm: a unit its own neighbour" "$V | geo_lisa_perm 'cs', 9, 1"
c "lisa_perm: a null value (error), the rest tested" "$V, {id:9,v:null} | geo_lisa_perm 'c', 9, 1 | values is_error(this) ? this : {id} | count()"
l1=$($S db $A $L -s -c "$V | geo_lisa_perm 'c', 99, 4" | tr '\n' ' ')
l2=$($S db $A $L -s -c "$V | geo_lisa_perm 'c', 99, 4" | tr '\n' ' ')
l3=$($S db $A $L -s -c "$V | geo_lisa_perm 'c', 99, 5" | tr '\n' ' ')
printf 'lisa_perm: the same seed twice, another seed\t%s %s\n' "$([ "$l1" = "$l2" ] && echo same)" "$([ "$l1" != "$l3" ] && echo other)"
c "lisa_perm: n × NSIM × Cmax beyond 500,000,000 (a star of 10,000: one error, no draw)" "values 0 | unnest i:=_st_range(10001) | values {id:i + 1, v:(i % 7) * 1.0} | geo_lisa_perm 'star', 9999, 1"
c "lisa_perm: p_sim in [0, 1], p_folded in [1 / (NSIM + 1), 1], NSIM 9" "$V | geo_lisa_perm 'c', 9, 3 | where id < 7 | aggregate bad:=count() filter (p_sim < 0.0 or p_sim > 1.0 or p_folded < 0.1 or p_folded > 1.0), n:=count()"
c "lisa_perm: an extreme unit reaches p_sim 0 (rank 1 or NSIM + 1), p_folded 1 / (NSIM + 1)" "$V | geo_lisa_perm 'c', 9, 1 | where id == 2 | values {id, p_sim, p_folded}"
c "moran_mc: the observed I above every simulation (rank NSIM + 1): p_greater 1 / (NSIM + 1), p_two_sided 0" "values {id:1,v:1.},{id:2,v:2.},{id:3,v:3.},{id:4,v:4.},{id:5,v:5.},{id:6,v:6.} | geo_moran_mc 'c', 9, 3 | values {rank, p_greater, p_less, p_two_sided}"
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
# ---------------------------------------------------------------- IDW, variogram, fit
D='values {cid:1,tid:2,d:10.,v:4.},{cid:1,tid:1,d:0.,v:1.},{cid:1,tid:3,d:0.,v:9.},{cid:2,tid:1,d:3.,v:1.},{cid:2,tid:2,d:3.,v:5.},{cid:2,tid:3,d:6.,v:8.}'
c "idw: two points at distance 0 (the smaller tid); a tie at NMAX 1 (the smaller tid)" "$D | geo_idw 2.0, 1, null"
c "idw: MAXDIST below every distance of cid 2 (pred null)" "$D | geo_idw 2.0, null, 2.0"
c "idw: MAXDIST equal to the distances of cid 2 (kept)" "$D | geo_idw 2.0, null, 3.0"
c "idw: P 0 (the mean, except at distance 0)" "$D | geo_idw 0.0, null, null"
c "idw: P negative" "$D | geo_idw -1.0, null, null"
c "idw: NMAX 0" "$D | geo_idw 2.0, 0, null"
c "idw: NMAX 1.5" "$D | geo_idw 2.0, 1.5, null"
c "idw: MAXDIST 0" "$D | geo_idw 2.0, null, 0.0"
c "idw: a null, a negative, a NaN distance, a string value (errors)" "values {cid:1,tid:1,d:1.,v:2.},{cid:1,tid:2,d:null,v:1.},{cid:1,tid:3,d:-1.,v:1.},{cid:1,tid:4,d:0.0 / 0.0,v:1.},{cid:1,tid:5,d:1.,v:'a'} | geo_idw 2.0, null, null"
c "idw: 1e9 + small values (to the precision of a float64 at 1e9)" "values {cid:1,tid:1,d:1.,v:1000000001.},{cid:1,tid:2,d:2.,v:1000000002.} | geo_idw 1.0, null, null | values round((pred - 1000000000.0) * 1e6) / 1e6"
# geo_idw_points: the pairs built from points, on a grid of MAXDIST (the same results as all pairs)
IP="values {tid:1,lon:-71.2,lat:46.8,v:1.},{tid:2,lon:-71.21,lat:46.8,v:3.},{tid:3,lon:-73.6,lat:45.5,v:10.},{cid:1,lon:-71.205,lat:46.8},{cid:2,lon:-73.59,lat:45.5},{cid:3,lon:-68.5,lat:48.4}"
c "idw_points: without MAXDIST (every target, every point)" "$IP | geo_idw_points 32198, 2.0, null, null | values {cid, n, pred:round(pred * 1e9) / 1e9}"
c "idw_points: MAXDIST 5000 (cid 3 alone: n 0, pred null)" "$IP | geo_idw_points 32198, 2.0, null, 5000.0 | values {cid, n, pred:pred is null ? null : round(pred * 1e9) / 1e9}"
c "idw_points: a target on a point (its value)" "values {tid:1,lon:-71.2,lat:46.8,v:7.},{tid:2,lon:-71.3,lat:46.8,v:3.},{cid:1,lon:-71.2,lat:46.8} | geo_idw_points 32198, 2.0, null, 1000.0"
c "idw_points: a cid and a tid given twice (an error naming each, the rest computed)" "values {tid:1,lon:-71.2,lat:46.8,v:7.},{tid:2,lon:-71.3,lat:46.8,v:3.},{tid:3,lon:-71.25,lat:46.81,v:5.},{tid:3,lon:-71.26,lat:46.79,v:4.},{cid:1,lon:-71.21,lat:46.8},{cid:2,lon:-71.29,lat:46.8},{cid:2,lon:-71.25,lat:46.8} | geo_idw_points 32198, 2.0, null, null | values is_error(this) ? this : {cid, n}"
c "idw_points: EPSG in degrees (one error)" "$IP | geo_idw_points 4326, 2.0, null, null"
c "idw_points: MAXDIST 0 (one error)" "$IP | geo_idw_points 32198, 2.0, null, 0.0"
c "idw_points: P negative (one error)" "$IP | geo_idw_points 32198, -1.0, null, 5000.0"
c "idw_points: a row both point and target, a null lon (errors)" "values {tid:1,cid:1,lon:-71.2,lat:46.8,v:1.},{tid:2,lon:null,lat:46.8,v:1.},{cid:3,lon:-71.,lat:46.,v:2.} | geo_idw_points 32198, 2.0, null, null"
c "idw_points: no point (each target: n 0, pred null)" "values {cid:1,lon:-71.2,lat:46.8},{cid:2,lon:-71.3,lat:46.8} | geo_idw_points 32198, 2.0, null, null"
c "idw_points: no point, P negative (one error)" "values {cid:1,lon:-71.2,lat:46.8},{cid:2,lon:-71.3,lat:46.8} | geo_idw_points 32198, -2.0, null, null"
c "idw_points: 4,500 points by 4,500 targets without MAXDIST (one error)" "values 0 | unnest _st_range(4500) | values {i:this} | fork (values {tid:i, lon:-71.0 + i * 1e-4, lat:46.8, v:1.0}) (values {cid:i, lon:-71.0 + i * 1e-4, lat:46.9}) | geo_idw_points 32198, 2.0, 8, null"
c "idw_points: the same with MAXDIST 1000 (the grid: no error)" "values 0 | unnest _st_range(4500) | values {i:this} | fork (values {tid:i, lon:-71.0 + i * 1e-4, lat:46.8, v:1.0}) (values {cid:i, lon:-71.0 + i * 1e-4, lat:46.805}) | geo_idw_points 32198, 2.0, 8, 1000.0 | aggregate n:=count(), nulls:=count() filter (pred is null)"
P='values {lon:-71.2,lat:46.8,v:1.},{lon:-71.2,lat:46.8,v:2.},{lon:-71.19,lat:46.8,v:4.},{lon:-71.18,lat:46.8,v:3.}'
c "variogram: two points at the same place (bin 0, d 0)" "$P | geo_variogram 32198, 1000.0, 500.0 | values {bin, np, dist:round(dist), gamma}"
c "variogram: CUTOFF 0 (one error)" "$P | geo_variogram 32198, 0.0, 500.0"
c "variogram: WIDTH -1" "$P | geo_variogram 32198, 1000.0, -1.0"
c "variogram: more than 10,000 bins" "$P | geo_variogram 32198, 1000.0, 0.05"
c "variogram: EPSG 4326 (degrees, refused)" "$P | geo_variogram 4326, 1000.0, 500.0"
c "variogram: EPSG 1234 (unknown)" "$P | geo_variogram 1234, 1000.0, 500.0 | values this.message"
c "kest: EPSG 4269 (degrees, refused, once)" "$P | geo_kest 4269, {xmin:0.,ymin:0.,xmax:1.,ymax:1.}, 100.0, 10"
c "quadrat: EPSG 4326 (degrees, refused, once)" "$P | geo_quadrat_test 4326, {xmin:0.,ymin:0.,xmax:1.,ymax:1.}, 2, 2"
c "variogram: a null, a NaN and a string value (errors), the rest binned" "$P, {lon:-71.2,lat:46.8,v:null}, {lon:-71.2,lat:46.8,v:0.0 / 0.0}, {lon:-71.2,lat:'x',v:1.} | geo_variogram 32198, 1000.0, 500.0 | values is_error(this) ? this : {bin, np}"
c "variogram: one point, no pair (nothing)" "values {lon:-71.2,lat:46.8,v:1.} | geo_variogram 32198, 1000.0, 500.0 | count()"
c "variogram: a constant (gamma 0)" "values {lon:-71.2,lat:46.8,v:3.},{lon:-71.19,lat:46.8,v:3.} | geo_variogram 32198, 1000.0, 500.0 | values {bin, np, gamma}"
F='values {np:10,dist:100.,gamma:1.},{np:10,dist:200.,gamma:2.},{np:10,dist:300.,gamma:2.5},{np:10,dist:400.,gamma:2.6}'
c "fit: an unknown model" "$F | geo_variogram_fit 'Mat'"
c "fit: 2 bins" "values {np:10,dist:100.,gamma:1.},{np:10,dist:200.,gamma:2.} | geo_variogram_fit 'Sph'"
c "fit: a bin at distance 0, np 0, a negative gamma, a null (errors)" "$F, {np:10,dist:0.,gamma:0.5}, {np:0,dist:50.,gamma:0.5}, {np:3,dist:50.,gamma:-1.}, {np:3,dist:null,gamma:1.} | geo_variogram_fit 'Sph'"
c "fit: a flat variogram (the range at the lower end: the sill acts as a nugget)" "values {np:10,dist:100.,gamma:2.},{np:10,dist:200.,gamma:2.},{np:10,dist:300.,gamma:2.},{np:10,dist:400.,gamma:2.} | geo_variogram_fit 'Exp' | values {nugget:round(nugget * 1e9) / 1e9, psill:round(psill * 1e9) / 1e9, at_limit}"
c "fit: an exact spherical model (nugget 0.5, psill 2, range 250) is found" "values {np:10,dist:50.,gamma:0.5 + 2.0 * (1.5 * 0.2 - 0.5 * 0.008)},{np:10,dist:100.,gamma:0.5 + 2.0 * (1.5 * 0.4 - 0.5 * 0.064)},{np:10,dist:150.,gamma:0.5 + 2.0 * (1.5 * 0.6 - 0.5 * 0.216)},{np:10,dist:200.,gamma:0.5 + 2.0 * (1.5 * 0.8 - 0.5 * 0.512)},{np:10,dist:300.,gamma:2.5},{np:10,dist:400.,gamma:2.5} | geo_variogram_fit 'Sph' | values {nugget:round(nugget * 1e9) / 1e9, psill:round(psill * 1e9) / 1e9, range:round(range * 1e6) / 1e6, sse:sse < 1e-20}"
c "fit: a straight line (no sill: at_limit)" "values {np:10,dist:100.,gamma:1.},{np:10,dist:200.,gamma:2.},{np:10,dist:300.,gamma:3.},{np:10,dist:400.,gamma:4.} | geo_variogram_fit 'Sph' | values {at_limit}"
# ---------------------------------------------------------------- GWR, gwss
G='values {cid:1,tid:1,d:0.,y:1.,x1:1.},{cid:1,tid:2,d:1.,y:2.,x1:2.},{cid:1,tid:3,d:2.,y:2.5,x1:3.},{cid:1,tid:4,d:3.,y:4.5,x1:4.5},{cid:2,tid:1,d:1.,y:1.,x1:1.},{cid:2,tid:2,d:0.,y:2.,x1:2.},{cid:2,tid:3,d:1.,y:2.5,x1:3.},{cid:2,tid:4,d:2.,y:4.5,x1:4.5},{cid:3,tid:1,d:2.,y:1.,x1:1.},{cid:3,tid:2,d:1.,y:2.,x1:2.},{cid:3,tid:3,d:0.,y:2.5,x1:3.},{cid:3,tid:4,d:1.,y:4.5,x1:4.5},{cid:4,tid:1,d:3.,y:1.,x1:1.},{cid:4,tid:2,d:2.,y:2.,x1:2.},{cid:4,tid:3,d:1.,y:2.5,x1:3.},{cid:4,tid:4,d:0.,y:4.5,x1:4.5}'
c "gwr: a boxcar wider than the data is the global regression (lm: -0.0514, 0.97196)" "$G | geo_gwr 'boxcar', 10.0 | head 1 | values {b0:round(beta[0] * 1e4) / 1e4, b1:round(beta[1] * 1e4) / 1e4, b2:beta[2], r2:round(diag.r2 * 1e6) / 1e6, enp:round(diag.enp * 1e9) / 1e9}"
c "gwr: an unknown kernel, BW 0" "$G | geo_gwr 'epanechnikov', 1.0"
c "gwr: BW 0" "$G | geo_gwr 'bisquare', 0.0"
c "gwr: a bisquare of 1.5 (2 or 3 points by place for 2 parameters: an exact fit at the ends)" "$G | geo_gwr 'bisquare', 1.5 | values {cid, beta, residual, edf:round(diag.edf * 1e9) / 1e9}"
c "gwr: x2 in some rows only" "$G | values {...this, x2:tid == 1 ? 1.0 : null} | geo_gwr 'boxcar', 10.0"
c "gwr: a cid without its own pair" "$G | where not (cid == 4 and tid == 4) | geo_gwr 'boxcar', 10.0"
c "gwr: x2 = 2 x1 (collinear: singular everywhere)" "$G | values {...this, x2:2.0 * x1} | geo_gwr 'boxcar', 10.0 | where is_error(this) | count()"
c "gwr: a NaN y and a null x1 (errors only for them, then the data is incomplete)" "$G | values {...this, y:cid == 1 and tid == 2 ? 0.0 / 0.0 : y, x1:cid == 2 and tid == 3 ? null : x1} | geo_gwr 'boxcar', 10.0 | where is_error(this)"
c "gwr: 3 data points" "$G | where cid < 4 and tid < 4 | geo_gwr 'boxcar', 10.0"
c "gwr_bw: BWS empty" "$G | geo_gwr_bw 'boxcar', []"
c "gwr_bw: a negative bandwidth" "$G | geo_gwr_bw 'boxcar', [1.0, -2.0]"
c "gwr_bw: 1 (one point left without the point: singular) and 10 (the global leave-one-out)" "$G | geo_gwr_bw 'boxcar', [1.0, 10.0] | values {bw, cv:cv is null ? null : round(cv * 1e6) / 1e6, singular}"
c "gwss: one point of weight > 0 (var 0: skew, cv of 0, corr null; cov null: 1 - Σw² = 0)" "$G | values {cid, tid, d, x:x1, y} | geo_gwss 'bisquare', 0.5"
c "gwss: x constant, y absent" "values {cid:1,tid:1,d:0.,x:2.},{cid:1,tid:2,d:1.,x:2.} | geo_gwss 'gaussian', 1.0"
c "gwss: ties in the ranks (averaged)" "values {cid:1,tid:1,d:0.,x:1.,y:5.},{cid:1,tid:2,d:1.,x:1.,y:5.},{cid:1,tid:3,d:1.,x:2.,y:6.} | geo_gwss 'boxcar', 5.0 | values {corr:round(corr * 1e12) / 1e12, spearman:round(spearman * 1e12) / 1e12}"
c "gwss: a string x, a NaN y, a null d (errors)" "values {cid:1,tid:1,d:0.,x:'a'},{cid:1,tid:2,d:1.,x:1.,y:0.0 / 0.0},{cid:1,tid:3,d:null,x:1.},{cid:1,tid:4,d:0.5,x:3.} | geo_gwss 'boxcar', 5.0"
# ---------------------------------------------------------------- emerging hot spots (the chain of weights c)
E='unnest t:=[1,2,3,4] with id | values {id, t, v:id * 1.0 + t * (id == 3 ? 2.0 : 0.1) + (id % 2) * 0.5}'
c "ehs: 6 places on a chain over 4 times, K 1 (inside the chain n / card = 2 <= L: Gi* null, as sfdep NaN)" "values 1,2,3,4,5,6 | values {id:this} | $E | geo_emerging_hotspots 'c', 1, 99, 3, 0.05 | values {id, tau:round(tau * 1e6) / 1e6, p_value:round(p_value * 1e6) / 1e6, classification, g:[unnest series | values round(gi_star * 1000) / 1000]}"
c "ehs: K 0 (no time lag) and K 3 (all the earlier times)" "values 1,2,3,4,5,6 | values {id:this} | $E | geo_emerging_hotspots 'c', 0, 9, 3, 0.05 | head 1 | values [unnest series | values round(gi_star * 1000) / 1000] | fork (pass) (values 0 | join (values 1,2,3,4,5,6 | values {id:this} | $E | geo_emerging_hotspots 'c', 3, 9, 3, 0.05 | head 1 | values [unnest series | values round(gi_star * 1000) / 1000]) on true | values right)"
c "ehs: a place missing at a time (incomplete cube)" "values 1,2,3,4,5,6 | values {id:this} | $E | where not (id == 2 and t == 3) | geo_emerging_hotspots 'c', 1, 9, 3, 0.05"
c "ehs: an id twice at a time" "values 1,2,3,4,5,6 | values {id:this} | $E | fork (pass) (where id == 1 and t == 1) | geo_emerging_hotspots 'c', 1, 9, 3, 0.05"
c "ehs: 2 times" "values 1,2,3,4,5,6 | values {id:this} | $E | where t <= 2 | geo_emerging_hotspots 'c', 1, 9, 3, 0.05"
c "ehs: K 4 (as many as the times), NSIM 0, seed 0, THRESHOLD 1" "values 1,2,3,4,5,6 | values {id:this} | $E | geo_emerging_hotspots 'c', 4, 9, 3, 0.05"
c "ehs: NSIM 0" "values 1,2,3,4,5,6 | values {id:this} | $E | geo_emerging_hotspots 'c', 1, 0, 3, 0.05"
c "ehs: seed 0" "values 1,2,3,4,5,6 | values {id:this} | $E | geo_emerging_hotspots 'c', 1, 9, 0, 0.05"
c "ehs: THRESHOLD 1" "values 1,2,3,4,5,6 | values {id:this} | $E | geo_emerging_hotspots 'c', 1, 9, 3, 1.0"
c "ehs: all the values equal at time 2" "values 1,2,3,4,5,6 | values {id:this} | $E | values {id, t, v:t == 2 ? 7.0 : v} | geo_emerging_hotspots 'c', 1, 9, 3, 0.05"
c "ehs: a null id, a NaN value (errors), then the cube is incomplete" "values 1,2,3,4,5,6 | values {id:this} | $E | values {id:id == 1 and t == 1 ? null : id, t, v:id == 2 and t == 2 ? 0.0 / 0.0 : v} | geo_emerging_hotspots 'c', 1, 9, 3, 0.05"
c "ehs: place 7, an island (itself only), with the chain" "values 1,2,3,4,5,6,7 | values {id:this} | $E | geo_emerging_hotspots 'c', 1, 9, 3, 0.05 | where id == 7 | values {id, g:[unnest series | values round(gi_star * 1000) / 1000]}"
c "ehs: unknown weights (every place alone)" "values 1,2,3,4,5,6 | values {id:this} | $E | geo_emerging_hotspots 'nothing', 1, 9, 3, 0.05 | head 1 | values {id, classification}"
P1="values 1,2,3,4,5,6 | values {id:this} | $E"
r1=$($S db $A $L -s -c "$P1 | geo_emerging_hotspots 'c', 1, 99, 3, 0.05 | values [unnest series | values p_sim]" | tr '\n' ' ')
r2=$($S db $A $L -s -c "$P1 | geo_emerging_hotspots 'c', 1, 99, 3, 0.05 | values [unnest series | values p_sim]" | tr '\n' ' ')
r3=$($S db $A $L -s -c "$P1 | geo_emerging_hotspots 'c', 1, 99, 4, 0.05 | values [unnest series | values p_sim]" | tr '\n' ' ')
printf 'ehs: the same seed, the same p_sim; another seed, others\t%s %s\n' "$([ "$r1" = "$r2" ] && echo same)" "$([ "$r1" != "$r3" ] && echo other)"
# the rules of ArcGIS (the default), on series built by hand: gi_star, significant or not, tau, the trend's p-value
A() { c "ehs rules: $1" "values {arcgis:_ge_cls_arcgis($2, $3, $4, $5, 0.05), sfdep:_ge_cls_sfdep($2, $3, $4, $5, 0.05)}"; }
T10='[true,true,true,true,true,true,true,true,true,true]'
A "a cold spot weakening steadily (place 4): diminishing cold, not intensifying hot" "[-4.4,-4.1,-3.9,-3.6,-3.3,-3.1,-2.9,-2.8,-2.7,-2.6]" "$T10" 0.9 0.001
A "a hot spot rising" "[2.,2.2,2.5,2.7,3.,3.2,3.5,3.7,4.,4.2]" "$T10" 1.0 0.0001
A "a hot spot falling" "[4.2,4.,3.7,3.5,3.2,3.,2.7,2.5,2.2,2.]" "$T10" -1.0 0.0001
A "a hot spot, no trend" "[3.,3.2,2.9,3.1,3.,2.8,3.2,3.,3.1,2.9]" "$T10" 0.02 0.9
A "a cold spot rising toward 0 (a cold spot diminishes)" "[-4.,-3.8,-3.6,-3.4,-3.2,-3.,-2.8,-2.6,-2.4,-2.2]" "$T10" 1.0 0.0001
A "a cold spot falling (intensifying cold)" "[-2.2,-2.4,-2.6,-2.8,-3.,-3.2,-3.4,-3.6,-3.8,-4.]" "$T10" -1.0 0.0001
A "hot 9 times of 10, not at the end: historical hot" "[3.,3.,3.,3.,3.,3.,3.,3.,3.,0.5]" "[true,true,true,true,true,true,true,true,true,false]" -0.3 0.3
A "hot only at the end: new hot" "[0.1,0.2,0.1,0.3,0.2,0.1,0.2,0.3,0.1,2.5]" "[false,false,false,false,false,false,false,false,false,true]" 0.3 0.3
A "cold long ago, hot only at the end: oscillating (ArcGIS), oscilating (sfdep)" "[-2.5,0.2,0.1,0.3,0.2,0.1,0.2,0.3,0.1,2.5]" "[true,false,false,false,false,false,false,false,false,true]" 0.3 0.3
A "a run of 3 hot at the end, none before: consecutive hot" "[0.1,0.2,0.1,0.3,0.2,0.1,0.2,2.3,2.1,2.5]" "[false,false,false,false,false,false,false,true,true,true]" 0.5 0.05
A "2 hot at the end after a cold time: oscillating (both)" "[0.1,0.2,0.1,0.3,0.2,0.1,-2.2,2.3,2.1,2.5]" "[false,false,false,false,false,false,true,false,true,true]" 0.5 0.05
A "hot on and off, hot at the end, never cold: sporadic hot" "[2.1,0.2,2.1,0.3,0.2,2.1,0.2,0.3,2.1,2.5]" "[true,false,true,false,false,true,false,false,true,true]" 0.1 0.6
A "hot on and off, not at the end: no pattern (sfdep: sporadic)" "[2.1,0.2,2.1,0.3,0.2,2.1,0.2,0.3,2.1,0.5]" "[true,false,true,false,false,true,false,false,true,false]" 0.0 1.0
A "cold at the end, hot before: oscillating cold" "[2.1,0.2,0.1,0.3,0.2,0.1,0.2,0.3,-2.1,-2.5]" "[true,false,false,false,false,false,false,false,true,true]" -0.4 0.1
A "nothing significant: no pattern" "[0.1,0.2,0.1,0.3,0.2,0.1,0.2,0.3,0.1,0.5]" "[false,false,false,false,false,false,false,false,false,false]" 0.2 0.5
c "ehs: RULES unknown (one error)" "values 1,2,3,4,5,6 | values {id:this} | $E | geo_emerging_hotspots_rules 'c', 1, 9, 3, 0.05, 'esri'"
# ---------------------------------------------------------------- non-finite inputs and degenerate denominators
INF='values {id:1,v:1.},{id:2,v:2.},{id:3,v:4.},{id:4,v:3.},{id:5,v:6.},{id:6,v:1.0 / 0.0}'
c "nonfinite: moran_mc, a value +Inf (an error, the rest tested)" "$INF | geo_moran_mc 'c', 9, 1 | values is_error(this) ? this : {n, nsim}"
c "nonfinite: moran_mc, a value -Inf" "values {id:1,v:1.},{id:2,v:2.},{id:3,v:4.},{id:4,v:3.},{id:5,v:6.},{id:6,v:-1.0 / 0.0} | geo_moran_mc 'c', 9, 1 | values is_error(this) ? this : {n, nsim}"
c "nonfinite: moran_mc, weights all 0 (S0 = 0)" "$V | geo_moran_mc 'z0', 9, 1"
c "nonfinite: moran_mc, weights summing to 0 (+1, -1)" "$V | geo_moran_mc 'pm', 9, 1"
c "nonfinite: moran_mc, values near the float64 limit (statistic NaN: an error)" "values {id:1,v:1e200},{id:2,v:-1e200},{id:3,v:1e200},{id:4,v:-1e200},{id:5,v:1e200},{id:6,v:-1e200} | geo_moran_mc 'c', 9, 1"
c "nonfinite: lisa_perm, a value +Inf (an error, the rest tested)" "$INF | geo_lisa_perm 'c', 9, 1 | values is_error(this) ? this : {id}"
c "nonfinite: lisa_perm, weights all 0" "$V | geo_lisa_perm 'z0', 9, 1 | values is_error(this) ? this : {id, p_sim}"
c "nonfinite: lisa_perm, values near the float64 limit" "values {id:1,v:1e200},{id:2,v:-1e200},{id:3,v:1e200},{id:4,v:-1e200},{id:5,v:1e200},{id:6,v:-1e200} | geo_lisa_perm 'c', 9, 1 | values is_error(this) ? this : {id, ii, p_sim}"
c "nonfinite: geary, a value +Inf" "$INF | geo_geary 'c' | values is_error(this) ? this : {n}"
c "nonfinite: geary, weights all 0" "$V | geo_geary 'z0'"
c "nonfinite: joincount, weights all 0" "values {id:1,v:'a'},{id:2,v:'b'},{id:3,v:'a'},{id:4,v:'b'},{id:5,v:'a'},{id:6,v:'b'} | geo_joincount 'z0'"
c "nonfinite: lee, x +Inf" "values {id:1,x:1.,y:1.},{id:2,x:2.,y:3.},{id:3,x:4.,y:2.},{id:4,x:3.,y:5.},{id:5,x:6.,y:4.},{id:6,x:1.0 / 0.0,y:1.} | geo_lee 'c' | values is_error(this) ? this : {n}"
EH6="values 1,2,3,4,5,6 | values {id:this} | unnest t:=[2001,2002,2003,2004] with id | values {id, t, v:id * 1.0 + t * 0.1 + (id % 2) * 0.5}"
c "nonfinite: ehs, a value +Inf" "$EH6 | values {id, t, v:id == 3 and t == 2002 ? 1.0 / 0.0 : v} | geo_emerging_hotspots 'c', 1, 9, 3, 0.05 | values is_error(this) ? this : {id, classification}"
c "nonfinite: ehs, weights all 0" "$EH6 | geo_emerging_hotspots 'z0', 1, 9, 3, 0.05 | values is_error(this) ? this : {id, classification}"
c "nonfinite: idw, a distance +Inf, a value -Inf (errors)" "values {cid:1,tid:1,d:1.,v:2.},{cid:1,tid:2,d:1.0 / 0.0,v:1.},{cid:1,tid:3,d:2.,v:-1.0 / 0.0} | geo_idw 2.0, null, null"
c "nonfinite: idw, P +Inf, MAXDIST +Inf" "values {cid:1,tid:1,d:1.,v:2.} | geo_idw 1.0 / 0.0, null, null"
c "nonfinite: idw, MAXDIST +Inf" "values {cid:1,tid:1,d:1.,v:2.} | geo_idw 2.0, null, 1.0 / 0.0"
c "nonfinite: variogram, a value +Inf" "values {lon:-71.2,lat:46.8,v:1.},{lon:-71.21,lat:46.8,v:1.0 / 0.0},{lon:-71.22,lat:46.8,v:3.} | geo_variogram 32198, 5000.0, 1000.0"
c "nonfinite: variogram, CUTOFF +Inf" "values {lon:-71.2,lat:46.8,v:1.},{lon:-71.21,lat:46.8,v:2.},{lon:-71.22,lat:46.8,v:3.} | geo_variogram 32198, 1.0 / 0.0, 1000.0"
c "nonfinite: variogram_fit, a gamma +Inf, a dist +Inf" "values {np:10,dist:100.,gamma:1.},{np:10,dist:200.,gamma:1.0 / 0.0},{np:10,dist:1.0 / 0.0,gamma:2.},{np:10,dist:300.,gamma:2.} | geo_variogram_fit 'Sph'"
c "nonfinite: kest, RMAX +Inf" "$P3 | geo_kest 32198, $R, 1.0 / 0.0, 4"
c "nonfinite: gwss, x +Inf" "values {cid:1,tid:1,d:0.,x:1.},{cid:1,tid:2,d:1.,x:1.0 / 0.0},{cid:1,tid:3,d:2.,x:3.} | geo_gwss 'gaussian', 10.0"
c "nonfinite: gwss, BW +Inf" "values {cid:1,tid:1,d:0.,x:1.},{cid:1,tid:2,d:1.,x:2.},{cid:1,tid:3,d:2.,x:3.} | geo_gwss 'gaussian', 1.0 / 0.0"
c "nonfinite: gwr, y +Inf" "$G | values {...this, y:tid == 2 ? 1.0 / 0.0 : y} | geo_gwr 'gaussian', 10.0"
c "nonfinite: gwr, BW +Inf" "$G | geo_gwr 'gaussian', 1.0 / 0.0 | values is_error(this) ? this : {cid}"
c "nonfinite: chisq_sf, df +Inf (null), x +Inf (0)" "values [geo_chisq_sf(1.0, 1.0 / 0.0), geo_chisq_cdf(1.0, 1.0 / 0.0), geo_chisq_sf(1.0 / 0.0, 3.0)]"
c "chisq: df 1e6 at its mean (R 0.4998119368033945), df 1e7 (R 0.4999405291960622)" "values [geo_chisq_sf(1e6, 1e6), geo_chisq_sf(1e7, 1e7)]"
c "chisq: on each side of Temme's zone at df 1e4 (0.4 df from the mean; R 2.2353486705475e-243, 4.3560379063563e-243, 1.8279323499268e-140, 1.372965045998e-140)" "values [geo_chisq_cdf(5999.0, 1e4), geo_chisq_cdf(6001.0, 1e4), geo_chisq_sf(13999.0, 1e4), geo_chisq_sf(14001.0, 1e4)]"
# Web Mercator (3857) is not for measuring: its scale is 1 / cos(latitude), its areas 2.1 times too large in Quebec
c "planar: EPSG 3857 refused (kest, quadrat, variogram, idw_points)" "values 1 | fork (values 0 | $P3 | geo_kest 3857, $R, 100.0, 4) (values 0 | $P3 | geo_quadrat_test 3857, $R, 2, 2) (values 0 | $P3 | values {lon, lat, v:1.0} | geo_variogram 3857, 1000.0, 100.0) (values 0 | $P3 | count {r:this, k} | values {tid:k, lon:r.lon, lat:r.lat, v:1.0} | geo_idw_points 3857, 2.0, null, null) | sort this"

# ---------------------------------------------------------------- extreme magnitudes: no NaN or infinite field
X8='values {id:1,v:1e80},{id:2,v:2e80},{id:3,v:4e80},{id:4,v:3e80},{id:5,v:6e80},{id:6,v:5e80}'
c "extreme: geary, values near 1e80 (as near 1)" "$X8 | geo_geary 'c' | values {n, C, VC_rand, z_rand}"
c "extreme: geary, values near 1" "$V | where id < 7 | geo_geary 'c' | values {n, C, VC_rand, z_rand}"
c "extreme: geary, subnormal weights (an error)" "$V | geo_geary 'tn'"
c "extreme: lee, x and y near 1e78 and 1e80" "values {id:1,x:1e78,y:1e80},{id:2,x:2e78,y:3e80},{id:3,x:4e78,y:2e80},{id:4,x:3e78,y:5e80},{id:5,x:6e78,y:4e80},{id:6,x:5e78,y:6e80} | geo_lee 'c'"
c "extreme: lee, the same near 1" "values {id:1,x:1.,y:1.},{id:2,x:2.,y:3.},{id:3,x:4.,y:2.},{id:4,x:3.,y:5.},{id:5,x:6.,y:4.},{id:6,x:5.,y:6.} | geo_lee 'c'"
c "extreme: moran_mc, values near 1e80 (as near 1)" "$X8 | geo_moran_mc 'c', 99, 1 | values {I, rank, p_greater}"
c "extreme: moran_mc, values near 1" "values {id:1,v:1.},{id:2,v:2.},{id:3,v:4.},{id:4,v:3.},{id:5,v:6.},{id:6,v:5.} | geo_moran_mc 'c', 99, 1 | values {I, rank, p_greater}"
c "extreme: moran_mc, subnormal weights (an error)" "$V | geo_moran_mc 'tn', 99, 1"
c "extreme: lisa_perm, subnormal weights (an error per unit)" "$V | geo_lisa_perm 'tn', 99, 1"
c "extreme: lisa_perm, weights of 1e-160 (squares subnormal: an error per unit)" "$V | geo_lisa_perm 'tq', 99, 1"
c "extreme: geary, weights of 1e-160 (an error)" "$V | geo_geary 'tq'"
c "extreme: lee, weights of 1e-160" "values {id:1,x:1.,y:2.},{id:2,x:2.,y:1.},{id:3,x:4.,y:3.},{id:4,x:3.,y:5.},{id:5,x:6.,y:4.},{id:6,x:5.,y:6.} | geo_lee 'tq'"
c "extreme: lisa_perm, values near 1e80" "$X8 | geo_lisa_perm 'c', 99, 1 | values is_error(this) ? this : {id, ii, p_sim} | head 2"
c "extreme: joincount, subnormal weights" "values {id:1,v:'a'},{id:2,v:'b'},{id:3,v:'a'},{id:4,v:'b'},{id:5,v:'a'},{id:6,v:'b'} | geo_joincount 'tn'"
