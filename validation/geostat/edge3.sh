#!/bin/sh
# shellcheck disable=SC2086  # $L is split on purpose (super -I options)
# usage: sh validation/geostat/edge3.sh WORKDIR   (prints one line per case; validate3.sh compares them with
# expected-edge3.sup)
# Edge cases of lot 3 (lib/geo-krige.spq, lib/geo-relrisk.spq, lib/geo-tps.spq): bad parameters and rows, singular systems, points
# at the same place, places with no neighbour, the limits of size.
set -eu
cd "$(dirname "$0")/../.."
S=${SUPER:-super}
L="-I lib/geo-types.spq -I lib/geo.spq -I lib/geo-rel.spq -I lib/geo-knn.spq -I lib/st.spq -I lib/st-extra.spq -I lib/geo-stats.spq -I lib/geo-points.spq -I lib/geo-perm.spq -I lib/geo-pattern.spq -I lib/geo-autocorr.spq -I lib/geo-interp.spq -I lib/geo-gw.spq -I lib/geo-emerging.spq -I lib/geo-krige.spq -I lib/geo-relrisk.spq -I lib/geo-tps.spq"
T=$1/edge3
rm -rf "$T"; mkdir -p "$T"
c() { printf '%s\t' "$1"; shift; $S $L -s -c "$@" 2>&1 | tr '\n' ' ' | sed 's/ *$//'; echo; }
# five points about 1 km apart, two targets
P='values {tid:1,lon:-71.2,lat:46.8,v:1.},{tid:2,lon:-71.19,lat:46.8,v:2.},{tid:3,lon:-71.2,lat:46.81,v:4.},{tid:4,lon:-71.21,lat:46.795,v:3.},{tid:5,lon:-71.195,lat:46.79,v:6.}'
C='values {cid:1,lon:-71.198,lat:46.802},{cid:2,lon:-71.0,lat:46.9}'
M="{model:'Sph', nugget:0.1, psill:2.0, range:3000.0}"
# ---------------------------------------------------------------- kriging
c "krige: EPSG 4326 (degrees, one error)" "fork ($P) ($C) | geo_krige_points 4326, $M, null, null"
c "krige: EPSG 3857 (one error)" "fork ($P) ($C) | geo_krige_points 3857, $M, null, null"
c "krige: EPSG 900913 (Web Mercator too, one error)" "fork ($P) ($C) | geo_krige_points 900913, $M, null, null"
c "krige: MODEL null" "fork ($P) ($C) | geo_krige_points 32198, null, null, null"
c "krige: MODEL without range" "fork ($P) ($C) | geo_krige_points 32198, {model:'Sph', nugget:0.1, psill:2.0}, null, null"
c "krige: model Lin" "fork ($P) ($C) | geo_krige_points 32198, {model:'Lin', nugget:0.1, psill:2.0, range:3000.0}, null, null"
c "krige: nugget -1" "fork ($P) ($C) | geo_krige_points 32198, {model:'Sph', nugget:-1.0, psill:2.0, range:3000.0}, null, null"
c "krige: range 0" "fork ($P) ($C) | geo_krige_points 32198, {model:'Sph', nugget:0.1, psill:2.0, range:0.0}, null, null"
c "krige: nugget and psill 0" "fork ($P) ($C) | geo_krige_points 32198, {model:'Exp', nugget:0.0, psill:0.0, range:3000.0}, null, null"
c "krige: psill NaN" "fork ($P) ($C) | geo_krige_points 32198, {model:'Exp', nugget:0.0, psill:0.0 / 0.0, range:3000.0}, null, null"
c "krige: NMAX 0" "fork ($P) ($C) | geo_krige_points 32198, $M, 0, null"
c "krige: NMAX 1.5" "fork ($P) ($C) | geo_krige_points 32198, $M, 1.5, null"
c "krige: NMAX 301" "fork ($P) ($C) | geo_krige_points 32198, $M, 301, null"
c "krige: MAXDIST 0" "fork ($P) ($C) | geo_krige_points 32198, $M, null, 0.0"
c "krige: a null, a NaN and a string value, a row of neither kind (errors), the rest computed" "fork ($P, {tid:6,lon:-71.2,lat:46.8,v:null}, {tid:7,lon:-71.2,lat:46.8,v:0.0 / 0.0}, {tid:8,lon:-71.2,lat:46.8,v:'a'}, {x:1}) ($C) | geo_krige_points 32198, $M, null, null | values is_error(this) ? this : {cid, n}"
c "krige: no point within MAXDIST of target 2 (n 0, nulls)" "fork ($P) ($C) | geo_krige_points 32198, $M, null, 5000.0 | values {cid, n, pred:pred is null ? null : round(pred * 1e9) / 1e9}"
c "krige: a target at a point (its value, var 0)" "fork ($P) (values {cid:9,lon:-71.19,lat:46.8}) | geo_krige_points 32198, $M, null, null | values {cid, n, pred:round(pred * 1e9) / 1e9, var:round(var * 1e9) / 1e9}"
c "krige: one point (its value; var = 2 (C0 - c0))" "fork ($P | head 1) ($C | head 1) | geo_krige_points 32198, $M, null, null | values {n, pred, var:round(var * 1e9) / 1e9}"
c "krige: a pure nugget (psill 0: the mean, var = nugget (1 + 1/n))" "fork ($P) ($C | head 1) | geo_krige_points 32198, {model:'Sph', nugget:0.5, psill:0.0, range:100.0}, null, null | values {n, pred:round(pred * 1e9) / 1e9, var:round(var * 1e9) / 1e9}"
c "krige: two points at the same place (singular, an error for the target)" "fork ($P, {tid:6,lon:-71.19,lat:46.8,v:2.5}) ($C) | geo_krige_points 32198, $M, null, 5000.0"
c "krige: no point (n 0)" "$C | geo_krige_points 32198, $M, null, null"
c "krige: 301 points within reach of a target (one error, no prediction)" "fork (values 0 | unnest i:=_st_range(301) | values {tid:i, lon:-71.2 + (i % 20) * 0.001, lat:46.8 + (i / 20) * 0.001, v:i * 1.0}) ($C) | geo_krige_points 32198, $M, null, null"
c "krige: more than 20,000,000 pairs to examine (one error)" "fork (values 0 | unnest i:=_st_range(4500) | values {tid:i, lon:-71.2 + (i % 60) * 0.001, lat:46.8 + (i / 60) * 0.001, v:1.0}) (values 0 | unnest i:=_st_range(4500) | values {cid:i, lon:-71.2, lat:46.8}) | geo_krige_points 32198, $M, 10, null"
c "krige: a Gaussian model without nugget on points 1 cm apart (singular)" "values {tid:1,lon:-71.2,lat:46.8,v:1.},{tid:2,lon:-71.2000001,lat:46.8,v:2.},{tid:3,lon:-71.19,lat:46.8,v:3.},{cid:1,lon:-71.195,lat:46.8} | geo_krige_points 32198, {model:'Gau', nugget:0.0, psill:1.0, range:5000.0}, null, null"
# ---------------------------------------------------------------- cross-validation
c "krige_cv: a target row (error), the rest computed" "$P, {cid:1,lon:-71.2,lat:46.8} | geo_krige_cv 32198, $M, null, null | values is_error(this) ? this : {tid, n}"
c "krige_cv: a single point (n 0, nulls)" "$P | head 1 | geo_krige_cv 32198, $M, null, null"
c "krige_cv: two points at the same place (var 0: an error for each, the others computed)" "$P, {tid:6,lon:-71.19,lat:46.8,v:2.5} | geo_krige_cv 32198, $M, null, null | values is_error(this) ? this : {tid, n}"
c "krige_cv: zscore = residual / sqrt(var), residual = observed - pred" "$P | geo_krige_cv 32198, $M, null, null | values abs(zscore * sqrt(var) - residual) < 1e-12 and residual == observed - pred | uniq"
c "idw_cv: two points at the same place (the other's value)" "$P, {tid:6,lon:-71.19,lat:46.8,v:2.5} | geo_idw_cv 32198, 2.0, null, null | where tid == 2 or tid == 6 | values {tid, n, pred}"
c "idw_cv: P -1, NMAX 0, MAXDIST 0" "$P | geo_idw_cv 32198, -1.0, null, null"
c "idw_cv: NMAX 0" "$P | geo_idw_cv 32198, 2.0, 0, null"
c "idw_cv: MAXDIST 0" "$P | geo_idw_cv 32198, 2.0, null, 0.0"
c "idw_cv: EPSG 4326 (one error)" "$P | geo_idw_cv 4326, 2.0, null, null"
c "idw_cv: no other point within MAXDIST (n 0, nulls)" "$P, {tid:9,lon:-71.0,lat:46.9,v:1.0} | geo_idw_cv 32198, 2.0, null, 5000.0 | where tid == 9"
c "idw_cv: P 0 is the mean of the others" "$P | geo_idw_cv 32198, 0.0, null, null | where tid == 1 | values {n, pred}"
# ---------------------------------------------------------------- relative risk
Q='values {pid:1,lon:-71.2,lat:46.8,case:true},{pid:2,lon:-71.19,lat:46.8,case:false},{pid:3,lon:-71.2,lat:46.81,case:true},{pid:4,lon:-71.21,lat:46.795,case:false},{pid:5,lon:-71.195,lat:46.79,case:true}'
c "relrisk: SIGMA 0" "$Q | geo_relrisk 32198, 0.0"
c "relrisk: SIGMA NaN" "$Q | geo_relrisk 32198, 0.0 / 0.0"
c "relrisk: SIGMA '1'" "$Q | geo_relrisk 32198, '1'"
c "relrisk: EPSG 4326 (one error)" "$Q | geo_relrisk 4326, 1000.0"
c "relrisk: cases only" "$Q | where case | geo_relrisk 32198, 1000.0"
c "relrisk: one point" "$Q | head 1 | geo_relrisk 32198, 1000.0"
c "relrisk: case 'yes' and null (errors), the rest computed" "$Q, {pid:6,lon:-71.2,lat:46.8,case:'yes'}, {pid:7,lon:-71.2,lat:46.8,case:null} | geo_relrisk 32198, 1000.0 | values is_error(this) ? this : {pid}"
c "relrisk: a target beyond 8 SIGMA of every point (an error)" "$Q, {cid:1,lon:-71.0,lat:46.9} | geo_relrisk 32198, 1000.0 | values is_error(this) ? this : {pid}"
c "relrisk: p in [0, 1], rr = p / (1 - p), the norms" "$Q | geo_relrisk 32198, 1000.0 | values {ok:p >= 0.0 and p <= 1.0 and abs(rr - p / (1.0 - p)) < 1e-12 * rr and abs(p_norm - p * 5.0 / 3.0) < 1e-15 and abs(rr_norm - rr * 2.0 / 3.0) < 1e-15} | uniq"
c "relrisk: two clusters 20 km apart, the second without a control (its points: errors)" "$Q, {pid:11,lon:-70.94,lat:46.8,case:true}, {pid:12,lon:-70.939,lat:46.8,case:true} | geo_relrisk 32198, 500.0 | values is_error(this) ? this : {pid}"
c "relrisk: a SIGMA so small that spatstat underflows (p from the scaled sums)" "$Q | geo_relrisk 32198, 1.0 | values is_error(this) ? this : {pid, p:round(p * 1e9) / 1e9}"
c "relrisk: no row" "$Q | where false | geo_relrisk 32198, 1000.0"
W="{xmin:-206000.0, ymin:314000.0, xmax:-203000.0, ymax:318000.0}"
B="values 0 | unnest i:=_st_range(40) | values {pid:i, lon:-71.2 + (i % 8) * 0.004, lat:46.79 + (i / 8) * 0.004, case:i % 3 == 0}"
c "relrisk_bw: METHOD 'cv' (one error)" "$B | geo_relrisk_bw 32198, $W, 'cv'"
c "relrisk_bw: a window not a window (one error)" "$B | geo_relrisk_bw 32198, 'w', 'likelihood'"
c "relrisk_bw: EPSG 3857 (one error)" "$B | geo_relrisk_bw 3857, $W, 'likelihood'"
c "relrisk_bw: a target row and a point outside the window (errors), the rest computed" "values 0 | fork ($B) (values {cid:1,lon:-71.2,lat:46.8}, {pid:99,lon:-70.0,lat:46.8,case:true}) | geo_relrisk_bw 32198, $W, 'likelihood' | values is_error(this) ? this : {n, n_case}"
c "relrisk_bw: one type only" "$B | values {...this, case:true} | geo_relrisk_bw 32198, $W, 'leastsquares'"
c "relrisk_bw: a single case (likelihood: no finite cv)" "$B | values {...this, case:pid == 0} | geo_relrisk_bw 32198, $W, 'likelihood'"
c "relrisk_bw: a single case (least squares: computed)" "$B | values {...this, case:pid == 0} | geo_relrisk_bw 32198, $W, 'leastsquares' | values {iopt, len:len(cv)}"
c "relrisk_bw: 32 bandwidths, increasing, from hmin to hmax" "$B | geo_relrisk_bw 32198, $W, 'likelihood' | values {n:len(cv), up:[unnest cv | count {c:this, i} | values c.h] == [unnest cv | sort h | values h], first:cv[0].h == hmin, last:cv[31].h == hmax, s:sigma == cv[iopt - 1].h}"
c "relrisk_bw: two points at the same place, of the same type (hmin from the others: the same)" "values 0 | fork (fork ($B) (values {pid:100,lon:-71.2,lat:46.79,case:true}) | geo_relrisk_bw 32198, $W, 'likelihood' | values hmin) ($B | geo_relrisk_bw 32198, $W, 'likelihood' | values hmin) | uniq | count()"
c "relrisk_bw: two points at the same place, of two types (hmin from the stoyan bound)" "values 0 | fork ($B) (values {pid:100,lon:-71.2,lat:46.79,case:false}) | geo_relrisk_bw 32198, $W, 'likelihood' | values {hmin:round(hmin * 1e6) / 1e6, stoyan:round(0.15 / sqrt(27.0 / 12000000.0) / 5.0 * 1e6) / 1e6}"
c "relrisk: more than 20,000,000 pairs (one error)" "values 0 | unnest i:=_st_range(4500) | values {pid:i, lon:-71.2 + (i % 60) * 0.001, lat:46.8 + (i / 60) * 0.001, case:i % 2 == 0} | geo_relrisk 32198, 100.0"
# ---------------------------------------------------------------- thin plate spline ($P: the five points, $C: the two targets)
c "tps: EPSG 4326 (degrees, one error)" "fork ($P) ($C) | geo_tps_points 4326, 0.0"
c "tps: EPSG 3857 (one error)" "fork ($P) ($C) | geo_tps_points 3857, 0.0"
c "tps: LAMBDA -1" "fork ($P) ($C) | geo_tps_points 32198, -1.0"
c "tps: LAMBDA null" "fork ($P) ($C) | geo_tps_points 32198, null"
c "tps: LAMBDA NaN" "fork ($P) ($C) | geo_tps_points 32198, 0.0 / 0.0"
c "tps: a null value and a row of neither kind (errors), the rest computed" "fork ($P, {tid:6,lon:-71.2,lat:46.8,v:null}, {x:1}) ($C) | geo_tps_points 32198, 0.0 | values is_error(this) ? this : {cid}"
c "tps: LAMBDA 0 passes through the points" "fork ($P) ($P | values {cid:tid, lon, lat, v0:v}) | geo_tps_points 32198, 0.0 | values round(pred * 1e9) / 1e9"
c "tps: 2 points" "fork ($P | head 2) ($C) | geo_tps_points 32198, 0.0"
c "tps: 3 points (the plane through them, whatever LAMBDA)" "fork ($P | head 3) (values {cid:1,lon:-71.195,lat:46.805}) | fork (geo_tps_points 32198, 0.0) (geo_tps_points 32198, 1e9) | values round(pred * 1e9) / 1e9 | uniq"
c "tps: 4 points" "fork ($P | head 4) ($P | head 4 | values {cid:tid, lon, lat}) | geo_tps_points 32198, 0.0 | values round(pred * 1e9) / 1e9"
c "tps: points on a meridian (a straight line in Quebec Lambert: one error)" "values 0 | unnest i:=_st_range(6) | values {tid:i, lon:-71.2, lat:46.8 + i * 0.001, v:i * 1.0}, {cid:i, lon:-71.19, lat:46.8} | geo_tps_points 32198, 1.0"
c "tps: all the points at one place (one error)" "values {tid:1,lon:-71.2,lat:46.8,v:1.},{tid:2,lon:-71.2,lat:46.8,v:2.},{tid:3,lon:-71.2,lat:46.8,v:3.},{cid:1,lon:-71.2,lat:46.8} | geo_tps_points 32198, 1.0"
c "tps: two points at the same place, LAMBDA 0 (singular, one error)" "fork ($P, {tid:6,lon:-71.19,lat:46.8,v:2.5}) ($C) | geo_tps_points 32198, 0.0"
c "tps: two points at the same place, LAMBDA 1000 (computed)" "fork ($P, {tid:6,lon:-71.19,lat:46.8,v:2.5}) ($C) | geo_tps_points 32198, 1000.0 | values {cid, ok:pred > 0.0}"
c "tps: no target" "$P | geo_tps_points 32198, 0.0"
c "tps: no point" "$C | geo_tps_points 32198, 0.0"
c "tps: a very large LAMBDA (near the least squares plane: 2.959694 in R)" "fork ($P) ($C | head 1) | geo_tps_points 32198, 1e15 | values round(pred * 1e6) / 1e6"
c "tps: 501 points (one error)" "fork (values 0 | unnest i:=_st_range(501) | values {tid:i, lon:-71.2 + (i % 20) * 0.001, lat:46.8 + (i / 20) * 0.001, v:i * 1.0}) ($C) | geo_tps_points 32198, 1.0"
c "tps: more than 20,000,000 pairs (one error)" "fork (values 0 | unnest i:=_st_range(400) | values {tid:i, lon:-71.2 + (i % 20) * 0.001, lat:46.8 + (i / 20) * 0.001, v:i * 1.0}) (values 0 | unnest i:=_st_range(50001) | values {cid:i, lon:-71.2, lat:46.8}) | geo_tps_points 32198, 1.0"
# ---------------------------------------------------------------- extreme scales (the review of lot 3): no NaN, no infinite number
c "idw_points (lot 2): P 110 on points 1 km apart (the weights relative to the nearest: the nearest dominates)" "fork ($P) ($C) | geo_idw_points 32198, 110.0, null, null | values {cid, n, pred:round(pred * 1e9) / 1e9}"
c "idw_cv: P 110 (the nearest dominates)" "$P | geo_idw_cv 32198, 110.0, null, null | values {tid, pred:round(pred * 1e9) / 1e9}"
c "relrisk: SIGMA 1e-200 at the points (p the type of the nearest point; rr infinite where it is a case: an error)" "$Q | geo_relrisk 32198, 1e-200 | values {pid, case, p}"
c "relrisk: SIGMA 1e-200, a target at a case (no control weighs: an error), one farther (an error)" "$Q, {cid:1,lon:-71.2,lat:46.8}, {cid:2,lon:-71.198,lat:46.802} | geo_relrisk 32198, 1e-200 | where has(this, 'cid') or is_error(this)"
c "krige: psill 1e-200, nugget 0 (pred as psill 1, var 1e-200 times)" "values 0 | fork (fork ($P) ($C) | geo_krige_points 32198, {model:'Exp', nugget:0.0, psill:1e-200, range:3000.0}, null, null | values {cid, pred, v:var * 1e200}) (fork ($P) ($C) | geo_krige_points 32198, {model:'Exp', nugget:0.0, psill:1.0, range:3000.0}, null, null | values {cid, pred, v:var}) | aggregate a:=collect(this) by cid | values {cid, pred:abs(a[0].pred - a[1].pred) <= 1e-12 * abs(a[1].pred), var:abs(a[0].v - a[1].v) <= 1e-12 * a[1].v}"
c "krige: psill 1e-310 (subnormal), nugget 0" "fork ($P) ($C) | geo_krige_points 32198, {model:'Exp', nugget:0.0, psill:1e-310, range:3000.0}, null, null | values {cid, n, pred:round(pred * 1e9) / 1e9, var0:var == 0.0}"
c "krige: nugget 1e140, psill 1e140" "fork ($P) ($C) | geo_krige_points 32198, {model:'Sph', nugget:1e140, psill:1e140, range:3000.0}, null, null | values {cid, pred:round(pred * 1e9) / 1e9, var:round(var / 1e131) / 1e9}"
c "krige_cv: psill 1e-200 (zscores 1e100 times those of psill 1)" "values 0 | fork ($P | geo_krige_cv 32198, {model:'Exp', nugget:0.0, psill:1e-200, range:3000.0}, null, null | values {tid, z:zscore * 1e-100}) ($P | geo_krige_cv 32198, {model:'Exp', nugget:0.0, psill:1.0, range:3000.0}, null, null | values {tid, z:zscore}) | aggregate a:=collect(z) by tid | values abs(a[0] - a[1]) <= 1e-9 * abs(a[1]) | uniq"
c "tps: LAMBDA 1e200 (the least squares plane: 2.959694 in R)" "fork ($P) ($C | head 1) | geo_tps_points 32198, 1e200 | values round(pred * 1e6) / 1e6"
c "tps: LAMBDA 1e301 (refused)" "fork ($P) ($C | head 1) | geo_tps_points 32198, 1e301"
c "no NaN or infinite number in the outputs of these cases" "fork
  (fork ($P) ($C) | geo_idw_points 32198, 110.0, null, null) ($P | geo_idw_cv 32198, 110.0, null, null) ($P | geo_idw_cv 32198, 300.0, null, null)
  ($Q | geo_relrisk 32198, 1e-200) ($Q, {cid:1,lon:-71.2,lat:46.8} | geo_relrisk 32198, 1e-200)
  (fork ($P) ($C) | geo_krige_points 32198, {model:'Exp', nugget:0.0, psill:1e-200, range:3000.0}, null, null)
  (fork ($P) ($C) | geo_krige_points 32198, {model:'Exp', nugget:0.0, psill:1e-310, range:3000.0}, null, null)
  (fork ($P) ($C) | geo_krige_points 32198, {model:'Gau', nugget:1e-320, psill:4e-320, range:3000.0}, null, null)
  ($P | geo_krige_cv 32198, {model:'Exp', nugget:0.0, psill:1e-310, range:3000.0}, null, null)
  (fork ($P) ($C) | geo_tps_points 32198, 1e200) (fork ($P) ($C) | geo_tps_points 32198, 1e300)
  | where not is_error(this) | unnest e:=flatten(this) | where typeof(e.value) == <float64> and (_gs_nan(e.value) or abs(e.value) > 1.7976931348623157e308) | count()"
# ---------------------------------------------------------------- identifiers given twice, coordinates out of range
c "krige: a tid given twice (an error naming it, the rest computed)" "fork ($P, {tid:1,lon:-71.3,lat:46.7,v:9.}) ($C) | geo_krige_points 32198, $M, null, null | values is_error(this) ? this : {cid, n}"
c "krige: a cid given twice" "fork ($P) ($C, {cid:1,lon:-71.3,lat:46.7}) | geo_krige_points 32198, $M, null, null | values is_error(this) ? this : {cid, n}"
c "krige_cv: a tid given twice" "$P, {tid:1,lon:-71.3,lat:46.7,v:9.} | geo_krige_cv 32198, $M, null, null | values is_error(this) ? this : {tid, n}"
c "idw_cv: a tid given twice" "$P, {tid:'a',lon:-71.3,lat:46.7,v:9.}, {tid:'a',lon:-71.31,lat:46.7,v:9.} | geo_idw_cv 32198, 2.0, null, null | values is_error(this) ? this : {tid, n}"
c "relrisk: a pid given twice" "$Q, {pid:1,lon:-71.3,lat:46.7,case:false} | geo_relrisk 32198, 1000.0 | values is_error(this) ? this : {pid}"
c "relrisk_bw: a pid given twice" "values 0 | fork ($B) (values {pid:3,lon:-71.19,lat:46.8,case:true}) | geo_relrisk_bw 32198, $W, 'likelihood' | values is_error(this) ? this : {n}"
c "tps: a tid and a cid given twice" "fork ($P, {tid:2,lon:-71.3,lat:46.7,v:9.}) ($C, {cid:2,lon:-71.3,lat:46.7}) | geo_tps_points 32198, 0.0 | values is_error(this) ? this : {cid}"
c "krige: lat 95 and lon 200 (errors), the rest computed" "fork ($P, {tid:6,lon:-71.,lat:95.,v:1.}) ($C, {cid:3,lon:200.,lat:46.}) | geo_krige_points 32198, $M, null, null | values is_error(this) ? this : {cid, n}"
c "relrisk: lat -91 (an error)" "$Q, {pid:6,lon:-71.2,lat:-91.,case:true} | geo_relrisk 32198, 1000.0 | values is_error(this) ? this : {pid}"
c "tps: lon -180.5 (an error)" "fork ($P, {tid:6,lon:-180.5,lat:46.,v:1.}) ($C) | geo_tps_points 32198, 0.0 | values is_error(this) ? this : {cid}"
c "krige: lon 180 and lat 90 accepted (the bounds)" "fork ($P) (values {cid:3,lon:180.,lat:90.}) | geo_krige_points 32198, $M, 1, null | values is_error(this) ? this : {cid, n}"
c "krige: 30 points and 660,000 targets, without MAXDIST (the cost of each target counts: one error, at once)" "fork (values 0 | unnest i:=_st_range(30) | values {tid:i, lon:-71.2 + (i % 6) * 0.001, lat:46.8 + (i / 6) * 0.001, v:i * 1.0}) (values 0 | unnest i:=_st_range(660000) | values {cid:i, lon:-71.198, lat:46.802}) | geo_krige_points 32198, $M, null, null"
c "krige: a sum of n³ + 120,000 over the targets above 20,000,000,000 (one error)" "fork (values 0 | unnest i:=_st_range(300) | values {tid:i, lon:-71.2 + (i % 20) * 0.001, lat:46.8 + (i / 20) * 0.001, v:i * 1.0}) (values 0 | unnest i:=_st_range(800) | values {cid:i, lon:-71.19, lat:46.805}) | geo_krige_points 32198, $M, null, null"
