#!/bin/sh
# shellcheck disable=SC2086  # $L is split on purpose (super -I options)
# usage: sh validation/geostat/determinism.sh WORKDIR [RUNS [RUNS_OF_THE_SUMS]]
# The same query, run RUNS times (20 by default), gives the same bytes: floating-point sums depend on their order,
# and neither the order of a join's output nor the batching of the rows is fixed from run to run, so the library
# sorts and then sums with _gs_sum (geo-stats.spq), never with the aggregate's sum.  Lot 3 adds kriging, the
# cross-validations, the relative risk and the thin plate spline, on 900 points near Quebec City.  The layer is
# synthetic (no real data in the repository) and shaped as the real ones that showed the defect: a 30 x 30 grid of
# cells with sparse ids, queen neighbours (uneven weights row-standardised, and binary), other weights in the same
# pool, some of them errors, a value per cell from a trend and a fixed pseudo-random noise, two record types (an
# area in integers on some rows), several loads, and 6 times for the emerging hot spots.
set -eu
# the decimal point of awk and of the numbers printed (in fr_CA, a comma)
export LC_ALL=C
cd "$(dirname "$0")/../.."
S=${SUPER:-super}
N=${2:-20}
L="-I lib/geo-types.spq -I lib/geo.spq -I lib/geo-rel.spq -I lib/geo-knn.spq -I lib/st.spq -I lib/st-extra.spq -I lib/geo-stats.spq -I lib/geo-points.spq -I lib/geo-perm.spq -I lib/geo-pattern.spq -I lib/geo-autocorr.spq -I lib/geo-interp.spq -I lib/geo-gw.spq -I lib/geo-emerging.spq -I lib/geo-krige.spq -I lib/geo-relrisk.spq -I lib/geo-tps.spq"
T=$1/determinism
rm -rf "$T"; mkdir -p "$T"
A="-attach $T/lake"
$S db init -q "$T/lake" > /dev/null
$S db create $A -q -orderby wid geo_weights
$S db create $A -q -orderby id vals
$S db create $A -q -orderby id cube
$S db create $A -q -orderby tid pts
awk -v n="${GRID:-30}" 'BEGIN {

  for (r = 0; r < n; r++) for (c = 0; c < n; c++) {
    i = (r * n + c) * 37 + 11; k = 0
    for (dr = -1; dr <= 1; dr++) for (dc = -1; dc <= 1; dc++) {
      rr = r + dr; cc = c + dc
      if ((dr != 0 || dc != 0) && rr >= 0 && rr < n && cc >= 0 && cc < n) { k++; nb[k] = (rr * n + cc) * 37 + 11 }
    }
    t = 0; for (m = 1; m <= k; m++) { u[m] = 1 + (i + nb[m]) % 5; t += u[m] }
    for (m = 1; m <= k; m++) {
      printf "{wid:\"q\",i:%d,j:%d,w:%.17g}\n", i, nb[m], u[m] / t
      printf "{wid:\"b\",i:%d,j:%d,w:1.}\n", i, nb[m]
      printf "{wid:\"a\",i:%d,j:%d,w:%.17g}\n", i, nb[m], 0.5 / k
      printf "{wid:\"z\",i:%d,j:%d,w:%.17g}\n", i, nb[m], 2.0 / k
      if (m == 1) printf "{wid:\"e\",i:%d,j:%d,w:error({message:\"a weight that failed\",on:{i:%d,j:%d}})}\n", i, nb[m], i, nb[m]
    }
  }
}' > "$T/w.sup"
awk -v n="${GRID:-30}" 'BEGIN {
  s = 12345
  for (r = 0; r < n; r++) for (c = 0; c < n; c++) {
    s = (s * 1103515245 + 12345) % 2147483648; e = s / 2147483648 - 0.5
    s = (s * 1103515245 + 12345) % 2147483648; f = s / 2147483648 - 0.5
    i = (r * n + c) * 37 + 11
    # an area in integers for some rows, so the layer has two record types (as one loaded from a CSV file)
    printf "{id:%d,v:%.17g,x:%.17g,y:%.17g,km2:%s}\n", i, sin(r / 4.0) + cos(c / 5.0) + e, r * 0.1 + e, c * 0.07 + f, (i % 97 == 0 ? "3" : "3.5")
    for (t = 1; t <= 6; t++) printf "{id:%d,t:%d,v:%.17g}\n", i, t, sin(r / 4.0) + cos(c / 5.0) + e + (r < 10 ? 0.2 * t : 0.0) + 0.1 * sin(i + t) > "/dev/stderr"
  }
}' > "$T/v.sup" 2> "$T/cube.sup"
# points for kriging, cross-validation and the relative risk: the cells near Quebec City, about 230 m apart, shifted
# by the same noise, a value from the same trend, cases where it is high
awk -v n="${GRID:-30}" 'BEGIN {
  s = 777
  for (r = 0; r < n; r++) for (c = 0; c < n; c++) {
    s = (s * 1103515245 + 12345) % 2147483648; e = s / 2147483648 - 0.5
    s = (s * 1103515245 + 12345) % 2147483648; f = s / 2147483648 - 0.5
    v = sin(r / 4.0) + cos(c / 5.0) + e
    printf "{tid:%d,lon:%.7f,lat:%.7f,v:%.17g,case:%s}\n", (r * n + c) * 37 + 11, -71.3 + (c + e) * 0.003, 46.75 + (r + f) * 0.002, v, (v + f > 0.8 ? "true" : "false")
  }
}' > "$T/p.sup"
# several loads, so several objects that a query reads in parallel: the order of the rows then changes between runs
for f in w v cube p; do
  split -l 997 "$T/$f.sup" "$T/$f.part."
  case $f in w) p=geo_weights ;; v) p=vals ;; p) p=pts ;; *) p=cube ;; esac
  for x in "$T/$f.part."*; do $S db $A load -q -use $p "$x"; done
done
failed=0
# the sums inside the operators, quick enough to run many times: a sum that depends on the batching of the rows
# changes in about one run in fifty on this layer
M=${3:-200}
for q in "values {id, v} | _gs_values 'x' | _gs_moments | _gs_pairs 'q' | _ga_consts" \
         "values {id, v} | _gs_values 'x' | _gs_moments | sort this | tail 1" \
         "values {id, x, y} | geo_lee 'q'"; do
  k=0
  while [ $k -lt "$M" ]; do $S db $A $L -s -c "from vals | $q" | md5; k=$((k + 1)); done | sort -u > "$T/h.txt"
  h=$(wc -l < "$T/h.txt" | tr -d ' ')
  if [ "$h" = 1 ]; then echo "ok      determinism: $q, $M runs, the same bytes"
  else echo "FAILED  determinism: $q, $M runs, $h different outputs"; failed=1; fi
done
KM="{model:'Exp', nugget:0.1, psill:1.0, range:1500.0}"
KW="{xmin:-214000.0, ymin:309500.0, xmax:-206000.0, ymax:317000.0}"
for q in "geo_moran 'q'" "geo_geary 'b'" "geo_geary 'q'" "geo_lee 'q'|x" "geo_lisa 'q'" "geo_gi_star 'b'" "geo_gi 'b'" "geo_moran_mc 'q', 199, 3" "geo_lisa_perm 'q', 99, 3" "geo_joincount 'b'|jc" "ehs" \
         "geo_krige_points|k" "geo_krige_cv|k" "geo_idw_cv|k" "geo_relrisk|k" "geo_relrisk_bw|k" "geo_relrisk_bw|ls" "geo_tps_points|k"; do
  case $q in
    "geo_krige_points|k") c="fork (from pts | values {tid, lon, lat, v}) (from pts | where tid % 5 == 1 | values {cid:tid, lon:lon + 0.0011, lat}) | geo_krige_points 32198, $KM, 16, 2000.0" ;;
    "geo_krige_cv|k") c="from pts | values {tid, lon, lat, v} | geo_krige_cv 32198, $KM, 12, null" ;;
    "geo_idw_cv|k") c="from pts | values {tid, lon, lat, v} | geo_idw_cv 32198, 2.0, null, 1500.0" ;;
    "geo_relrisk|k") c="fork (from pts | values {pid:tid, lon, lat, case}) (from pts | where tid % 7 == 1 | values {cid:tid, lon:lon + 0.0011, lat}) | geo_relrisk 32198, 400.0" ;;
    "geo_relrisk_bw|k") c="from pts | where tid % 3 == 1 | values {pid:tid, lon, lat, case} | geo_relrisk_bw 32198, $KW, 'likelihood'" ;;
    "geo_tps_points|k") c="fork (from pts | where tid % 3 == 1 | values {tid, lon, lat, v}) (from pts | where tid % 7 == 1 | values {cid:tid, lon:lon + 0.0011, lat}) | geo_tps_points 32198, 1000.0" ;;
    "geo_relrisk_bw|ls") c="from pts | where tid % 3 == 1 | values {pid:tid, lon, lat, case} | geo_relrisk_bw 32198, $KW, 'leastsquares'" ;;
    *"|x") c="from vals | values {id, x, y} | ${q%|x}" ;;
    *"|jc") c="from vals | values {id, v:v > 0.5 ? 'a' : 'b'} | ${q%|jc}" ;;
    ehs) c="from cube | geo_emerging_hotspots 'b', 1, 49, 3, 0.05" ;;
    *) c="from vals | values {id, v} | $q" ;;
  esac
  k=0
  while [ $k -lt "$N" ]; do $S db $A $L -s -c "$c" | md5; k=$((k + 1)); done | sort -u > "$T/h.txt"
  h=$(wc -l < "$T/h.txt" | tr -d ' ')
  if [ "$h" = 1 ]; then echo "ok      determinism: ${q%|*}, $N runs, the same bytes"
  else echo "FAILED  determinism: ${q%|*}, $N runs, $h different outputs"; failed=1; fi
done
# super db (a lake, its default parallelism: the plan splits an aggregate into partials, one per branch, over
# several objects) against a reading in order: super -c on the same rows from files (-i sup, a directory of its
# own, the library with absolute paths) for the operators that read no pool; for those that read geo_weights, a
# lake where each pool is one object (super -c reruns the from of a join inside an op once per input row: 900
# times the pairs).  The same bytes.
F=$T/files
mkdir -p "$F"
$S db init -q "$T/lake1" > /dev/null
for p in vals geo_weights pts; do
  $S db $A -s -c "from $p" > "$F/$p"
  case $p in vals) k=id ;; geo_weights) k=wid ;; *) k=tid ;; esac
  $S db create -attach "$T/lake1" -q -orderby $k $p
  $S db -attach "$T/lake1" load -q -use $p "$F/$p"
done
LA=$(echo "$L" | sed "s|-I lib/|-I $PWD/lib/|g")
for q in "c|from pts | values {tid, lon, lat, v} | geo_krige_cv 32198, $KM, 12, null" \
         "c|fork (from pts | values {tid, lon, lat, v}) (from pts | where tid % 7 == 1 | values {cid:tid, lon:lon + 0.0011, lat}) | geo_idw_points 32198, 2.0, 8, 1500.0" \
         "1|from vals | values {id, v} | geo_moran 'q'" "1|from vals | values {id, v} | geo_geary 'q'" \
         "1|from vals | values {id, v} | geo_lisa_perm 'q', 99, 3"; do
  r=${q%%|*}; q=${q#*|}
  $S db $A $L -s -c "$q" > "$T/db.sup"
  if [ "$r" = c ]; then (cd "$F" && $S -i sup $LA -s -c "$q") > "$T/c.sup"; w="super -c"
  else $S db -attach "$T/lake1" $L -s -c "$q" > "$T/c.sup"; w="one object"; fi
  ne=$(grep -c "error(" "$T/db.sup" || true)
  if [ "$ne" = 0 ] && [ -s "$T/db.sup" ] && cmp -s "$T/db.sup" "$T/c.sup"; then echo "ok      super db = $w: ${q##*| }"
  else echo "FAILED  super db and $w differ (or an error): ${q##*| }"; failed=1; fi
done
exit $failed
