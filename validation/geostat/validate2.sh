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
#   - edge cases, against expected-edge2.sup.
set -eu
cd "$(dirname "$0")/../.."
S=${SUPER:-super}
V=validation/geostat
L="-I lib/geo.spq -I lib/geo-rel.spq -I lib/geo-knn.spq -I lib/st.spq -I lib/st-extra.spq -I lib/geo-stats.spq -I lib/geo-points.spq -I lib/geo-perm.spq"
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
} > "$T/ours2.jsonl"
$S $L -j -c "unnest e:=flatten(f) with t, key
  | values {t, key, field:e.path[0], a:typeof(e.value) == <float64> ? (_gs_nan(e.value) ? null : e.value) : e.value}" "$T/ours2.jsonl" > "$T/ours2-flat.jsonl"
$S -j -c "where t in ['moran_mc', 'lisa_perm']
  | values {t, key, f:this}
  | unnest e:=flatten(f) with t, key
  | values {t, key, field:e.path[0], r:e.value}
  | where field not in ['t', 'key']" $V/expected-r2.jsonl > "$T/r2-flat.jsonl"
$S -f line -c "
  from '$T/r2-flat.jsonl'
  | join (from '$T/ours2-flat.jsonl') as {R, O} on R.t = O.t and R.key = O.key and R.field = O.field
  | values {t:R.t, r:R.r, a:O.a}
  | values {t, ok:(r is null and a is null) or (r is not null and a is not null and abs(a - r) <= 1e-9 * greatest(abs(a), abs(r)) + 1e-14),
            rel:r is not null and a is not null and greatest(abs(a), abs(r)) > 0.0 ? abs(a - r) / greatest(abs(a), abs(r)) : 0.0}
  | aggregate n:=count(), bad:=count() filter (not ok), rel:=max(rel) by t
  | sort t
  | values f'{bad == 0 ? \"ok     \" : \"FAILED \"} {t} (exact): {n} numbers, {bad} different, largest relative gap {rel}'" > "$T/cmp2.txt"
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
cat "$T/cmp2.txt"
grep -q FAILED "$T/cmp2.txt" && failed=1
# edge cases
sh $V/edge2.sh "$T" > "$T/edge2.sup" 2>&1 || true
if cmp -s "$T/edge2.sup" $V/expected-edge2.sup; then echo "ok      edge cases: the same as expected-edge2.sup"
else diff "$T/edge2.sup" $V/expected-edge2.sup | head -40; echo "FAILED  edge cases"; failed=1; fi
exit $failed
