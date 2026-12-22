#!/bin/sh
# shellcheck disable=SC2086  # $L is split on purpose (super -I options)
# usage: sh validation/geostat/edge2.sh WORKDIR   (prints one line per case; validate2.sh compares them with
# expected-edge2.sup)
# Edge cases of lot 2 (lib/geo-perm.spq and the files after it): null and NaN values, variance 0, islands, bad
# parameters, seeds, a unit its own neighbour, too few units.
set -eu
cd "$(dirname "$0")/../.."
S=${SUPER:-super}
L="-I lib/geo.spq -I lib/geo-rel.spq -I lib/geo-knn.spq -I lib/st.spq -I lib/st-extra.spq -I lib/geo-stats.spq -I lib/geo-points.spq -I lib/geo-perm.spq"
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
