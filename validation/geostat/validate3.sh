#!/bin/sh
# shellcheck disable=SC2086  # $L is split on purpose (super -I options)
# usage: sh validation/geostat/validate3.sh   (exit 1 on a difference)
# Needs: super on the PATH or $SUPER.  R is not needed: its values are in expected-r3.jsonl and expected-r3-tps.jsonl
# (reference3.R and reference3-tps.R write them).
# Lot 3 of the spatial statistics against R, on the test data pts.jsonl, meuse.jsonl and relrisk.jsonl:
#   - gstat's krige (ordinary kriging, local by nmax and maxdist, or global), prediction and variance, on the field
#     of lot 2 over pts.jsonl (EPSG:32198) and on log(zinc) of meuse (EPSG:32631): within a relative 1e-9;
#   - gstat's krige.cv (leave-one-out), of kriging and of IDW: within a relative 1e-9 (residual and zscore relative
#     to the observed value, of which they are a small difference);
#   - spatstat's relrisk at the points (leave-one-out) and its densities (densityfun) at targets, and bw.relrisk
#     (likelihood and least squares cross-validation, its 32 bandwidths): within a relative 1e-9;
#   - fields' Tps (the thin plate spline, LAMBDA > 0) and the same equations solved in R (LAMBDA 0), at targets and
#     at the points, on the same two fields: within a relative 1e-9 (1e-8 for LAMBDA 0 on pts.jsonl, a badly
#     conditioned system, reported apart);
#   - edge cases, against expected-edge3.sup.
set -eu
cd "$(dirname "$0")/../.."
S=${SUPER:-super}
V=validation/geostat
L="-I lib/geo-types.spq -I lib/geo.spq -I lib/geo-rel.spq -I lib/geo-knn.spq -I lib/st.spq -I lib/st-extra.spq -I lib/geo-stats.spq -I lib/geo-points.spq -I lib/geo-perm.spq -I lib/geo-pattern.spq -I lib/geo-autocorr.spq -I lib/geo-interp.spq -I lib/geo-gw.spq -I lib/geo-emerging.spq -I lib/geo-krige.spq -I lib/geo-relrisk.spq -I lib/geo-tps.spq"
T=${GEOSTAT_WORK:-$(mktemp -d)}; [ -n "${GEOSTAT_WORK:-}" ] || trap 'rm -rf "$T"' EXIT; mkdir -p "$T"
R3=$V/expected-r3.jsonl
failed=0
# the points and the targets
FV="values {tid, lon, lat, v:10.0 + 2.0 * sin(lon * 15.0) + 2.0 * cos(lat * 20.0) + w * 0.3}"
$S -j -c "$FV" $V/pts.jsonl > "$T/pts.jsonl"
$S -j -c "where t == 'krige_target' | values {cid:key::int64, lon, lat}" $R3 > "$T/pts-t.jsonl"
$S -j -c "where has(this, 'mid') | values {tid:mid, lon, lat, v:log(zinc * 1.0)}" $V/meuse.jsonl > "$T/meuse.jsonl"
$S -j -c "where has(this, 'gid') | values {cid:gid, lon, lat}" $V/meuse.jsonl > "$T/meuse-t.jsonl"
# the models, as geo_variogram_fit gives them
model() { $S -s -c "where t == 'krige_model' and key == '$1' | values {model, nugget, psill, range}" $R3; }
{
# ---------------------------------------------------------------- ordinary kriging
for a in "pts sph n20|pts sph|20, null" "pts sph n50 d20000|pts sph|50, 20000.0" "pts exp n10 d8000|pts exp|10, 8000.0" \
         "pts gau n30|pts gau|30, null" "pts exp d3000|pts exp|null, 3000.0" "meuse sph|meuse sph|null, null" \
         "meuse sph n40|meuse sph|40, null" "meuse sph n20 d1000|meuse sph|20, 1000.0" "meuse exp n30|meuse exp|30, null"; do
  k=${a%%|*}; r=${a#*|}; m=${r%%|*}; o=${r#*|}; d=${k%% *}
  e=$([ "$d" = pts ] && echo 32198 || echo 32631)
  $S $L -j -c "geo_krige_points $e, $(model "$m"), $o | values {t:'krige', key:f'$k {cid}', f:{pred, var}}" "$T/$d.jsonl" "$T/$d-t.jsonl"
done
# ---------------------------------------------------------------- leave-one-out cross-validation
for a in "pts sph n20|pts sph|20, null" "pts exp n10 d8000|pts exp|10, 8000.0" "meuse sph n40|meuse sph|40, null" "meuse exp n30|meuse exp|30, null"; do
  k=${a%%|*}; r=${a#*|}; m=${r%%|*}; o=${r#*|}; d=${k%% *}
  e=$([ "$d" = pts ] && echo 32198 || echo 32631)
  $S $L -j -c "geo_krige_cv $e, $(model "$m"), $o | values {t:'cv', key:f'$k {tid}', f:{observed, pred, var, residual, zscore}}" "$T/$d.jsonl"
done
for a in "idw pts p2 n8|pts|2.0, 8, null" "idw pts p1 d5000|pts|1.0, null, 5000.0" "idw meuse p2|meuse|2.0, null, null"; do
  k=${a%%|*}; r=${a#*|}; d=${r%%|*}; o=${r#*|}
  e=$([ "$d" = pts ] && echo 32198 || echo 32631)
  $S $L -j -c "geo_idw_cv $e, $o | values {t:'cv', key:f'$k {tid}', f:{observed, pred, residual}}" "$T/$d.jsonl"
done
# ---------------------------------------------------------------- relative risk
for a in "amacrine|500 1000 2500" "lansing|800 2000" "ants|1000 2500"; do
  set=${a%%|*}
  for s in ${a#*|}; do
    $S $L -j -c "where set == '$set' and not has(this, 'window') | values has(this, 'pid') ? {pid, lon, lat, case} : {cid, lon, lat}
      | geo_relrisk 32198, $s.0
      | values {t:has(this, 'pid') ? 'relrisk' : 'relrisk_at', id:has(this, 'pid') ? pid : cid, f:{p, rr, p_norm, rr_norm}}
      | values {t, key:f'$set $s {id}', f}" $V/relrisk.jsonl
  done
  W=$($S -f line -c "where set == '$set' and has(this, 'window') | values window" $V/relrisk.jsonl)
  for m in likelihood leastsquares; do
    $S $L -j -c "where set == '$set' and has(this, 'pid') | values {pid, lon, lat, case} | geo_relrisk_bw 32198, $W, '$m'
      | fork
        ( values {t:'relrisk_bw', key:'$set $m', f:{sigma, iopt, hmin, hmax}} )
        ( unnest c:=cv with k:=0 | count {r:this, i} | values {t:'relrisk_cv', key:f'$set $m {i}', f:{h:r.c.h, cv:r.c.cv}} )" $V/relrisk.jsonl
  done
done
# ---------------------------------------------------------------- thin plate spline (at the targets, t, and at the points, p)
for a in "meuse|0.0|0" "meuse|10.0|10" "meuse|1000.0|1000" "meuse|100000.0|1e+05" "pts|0.0|0" "pts|10000.0|10000" "pts|10000000.0|1e+07"; do
  d=${a%%|*}; r=${a#*|}; l=${r%%|*}; k=${r#*|}
  e=$([ "$d" = pts ] && echo 32198 || echo 32631)
  $S $L -j -c "values has(this, 'cid') ? {cid:f't {cid}', lon, lat} : this
    | fork ( values this ) ( where has(this, 'tid') | values {cid:f'p {tid}', lon, lat} )
    | geo_tps_points $e, $l | values {t:'tps', key:f'$d $k {cid}', f:{pred}}" "$T/$d.jsonl" "$T/$d-t.jsonl"
done
} > "$T/ours3.jsonl"
$S $L -j -c "unnest e:=flatten(f) with t, key
  | values {t, key, field:e.path[0], a:typeof(e.value) == <float64> ? (_gs_nan(e.value) ? 'NaN' : e.value) : e.value}" "$T/ours3.jsonl" > "$T/ours3-flat.jsonl"
$S -j -c "where t in ['krige', 'cv', 'relrisk', 'relrisk_at', 'relrisk_bw', 'relrisk_cv', 'tps']
  | values {t, key, f:this}
  | unnest e:=flatten(f) with t, key
  -- the spline through the 400 points (LAMBDA 0) is a badly conditioned system (condition 1e7 in the null space of
  -- Tᵀ, terms c_i K_i up to 1e6 times the values): neither R nor the extension passes through the points closer than
  -- 2e-9 (R) and 8e-10 (the extension); within 1e-8 there, reported apart
  | values {t, g:t == 'tps' and grep('^pts 0 ', key) ? 'tps_lambda0_pts' : t, key, field:e.path[0], r:e.value, tol:t == 'tps' and grep('^pts 0 ', key) ? 1e-8 : 1e-9,
            -- a residual is a small difference: its error is that of pred, measured against the observed value
            s:t == 'cv' and e.path[0] == 'residual' ? abs(f.observed) : t == 'cv' and e.path[0] == 'zscore' ? abs(f.observed) / sqrt(f.var) : 0.0}
  | where field not in ['t', 'key'] and not (grep('^idw', key) and field in ['var', 'zscore'])" $R3 $V/expected-r3-tps.jsonl > "$T/r3-flat.jsonl"
$S -f line -c "
  from '$T/r3-flat.jsonl'
  | join (from '$T/ours3-flat.jsonl') as {R, O} on R.t = O.t and R.key = O.key and R.field = O.field
  | values {t:R.g, r:R.r, a:O.a, s:R.s, tol:R.tol}
  | values {t, ok:(r is null and a is null) or (r is not null and a is not null and typeof(a) != <string> and abs(a - r) <= tol * greatest(abs(a), abs(r), s) + 1e-14),
            rel:r is not null and a is not null and typeof(a) != <string> and greatest(abs(a), abs(r), s) > 0.0 ? abs(a - r) / greatest(abs(a), abs(r), s) : 0.0}
  | aggregate n:=count(), bad:=count() filter (not ok), rel:=max(rel) by t
  | sort t
  | values f'{bad == 0 ? \"ok     \" : \"FAILED \"} {t}: {n} numbers, {bad} different, largest relative gap {rel}'" > "$T/cmp3.txt"
nr=$($S -f line -c "count()" "$T/r3-flat.jsonl"); nm=$($S -f line -c "from '$T/r3-flat.jsonl' | join (from '$T/ours3-flat.jsonl') as {R, O} on R.t = O.t and R.key = O.key and R.field = O.field | count()")
if [ "$nr" = "$nm" ]; then echo "ok      all $nr numbers of R compared" >> "$T/cmp3.txt"; else echo "FAILED  $nr numbers of R, $nm compared" >> "$T/cmp3.txt"; fi
# no NaN, no infinite number in any output
nn=$($S -f line -c "where typeof(a) == <string> and a == 'NaN' or (typeof(a) == <float64> and abs(a) > 1.7976931348623157e308) | count()" "$T/ours3-flat.jsonl")
[ "$nn" = 0 ] && echo "ok      no NaN or infinite number in the outputs" >> "$T/cmp3.txt" || echo "FAILED  $nn NaN or infinite numbers in the outputs" >> "$T/cmp3.txt"
cat "$T/cmp3.txt"
grep -q FAILED "$T/cmp3.txt" && failed=1
# edge cases
sh $V/edge3.sh "$T" > "$T/edge3.sup" 2>&1 || true
if cmp -s "$T/edge3.sup" $V/expected-edge3.sup; then echo "ok      edge cases: the same as expected-edge3.sup"
else diff "$T/edge3.sup" $V/expected-edge3.sup | head -40; echo "FAILED  edge cases"; failed=1; fi
exit $failed
