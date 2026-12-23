#!/bin/sh
# shellcheck disable=SC2086  # $L is split on purpose (super -I options)
# usage: sh validation/geostat/validate.sh   (exit 1 on a difference; about 1 minute)
# Needs: super on the PATH or $SUPER.  R is not needed: its values are in expected-r.jsonl (reference.R writes them).
# The spatial statistics of lib/geo-stats.spq and lib/geo-points.spq against R (spdep 1.4-3, spatstat 3.6,
# aspace 4.1-2) on the test data polys.jsonl and pts.jsonl, in a throwaway database:
#   - weights: the same neighbours as poly2nb (queen, rook), knearneigh + knn2nb (k = 4) and dnearneigh
#     (0.5 to 1.5 km), the same row-standardised weights as nb2listw(style = "W");
#   - statistics: moran.test, localmoran, localG (Gi and G*i), lag.listw, EBest, EBlocal; calc_mnc, calc_sdd,
#     calc_sde; bw.scott.iso and bw.nrd0; clarkevans.test; the quartic kernel of density.ppp: every number within
#     a relative 1e-9 (1e-14 absolute near 0), on R's own neighbours;
#   - the end-to-end geo_kde against geo_kde_sum on all the pairs (the index finds every point within h);
#   - edge cases (null values, variance 0, islands, n = 1, empty input, seeds), against expected-edge.sup.
set -eu
cd "$(dirname "$0")/../.."
S=${SUPER:-super}
V=validation/geostat
L="-I lib/geo-types.spq -I lib/geo.spq -I lib/geo-rel.spq -I lib/geo-knn.spq -I lib/st.spq -I lib/st-extra.spq -I lib/geo-stats.spq -I lib/geo-points.spq"
T=${GEOSTAT_WORK:-$(mktemp -d)}; [ -n "${GEOSTAT_WORK:-}" ] || trap 'rm -rf "$T"' EXIT; mkdir -p "$T"; rm -rf "$T/lake"
A="-attach $T/lake"
$S db init -q "$T/lake" > /dev/null
for t in "wid geo_weights" "key geo_knn_points" "key geo_knn_counts" "id polys" "tid pts" "t exp"; do $S db create $A -q -orderby $t; done
$S db $A load -q -use polys $V/polys.jsonl
$S db $A load -q -use pts $V/pts.jsonl
$S db $A load -q -use exp $V/expected-r.jsonl
for t in kde_in ce_in ce pnorm lecuyer; do grep "^{\"t\":\"$t\"," $V/expected-r.jsonl > "$T/$t.jsonl"; done
# every centre, also those with no point within h: a row at 1,000 km of weight 0
for c in $(seq 1 36); do echo "{\"cid\":$c,\"d\":1e6,\"w\":0}"; done >> "$T/kde_in.jsonl"
q() { $S db $A $L "$@"; }
# the weights
q -o /dev/null -c "from polys | values {id, geometry} | geo_weights_contig 'queen', true | load geo_weights"
q -o /dev/null -c "from polys | values {id, geometry} | geo_weights_contig 'rook', false | load geo_weights"
q -o /dev/null -c "from geo_weights | where wid == 'queen' | geo_weights_row | values {...this, wid:'queen_w'} | load geo_weights"
q -o /dev/null -c "from pts | values {layer:'p', tid, lon, lat} | geo_prepare_knn"
q -o /dev/null -c "from pts | values {pid:tid, lon, lat} | geo_weights_knn 'knn4', 'p', 4 | load geo_weights"
q -o /dev/null -c "from geo_weights | where wid == 'knn4' | geo_weights_row | values {...this, wid:'knn4_w'} | load geo_weights"
q -o /dev/null -c "from pts | values {pid:tid, lon, lat} | geo_weights_dist 'dist', 'p', 500.0, 1500.0, 0.0 | load geo_weights"
failed=0
# the neighbours: the same pairs (and weights) as R
for wid in queen rook queen_w knn4 dist; do
  r=$(q -f line -c "from geo_weights | where wid == '$wid' | values {k:f'{i} {j}', w}
    | join (from exp | where t == 'nb' and wid == '$wid' | values {k:f'{i} {j}', w:w::float64}) as {O, R} on O.k = R.k
    | aggregate m:=count(), bad:=count() filter (abs(O.w - R.w) > 1e-12 * abs(R.w))
    | values f'{m} {bad}'")
  o=$(q -f line -c "from geo_weights | where wid == '$wid' | count()")
  e=$(q -f line -c "from exp | where t == 'nb' and wid == '$wid' | count()")
  set -- $r
  if [ "$o" = "$e" ] && [ "$1" = "$e" ] && [ "$2" = 0 ]; then echo "ok      weights $wid: $e pairs, the same as R"
  else echo "FAILED  weights $wid: $o pairs, R $e, in common ${1:-0}, different weights ${2:-0}"; failed=1; fi
done
# the statistics: ours as {t, wid, key, f}, compared field by field with R's
{
q -j -c "from polys | values {id, v} | geo_moran 'queen_w' | values {t:'moran', wid:'queen_w', key:'', f:this}"
q -j -c "from polys | values {id, v} | geo_moran 'queen' | values {t:'moran', wid:'queen', key:'', f:this}"
q -j -c "from pts | values {id:tid, v:w} | geo_moran 'knn4_w' | values {t:'moran', wid:'knn4_w', key:'', f:this}"
q -j -c "from polys | values {id, v} | geo_lisa 'queen_w' | values {t:'lisa', wid:'queen_w', key:f'{id}', f:this}"
q -j -c "from polys | values {id, v} | geo_gi 'queen_w' | values {t:'gi', wid:'queen_w', key:f'{id}', f:this}"
q -j -c "from polys | values {id, v} | geo_gi_star 'queen' | values {t:'gi_star', wid:'queen', key:f'{id}', f:this}"
q -j -c "from polys | values {id, v} | geo_spatial_lag 'queen_w' | values {t:'lag', wid:'queen_w', key:f'{id}', f:this}"
q -j -c "from polys | values {id, events, pop} | geo_eb_rate 'queen' | values {t:'eb', wid:'queen', key:f'{id}', f:this}"
for wt in false true; do
  wv=$([ $wt = true ] && echo "w * 1.0" || echo "1.0")
  q -j -c "from pts | values {g:0, lon, lat, w:$wv} | geo_mean_center 32198 | values {t:'centre', wid:'', key:'$wt', f:{x, y}}"
  q -j -c "from pts | values {g:0, lon, lat, w:$wv} | geo_std_distance 32198 | values {t:'centre', wid:'', key:'$wt', f:{sdd, sdd_area:area}}"
  q -j -c "from pts | values {g:0, lon, lat, w:$wv} | geo_std_ellipse 32198
    | values {t:'centre', wid:'', key:'$wt', f:{sigma_x, sigma_y, theta, area, eccentricity}}"
  q -j -c "from pts | values {g:0, lon, lat, w:$wv} | geo_std_ellipse 32198
    | unnest k:=[0, 89, 179, 359] with geometry
    | values {t:'sde_pos', wid:'', key:f'$wt {k}', f:{x:_gp_fwd(32198, geometry.coordinates[0][k][0], geometry.coordinates[0][k][1])[0],
                                                     y:_gp_fwd(32198, geometry.coordinates[0][k][0], geometry.coordinates[0][k][1])[1]}}"
done
q -j -c "from pts | values {g:0, lon, lat} | geo_kde_bandwidth 32198, 'scott' | values {t:'bw', wid:'', key:'', f:{scott:sigma}}"
q -j -c "from pts | values {g:0, lon, lat} | geo_kde_bandwidth 32198, 'silverman' | values {t:'bw', wid:'', key:'', f:{silverman:sigma}}"
$S $L -j -c "values {cid, d, w:1.0} | geo_kde_sum 6000.0 | values {t:'kde', wid:'', key:f'{cid}', f:{density}}" "$T/kde_in.jsonl"
$S $L -j -c "values {cid, d, w:w * 1.0} | geo_kde_sum 6000.0 | values {t:'kde', wid:'', key:f'{cid}', f:{density_w:density}}" "$T/kde_in.jsonl"
$S $L -j -c "values {d} | geo_clark_evans $($S -f line -c "values f'{area}, {perimeter}'" "$T/ce.jsonl")
  | values {t:'ce', wid:'', key:'', f:{r, p, r_donnelly, p_donnelly, se:1.0 / z * (r - 1.0), se_donnelly:1.0 / z_donnelly * (r_donnelly - 1.0)}}" "$T/ce_in.jsonl"
$S $L -j -c "values {t, wid:'', key, f:{sf:geo_norm_sf(key::float64), cdf:geo_norm_cdf(key::float64), p2:geo_norm_p2(key::float64)}}" "$T/pnorm.jsonl"
$S $L -j -c "values {t, wid:'', key, s:split(key, ' ')}
  | values {t, wid, key, f:{u:_gn_u(_gn_stream(s[0]::int64), s[1]::int64)}}" "$T/lecuyer.jsonl"
q -j -c "values {t:'median', wid:'', key:'postgis example',
  f:{x:st_geometricmedian({type:'MultiPoint',coordinates:[[10,10],[10,40],[40,10],[190,190]]}, null, 1000, false).coordinates[0],
     y:st_geometricmedian({type:'MultiPoint',coordinates:[[10,10],[10,40],[40,10],[190,190]]}, null, 1000, false).coordinates[1]}}"
q -j -c "values {t:'median', wid:'', key:'on a point', m:st_geometricmedian({type:'MultiPoint',coordinates:[[0,0],[0,0],[0,1],[1,0],[-1,0],[0,-1]]}, null, 1000, false)}
  | values {t, wid, key, f:{x:m.coordinates[0], y:m.coordinates[1]}}"
q -j -c "values {t:'median', wid:'', key:'heavy point', m:geo_geometric_median({type:'MultiPoint',coordinates:[[0,0],[3,0],[0,4]]}, [1,1,5], null, 1000, false)}
  | values {t, wid, key, f:{x:m.coordinates[0], y:m.coordinates[1]}}"
q -j -c "from pts | sort tid | values {p:_gp_fwd(32198, lon, lat), w:w * 1.0}
  | aggregate ps:=collect(p), ws:=collect(w)
  | values {a:st_geometricmedian({type:'MultiPoint', coordinates:ps}, 1e-6, 1000, false),
            b:geo_geometric_median({type:'MultiPoint', coordinates:ps}, ws, 1e-6, 1000, false)}
  | values {t:'median', wid:'', key:'pts', f:{x:a.coordinates[0], y:a.coordinates[1]}},
            {t:'median', wid:'', key:'pts weighted', f:{x:b.coordinates[0], y:b.coordinates[1]}}"
} > "$T/ours.jsonl"
# NaN (R writes null for it) found by _gs_nan: SuperDB makes NaN equal to itself, as Postgres (since super #7687)
$S $L -j -c "unnest e:=flatten(f) with t, wid, key
  | values {t, wid, key, field:e.path[0], a:typeof(e.value) == <float64> ? (_gs_nan(e.value) ? null : e.value) : e.value}" "$T/ours.jsonl" > "$T/ours-flat.jsonl"
$S -j -c "where t not in ['nb', 'ce_in', 'kde_in', 'kde_check', 'xy', 'ce_in']
  | values {t, wid:has(this, 'wid') ? this.wid : '',
            key:has(this, 'key') ? this.key : t == 'centre' ? f'{this.weighted}' : t == 'sde_pos' ? f'{this.weighted} {this.k}' : has(this, 'id') ? f'{this.id}' : t == 'kde' ? f'{this.cid}' : '',
            f:this}
  | unnest e:=flatten(f) with t, wid, key
  | values {t, wid, key, field:e.path[0], r:e.value}
  | where field not in ['t', 'wid', 'id', 'weighted', 'k', 'cid', 'perimeter', 'key'] and not (t == 'ce' and field == 'area')" $V/expected-r.jsonl> "$T/r-flat.jsonl"
$S -f line -c "
  from '$T/r-flat.jsonl'
  | join (from '$T/ours-flat.jsonl') as {R, O} on R.t = O.t and R.wid = O.wid and R.key = O.key and R.field = O.field
  | values {t:R.t, field:R.field, r:R.r, a:O.a,
            num:typeof(R.r) == <float64> or typeof(R.r) == <int64>}
  | values {t, field, num, ok:num ? (r is null and a is null) or (r is not null and a is not null and abs(a - r) <= 1e-9 * greatest(abs(a), abs(r)) + 1e-14) : r == a,
            rel:num and r is not null and a is not null and greatest(abs(a), abs(r)) > 0.0 ? abs(a - r) / greatest(abs(a), abs(r)) : 0.0}
  | aggregate n:=count(), bad:=count() filter (not ok), rel:=max(rel) by t
  | sort t
  | values f'{bad == 0 ? \"ok     \" : \"FAILED \"} {t}: {n} numbers, {bad} different, largest relative gap {rel}'" > "$T/cmp.txt"
cat "$T/cmp.txt"
grep -q FAILED "$T/cmp.txt" && failed=1
# R's own check: density.ppp at the points equals the sum of evaluate2Dkernel, the kernel compared above
kc=$($S -f line -c "where t == 'kde_check' | values max_rel <= 1e-12 ? f'ok      kde_check: density.ppp = the quartic kernel summed, gap {max_rel}' : f'FAILED  kde_check: gap {max_rel}'" $V/expected-r.jsonl)
echo "$kc"; case $kc in FAILED*) failed=1;; esac
# every R number has its counterpart
nr=$($S -f line -c "count()" "$T/r-flat.jsonl"); nm=$($S -f line -c "from '$T/r-flat.jsonl' | join (from '$T/ours-flat.jsonl') as {R, O} on R.t = O.t and R.wid = O.wid and R.key = O.key and R.field = O.field | count()")
if [ "$nr" = "$nm" ]; then echo "ok      all $nr numbers of R compared"; else echo "FAILED  $nr numbers of R, $nm compared"; failed=1; fi
# geo_kde finds every point within h: the same densities as geo_kde_sum on all the pairs (36 centres, h = 6 km)
$S -o "$T/centres.jsonl" -j -c "values [0,1,2,3,4,5] | unnest a:=this | unnest b:=[0,1,2,3,4,5] with a
  | values {cid:a * 6 + b + 1, lon:-71.8 + a * 0.2, lat:46.5 + b * 0.12}"
$S db create $A -q -orderby cid centres
$S db $A load -q -use centres "$T/centres.jsonl"
$S db create $A -q -orderby cid kdeall
q -o /dev/null -c "from centres | join (from pts) on true
  | values {cid:left.cid, d:geo_geodesic(left.lon, left.lat, right.lon, right.lat), w:1.0} | geo_kde_sum 6000.0 | load kdeall"
r=$(q -f line -c "from centres | geo_kde 'p', 6000.0
  | join (from kdeall) as {K, B} on K.cid = B.cid
  | aggregate m:=count(), bad:=count() filter (K.n != B.n or abs(K.density - B.density) > 1e-12 * B.density), pos:=count() filter (B.n > 0)
  | values f'{m} {bad} {pos}'")
set -- $r
if [ "$1" = 36 ] && [ "$2" = 0 ]; then echo "ok      geo_kde: 36 centres ($3 with points), the same as all the pairs"
else echo "FAILED  geo_kde: $r"; failed=1; fi
# edge cases
sh $V/edge.sh "$T" > "$T/edge.sup" 2>&1 || true
if cmp -s "$T/edge.sup" $V/expected-edge.sup; then echo "ok      edge cases: the same as expected-edge.sup"
else diff "$T/edge.sup" $V/expected-edge.sup | head -40; echo "FAILED  edge cases"; failed=1; fi
exit $failed
