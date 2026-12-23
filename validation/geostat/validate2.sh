#!/bin/sh
# shellcheck disable=SC2086  # $L is split on purpose (super -I options)
# usage: sh validation/geostat/validate2.sh   (exit 1 on a difference)
# Needs: super on the PATH or $SUPER.  R is not needed: its values are in expected-r2.jsonl (reference2.R writes them).
# Lot 2 of the spatial statistics against R, on the test data polys.jsonl and pts.jsonl, in a throwaway database:
#   - "exact": R applies spdep's statistic to the permutations of the extension's generator (written again in R), so
#     every number agrees within a relative 1e-9 (1e-14 absolute near 0): moran.mc, localmoran_perm;
#   - "mc": spdep's own moran.mc and localmoran_perm with R's generator, 9,999 permutations on both sides: the
#     p-values agree within 4 Monte Carlo standard deviations (plus 2 / 10,000), the means of the simulated I_i
#     within 4.5;
#   - Ripley's K and L (Kest, Lest: none, border, translate, isotropic) on a rectangle, a polygon with a hole (none and
#     border) and a small rectangle (the limits of r): every number within a relative 1e-9;
#   - geary.test, joincount.test and lee.test on the queen weights (binary and by row): within a relative 1e-9;
#   - gstat's idw and variogram on a field over the points: within a relative 1e-9; fit.variogram: sse at most gstat's;
#   - GWmodel's gwr.basic (3 kernels, 1 or 2 covariates), gwr.cv and gwr.aic, gwss: within a relative 1e-9;
#   - sfdep's emerging_hotspot_analysis: Gi* and the extension's p_sim within 1e-9, the class of every place as
#     sfdep's classify_hotspot, and sfdep's own p_sim within the Monte Carlo error;
#   - quadrat.test on the rectangle and the polygon (the polygon against the exact areas of GEOS; spatstat's own,
#     rounded by polyclip, within 1e-6) and pchisq over a grid of df: within a relative 1e-9;
#   - edge cases, against expected-edge2.sup.
set -eu
cd "$(dirname "$0")/../.."
S=${SUPER:-super}
V=validation/geostat
L="-I lib/geo-types.spq -I lib/geo.spq -I lib/geo-rel.spq -I lib/geo-knn.spq -I lib/st.spq -I lib/st-extra.spq -I lib/geo-stats.spq -I lib/geo-points.spq -I lib/geo-perm.spq -I lib/geo-pattern.spq -I lib/geo-autocorr.spq -I lib/geo-interp.spq -I lib/geo-gw.spq -I lib/geo-emerging.spq"
T=${GEOSTAT_WORK:-$(mktemp -d)}; [ -n "${GEOSTAT_WORK:-}" ] || trap 'rm -rf "$T"' EXIT; mkdir -p "$T"; rm -rf "$T/lake2"
A="-attach $T/lake2"
$S db init -q "$T/lake2" > /dev/null
for t in "wid geo_weights" "key geo_knn_points" "key geo_knn_counts" "id polys" "tid pts"; do $S db create $A -q -orderby $t; done
$S db $A load -q -use polys $V/polys.jsonl
$S db $A load -q -use pts $V/pts.jsonl
q() { $S db $A $L "$@"; }
q -o /dev/null -c "from polys | values {id, geometry} | geo_weights_contig 'queen', true | load geo_weights"
q -o /dev/null -c "from geo_weights | where wid == 'queen' | geo_weights_row | values {...this, wid:'queen_w'} | load geo_weights"
failed=0
# ---------------------------------------------------------------- ours as {t, key, f}
{
for f in v events rate; do
  x=$([ $f = rate ] && echo "events * 1.0 / pop" || echo "$f * 1.0")
  k=$([ $f = v ] && echo "exact" || echo "exact $f")
  q -j -c "from polys | values {id, v:$x} | geo_moran_mc 'queen_w', 199, 7
    | values {t:'moran_mc', key:'$k', f:{I, rank, p_greater, p_less, p_two_sided, mean, var}}"
done
for f in v events; do
  q -j -c "from polys | values {id, v:$f * 1.0} | geo_lisa_perm 'queen_w', 199, 7
    | values {t:'lisa_perm', key:f'$f {id}', f:{ii, e_ii, var_ii, z, p, p_sim, p_folded, skewness, kurtosis}}"
done
# Ripley's K and L: a rectangle (the box of the points, from R), a polygon with a hole, a small rectangle
PW="{type:'Polygon',coordinates:[[[-71.85,46.45],[-70.75,46.45],[-70.7,46.8],[-70.9,47.15],[-71.6,47.15],[-71.85,46.8],[-71.85,46.45]],[[-71.3,46.7],[-71.3,46.85],[-71.1,46.85],[-71.1,46.7],[-71.3,46.7]]]}"
RW=$($S -f line -c "where t == 'kest_win' and key == 'rect' | values f'xmin:{xmin}.0, ymin:{ymin}.0, xmax:{xmax}.0, ymax:{ymax}.0'" $V/expected-r2.jsonl)
RW="{$RW}"
q -j -c "from pts | values {lon, lat} | geo_kest 32198, $RW, 10000.0, 20 | values {t:'kest', key:f'rect {round(r / 500.0)::int64}', f:this}"
q -j -c "from pts | values {lon, lat} | geo_kest 32198, $PW, 10000.0, 20 | where not is_error(this) | values {t:'kest', key:f'poly {round(r / 500.0)::int64}', f:this}"
$S $L -j -c "where t == 'kest_pts' | values {lon, lat} | geo_kest 32198, {xmin:-206749.0, ymin:314995.0, xmax:-204749.0, ymax:315995.0}, 1500.0, 15
  | values {t:'kest', key:f'small {round(r / 100.0)::int64}', f:this}" $V/expected-r2.jsonl
# quadrats; the spatstat keys get the same rows, compared loosely below
for a in "rect 5x4|$RW, 5, 4" "rect 1x2|$RW, 1, 2" "poly 4x3|$PW, 4, 3" "poly 6x6|$PW, 6, 6"; do
  k=${a%%|*}; w=${a#*|}
  q -j -c "from pts | values {lon, lat} | geo_quadrat_test 32198, $w | where not is_error(this)
    | values {t:'quadrat', key:'$k', f:{n, tiles, X2, df, p, p_clustered, p_regular,
              sum_expected:[unnest quadrats | aggregate s:=sum(expected) | values s][0],
              max_expected:[unnest quadrats | aggregate s:=max(expected) | values s][0],
              min_expected:[unnest quadrats | aggregate s:=min(expected) | values s][0]}}
    | fork (pass) (where key == 'poly 4x3' or key == 'poly 6x6' | values {...this, t:'quadrat_sp', key:f'{key} spatstat'})"
done
# Geary's C, join counts, Lee's L, on the queen weights binary and standardised
for wn in queen_w queen; do
  for f in v events; do
    q -j -c "from polys | values {id, v:$f * 1.0} | geo_geary '$wn' | values {t:'geary', key:'$wn $f', f:{C, EC, VC_rand, VC_norm, z_rand, z_norm, p_rand, p_norm, p_rand_greater, p_norm_greater}}"
  done
  q -j -c "from polys | values {id, v:v > 8.0 ? 'h' : v > 5.0 ? 'm' : 'l'} | geo_joincount '$wn' | values {t:'joincount', key:f'$wn c3 {v}', f:{jc, E, V, z, p_greater, p}}"
  q -j -c "from polys | values {id, v:events % 2 == 0 ? 'even' : 'odd'} | geo_joincount '$wn' | values {t:'joincount', key:f'$wn c2 {v}', f:{jc, E, V, z, p_greater, p}}"
  for f in events pop; do
    q -j -c "from polys | values {id, x:v, y:$f} | geo_lee '$wn' | values {t:'lee', key:'$wn $f', f:{L, EL, VL, z, p, p_greater}}"
  done
done
# IDW, the variogram and its fit: the field of reference2.R over the 400 points, planar in EPSG:32198
FV="values {tid, lon, lat, v:10.0 + 2.0 * sin(lon * 15.0) + 2.0 * cos(lat * 20.0) + w * 0.3}"
$S $L -j -c "where t == 'idw_target' | values {cid:key::int64, lon, lat}" $V/expected-r2.jsonl > "$T/targets.jsonl"
$S db create $A -q -orderby cid targets && $S db $A load -q -use targets "$T/targets.jsonl"
for a in "p2|2.0, null, null" "p2 n8|2.0, 8, null" "p1 d5000|1.0, null, 5000.0" "p3 n4 d8000|3.0, 4, 8000.0" "p0|0.0, null, null"; do
  k=${a%%|*}; o=${a#*|}
  q -j -c "from pts | $FV | values {k:0, tid, xy:_gp_fwd(32198, lon, lat), v}
    | join (from targets | values {k:0, cid, xy:_gp_fwd(32198, lon, lat)}) as {P, C} on P.k = C.k
    | values {cid:C.cid, tid:P.tid, v:P.v, d:sqrt(pow(P.xy[0] - C.xy[0], 2.0) + pow(P.xy[1] - C.xy[1], 2.0))}
    | geo_idw $o | values {t:'idw', key:f'$k {cid}', f:{pred}}"
done
# geo_idw_points (the pairs on a grid of MAXDIST) against the cross join above: the same bytes
idwp=ok
for o in "2.0, null, null" "2.0, 8, null" "1.0, null, 5000.0" "3.0, 4, 8000.0" "0.0, null, null"; do
  q -j -c "from pts | $FV | values {k:0, tid, xy:_gp_fwd(32198, lon, lat), v}
    | join (from targets | values {k:0, cid, xy:_gp_fwd(32198, lon, lat)}) as {P, C} on P.k = C.k
    | values {cid:C.cid, tid:P.tid, v:P.v, d:sqrt(pow(P.xy[0] - C.xy[0], 2.0) + pow(P.xy[1] - C.xy[1], 2.0))}
    | geo_idw $o" > "$T/idw-x.jsonl"
  q -j -c "fork (from pts | $FV) (from targets) | geo_idw_points 32198, $o" > "$T/idw-p.jsonl"
  cmp -s "$T/idw-x.jsonl" "$T/idw-p.jsonl" || idwp="FAILED ($o)"
done
# MAXDIST equal to the distance of a pair (a point exactly at MAXDIST, at the edge of the grid's cells)
for m in $(q -f line -c "from pts | $FV | values {k:0, tid, xy:_gp_fwd(32198, lon, lat), v}
    | join (from targets | values {k:0, cid, xy:_gp_fwd(32198, lon, lat)}) as {P, C} on P.k = C.k
    | values sqrt((P.xy[0] - C.xy[0]) * (P.xy[0] - C.xy[0]) + (P.xy[1] - C.xy[1]) * (P.xy[1] - C.xy[1]))
    | sort this | count {d:this, k} | where k % 2000 == 1 | values d"); do
  q -j -c "from pts | $FV | values {k:0, tid, xy:_gp_fwd(32198, lon, lat), v}
    | join (from targets | values {k:0, cid, xy:_gp_fwd(32198, lon, lat)}) as {P, C} on P.k = C.k
    | values {cid:C.cid, tid:P.tid, v:P.v, d:sqrt((P.xy[0] - C.xy[0]) * (P.xy[0] - C.xy[0]) + (P.xy[1] - C.xy[1]) * (P.xy[1] - C.xy[1]))}
    | geo_idw 2.0, null, $m" > "$T/idw-x.jsonl"
  q -j -c "fork (from pts | $FV) (from targets) | geo_idw_points 32198, 2.0, null, $m" > "$T/idw-p.jsonl"
  cmp -s "$T/idw-x.jsonl" "$T/idw-p.jsonl" || idwp="FAILED (MAXDIST $m, a pair's distance)"
done
echo "$idwp" | grep -q FAILED && echo "FAILED  geo_idw_points: not the same as the cross join: $idwp" > "$T/cmp2i.txt" || echo "ok      geo_idw_points: 5 configurations and 6 MAXDIST equal to a pair's distance, the same bytes as geo_idw on the cross join" > "$T/cmp2i.txt"
for a in "30000/2000|30000.0, 2000.0|2000.0" "8000/500|8000.0, 500.0|500.0"; do
  k=${a%%|*}; o=${a#*|}; o=${o%|*}
  q -j -c "from pts | $FV | geo_variogram 32198, $o | values {t:'variogram', key:f'$k {bin}', f:{np, dist, gamma}}"
done
for m in Sph Exp Gau; do
  q -j -c "from pts | $FV | geo_variogram 32198, 30000.0, 2000.0 | where bin < 10 | geo_variogram_fit '$m' | values {t:'variogram_fit_x', key:'$m', f:this}"
done
# GWR and the local statistics: all the pairs of gw.jsonl, planar
GP="values {k:0, p:this} | fork (pass) (pass) | join as {A, B} on A.k = B.k
  | values {cid:A.p.tid, tid:B.p.tid, d:sqrt(pow(A.p.px - B.p.px, 2.0) + pow(A.p.py - B.p.py, 2.0)), x1:B.p.x1, x2:B.p.x2, y:B.p.y}"
for a in "bisquare 4000 x1 x2|'bisquare', 4000.0|x2" "gaussian 1500 x1|'gaussian', 1500.0|null" "boxcar 5000 x1 x2|'boxcar', 5000.0|x2"; do
  k=${a%%|*}; o=${a#*|}; x2=${o#*|}; o=${o%|*}
  $S $L -j -c "$GP | values {...this, x2:$x2} | geo_gwr $o
    | fork
      ( values {t:'gwr', key:f'$k {cid}', f:{b0:beta[0], b1:beta[1], b2:beta[2], se0:se[0], se1:se[1], se2:se[2], t0:t[0], t1:t[1], t2:t[2],
                                             yhat, residual, stud_residual, local_r2}} )
      ( head 1 | values {t:'gwr_diag', key:'$k', f:{rss:diag.rss, aic:diag.aic, aicc:diag.aicc, enp:diag.enp, edf:diag.edf, r2:diag.r2, r2_adj:diag.r2_adj, bic:diag.bic}} )" $V/gw.jsonl
done
for b in 3000 3906.399 4000 8000; do
  $S $L -j -c "$GP | geo_gwr_bw 'bisquare', [$b * 1.0] | values {t:'gwr_bw', key:'bisquare $b', f:{cv, aicc}, singular}" $V/gw.jsonl
done
$S $L -j -c "$GP | values {cid, tid, d, x:x1, y} | geo_gwss 'bisquare', 4000.0 | values {t:'gwss', key:f'bisquare 4000 x1 y {cid}', f:{mean_x, sd_x, var_x, skew_x, cv_x, mean_y, sd_y, var_y, skew_y, cv_y, cov, corr, spearman}}" $V/gw.jsonl
$S $L -j -c "$GP | values {cid, tid, d, x:x2} | geo_gwss 'gaussian', 2000.0 | values {t:'gwss', key:f'gaussian 2000 x2 {cid}', f:{mean_x, sd_x, var_x, skew_x, cv_x, mean_y, sd_y, var_y, skew_y, cv_y, cov, corr, spearman}}" $V/gw.jsonl
# emerging hot spots: the cube of reference2.R; the extension's draws (exact), then 999 draws (Monte Carlo)
EH="from polys | unnest t:=[1,2,3,4,5,6,7,8] with id, v | values {id, t, v:v + (id <= 12 ? 0.4 * t : 0.0) + 0.2 * sin(id * 7.0 + t * 3.0)}"
q -j -c "$EH | geo_emerging_hotspots_rules 'queen', 1, 99, 5, 0.05, 'sfdep'
  | fork
    ( values {t:'ehs_x', key:f'{id}', tau, p_value, classification} )
    ( unnest e:=series with id | values {t:'ehs_gi', key:f'{id} {e.t}', f:{gi_star:e.gi_star}} )
    ( unnest e:=series with id | values {t:'ehs_psim', key:f'{id} {e.t}', f:{p_sim:e.p_sim}} )"
q -j -c "$EH | geo_emerging_hotspots_rules 'queen', 1, 999, 11, 0.01, 'sfdep' | unnest e:=series with id | values {t:'ehs_mc', key:f'{id} {e.t}', p:e.p_sim}" > "$T/ehs-mc.jsonl"
# the chi-squared distribution
$S $L -j -c "where t == 'chisq' | values {t, key, f:{sf:geo_chisq_sf(x, df), cdf:geo_chisq_cdf(x, df)}}" $V/expected-r2.jsonl
} > "$T/ours2.jsonl"
# the points outside the polygon: left out as spatstat leaves them out
po=$(q -f line -c "from pts | values {lon, lat} | geo_kest 32198, $PW, 10000.0, 20 | where is_error(this) | count()")
pr=$($S -f line -c "where t == 'kest_win' and key == 'poly' | values 400 - n_in" $V/expected-r2.jsonl)
if [ "$po" = "$pr" ]; then echo "ok      geo_kest: $po points outside the polygon, as spatstat" > "$T/cmp2a.txt"; else echo "FAILED  geo_kest: $po points outside the polygon, spatstat $pr" > "$T/cmp2a.txt"; fi
$S $L -j -c "unnest e:=flatten(f) with t, key
  | values {t, key, field:e.path[0], a:typeof(e.value) == <float64> ? (_gs_nan(e.value) ? null : e.value) : e.value}" "$T/ours2.jsonl" > "$T/ours2-flat.jsonl"
$S -j -c "where t in ['moran_mc', 'lisa_perm', 'kest', 'chisq', 'geary', 'joincount', 'lee', 'idw', 'variogram', 'gwr', 'gwr_diag', 'gwss', 'ehs_gi', 'ehs_psim'] or (t == 'gwr_bw' and key != 'bisquare 3000') or (t == 'quadrat' and not grep('spatstat', key))
  | values {t, key, f:this}
  | unnest e:=flatten(f) with t, key
  | values {t, key, field:e.path[0], r:e.value}
  | where field not in ['t', 'key'] and not (t == 'chisq' and field in ['x', 'df'])" $V/expected-r2.jsonl > "$T/r2-flat.jsonl"
$S -f line -c "
  from '$T/r2-flat.jsonl'
  | join (from '$T/ours2-flat.jsonl') as {R, O} on R.t = O.t and R.key = O.key and R.field = O.field
  | values {t:R.t, r:R.r, a:O.a}
  | values {t, ok:(r is null and a is null) or (r is not null and a is not null and abs(a - r) <= 1e-9 * greatest(abs(a), abs(r)) + 1e-14),
            rel:r is not null and a is not null and greatest(abs(a), abs(r)) > 0.0 ? abs(a - r) / greatest(abs(a), abs(r)) : 0.0}
  | aggregate n:=count(), bad:=count() filter (not ok), rel:=max(rel) by t
  | sort t
  | values f'{bad == 0 ? \"ok     \" : \"FAILED \"} {t} (exact): {n} numbers, {bad} different, largest relative gap {rel}'" > "$T/cmp2.txt"
# the fit of the variogram: the extension's weighted sse at most gstat's best of 8 starts; the spherical model,
# where gstat reaches the minimum, the same parameters within a relative 1e-6 (the exponential needs a range beyond
# 100 times the largest distance, at_limit: gstat stops at 4,450 km, the extension at 1,904 km with a smaller sse)
$S -f line -c "where t == 'variogram_fit'
  | join (from '$T/ours2.jsonl' | where t == 'variogram_fit_x') as {R, O} on R.key = O.key
  | values {m:R.key, ok:O.f.sse <= R.sse * (1.0 + 1e-9)
              and (R.key != 'Sph' or (abs(O.f.range - R.range) <= 1e-6 * R.range and abs(O.f.psill - R.psill) <= 1e-6 * R.psill
                                      and abs(O.f.nugget - R.nugget) <= 1e-6 * R.nugget)),
            q:O.f.sse / R.sse}
  | aggregate n:=count(), bad:=count() filter (not ok), q:=max(q)
  | values f'{n == 3 and bad == 0 ? \"ok     \" : \"FAILED \"} variogram_fit (gstat): {n} models, {bad} worse than gstat, largest sse ratio {round(q * 1e6) / 1e6}'" $V/expected-r2.jsonl >> "$T/cmp2a.txt"
# the CV of a bandwidth where a local fit without its point is singular: null here (GWmodel: a score from the
# rounding errors of the solve)
$S -f line -c "where t == 'gwr_bw' and key == 'bisquare 3000' | values singular > 0 and f.cv is null
  ? 'ok      gwr_bw: at 3000 a local fit without its point is singular: reported, cv null (GWmodel: a score from rounding)'
  : 'FAILED  gwr_bw: at 3000, the singular local fits'" "$T/ours2.jsonl" >> "$T/cmp2a.txt"
# the classes of the emerging hot spots: sfdep's classify_hotspot on the same Gi* and p_sim gives the same class;
# tau and the p-value within 1e-6 (Kendall computes in single precision, its normal tail too)
$S -f line -c "where t == 'ehs'
  | join (from '$T/ours2.jsonl' | where t == 'ehs_x') as {R, O} on R.key = O.key
  | aggregate n:=count(), bad:=count() filter (R.classification != O.classification or abs(R.tau - O.tau) > 1e-6 or abs(R.p_value - O.p_value) > 1e-6),
              dt:=max(abs(R.tau - O.tau))
  | values f'{n == 51 and bad == 0 ? \"ok     \" : \"FAILED \"} ehs (sfdep classify_hotspot): {n} places, {bad} different, largest tau gap {dt}'" $V/expected-r2.jsonl >> "$T/cmp2a.txt"
# sfdep's own p_sim (R's generator, 999 permutations) against the extension's (seed 11): within the Monte Carlo error
$S -f line -c "where t == 'ehs_mc'
  | join (from '$T/ehs-mc.jsonl') as {R, O} on R.key = O.key
  | values {d:abs(O.p - R.p_sim) / (sqrt((O.p + R.p_sim) / 2.0 * (1.0 - (O.p + R.p_sim) / 2.0) * 2.0 / 1000.0) + 2.0 / 1000.0)}
  | aggregate n:=count(), bad:=count() filter (d > 4.0), m:=max(d)
  | values f'{n == 408 and bad == 0 ? \"ok     \" : \"FAILED \"} ehs_mc (Monte Carlo): {n} p_sim, {bad} beyond the error, largest gap {round(m * 100) / 100} sd'" $V/expected-r2.jsonl >> "$T/cmp2a.txt"
# spatstat's own quadrat tests on a polygon (its areas rounded by polyclip): within a relative 1e-6
$S -f line -c "where t == 'quadrat' and grep('spatstat', key) | values {key, f:this} | unnest e:=flatten(f) with key
  | where e.path[0] not in ['t', 'key'] | values {key, field:e.path[0], r:e.value}
  | join (from '$T/ours2-flat.jsonl' | where t == 'quadrat_sp') as {R, O} on R.key = O.key and R.field = O.field
  | aggregate n:=count(), bad:=count() filter (abs(O.a - R.r) > 1e-6 * greatest(abs(O.a), abs(R.r))),
              rel:=max(greatest(abs(O.a), abs(R.r)) > 0.0 ? abs(O.a - R.r) / greatest(abs(O.a), abs(R.r)) : 0.0)
  | values f'{bad == 0 and n == 20 ? \"ok     \" : \"FAILED \"} quadrat (spatstat, polyclip areas): {n} numbers within 1e-6, largest relative gap {rel}'" $V/expected-r2.jsonl >> "$T/cmp2a.txt"
nr=$($S -f line -c "count()" "$T/r2-flat.jsonl"); nm=$($S -f line -c "from '$T/r2-flat.jsonl' | join (from '$T/ours2-flat.jsonl') as {R, O} on R.t = O.t and R.key = O.key and R.field = O.field | count()")
if [ "$nr" = "$nm" ]; then echo "ok      all $nr exact numbers of R compared" >> "$T/cmp2.txt"; else echo "FAILED  $nr exact numbers of R, $nm compared" >> "$T/cmp2.txt"; fi
# ---------------------------------------------------------------- Monte Carlo: our p-values against R's
{
q -j -c "from polys | values {id, v:v * 1.0} | geo_moran_mc 'queen_w', 9999, 11 | values {t:'moran_mc_r', key:'9999', p:p_less}"
q -j -c "from polys | values {id, v:events * 1.0} | geo_moran_mc 'queen_w', 9999, 11 | values {t:'moran_mc_r', key:'events', p:p_greater}"
q -j -c "from polys | values {id, v:events * 1.0 / pop} | geo_moran_mc 'queen_w', 9999, 11 | values {t:'moran_mc_r', key:'rate', p:p_greater}"
for f in v events; do
  q -j -c "from polys | values {id, v:$f * 1.0} | geo_lisa_perm 'queen_w', 9999, 11 | values {t:'lisa_perm_r', key:f'$f {id}', p:p_folded, e:e_ii, var:var_ii}"
done
} > "$T/mc2.jsonl"
$S -f line -c "
  from '$V/expected-r2.jsonl'
  | where t in ['moran_mc_r', 'lisa_perm_r']
  | values {t, key, p:t == 'lisa_perm_r' ? p_folded : coalesce(p_greater, p_less), e:t == 'lisa_perm_r' ? e_ii : null, var:t == 'lisa_perm_r' ? var_ii : null}
  | join (from '$T/mc2.jsonl') as {R, O} on R.t = O.t and R.key = O.key
  | values {t:R.t, null_ok:(R.p is null) == (O.p is null),
            dp:R.p is null ? 0.0 : abs(O.p - R.p) / (sqrt((O.p + R.p) / 2.0 * (1.0 - (O.p + R.p) / 2.0) * 2.0 / 9999.0) + 2.0 / 10000.0),
            de:R.e is null ? 0.0 : abs(O.e - R.e) / sqrt(R.var * 2.0 / 9999.0)}
  | aggregate n:=count(), bad:=count() filter (not null_ok or dp > 4.0 or de > 4.5), dp:=max(dp), de:=max(de) by t
  | sort t
  | values f'{bad == 0 ? \"ok     \" : \"FAILED \"} {t} (Monte Carlo): {n} p-values, {bad} beyond the error, largest gap {round(dp * 100) / 100} sd (p), {round(de * 100) / 100} sd (E)'" >> "$T/cmp2.txt"
# the chi-squared distribution against pchisq up to df 1e7 (the smaller tail, relative; Temme's expansion above df 400)
$S $L -f line -c "values {e:sf <= cdf ? abs(geo_chisq_sf(x, df) - sf) / sf : abs(geo_chisq_cdf(x, df) - cdf) / cdf}
  | aggregate n:=count(), bad:=count() filter (not (e <= 1e-11)), m:=max(e)
  | values f'{n == 377 and bad == 0 ? \"ok     \" : \"FAILED \"} chisq (pchisq, df 0.5 to 1e7, tails to 1e-100): {n} points, {bad} beyond 1e-11, largest relative gap {m}'" $V/chisq-grid.jsonl > "$T/cmp2c.txt"
cat "$T/cmp2a.txt" "$T/cmp2i.txt" "$T/cmp2c.txt" >> "$T/cmp2.txt"
cat "$T/cmp2.txt"
grep -q FAILED "$T/cmp2.txt" && failed=1
# edge cases
sh $V/edge2.sh "$T" > "$T/edge2.sup" 2>&1 || true
if cmp -s "$T/edge2.sup" $V/expected-edge2.sup; then echo "ok      edge cases: the same as expected-edge2.sup"
else diff "$T/edge2.sup" $V/expected-edge2.sup | head -40; echo "FAILED  edge cases"; failed=1; fi
exit $failed
