#!/bin/sh
# shellcheck disable=SC2086  # $L is split on purpose (super -I options)
# usage: sh validation/knn/validate.sh   (exit 1 on a difference; about 40 s)
# Needs: super on the PATH or $SUPER; python3.
# spatial.knn, spatial.knn_others, spatial.dbscan and spatial.cluster_within (lib/geo-knn.spq) against all the pairs, in a throwaway
# database: 3,000 points of
# a fixed pseudo-random draw over Quebec (clusters around towns, isolated points in the north, duplicates, points on
# cell edges), 400 query points, N = 1, 4 and 25. Same neighbours, ranks and distances, or the test fails.
set -eu
cd "$(dirname "$0")/../.."
S=${SUPER:-super}
L="-I validation/import.spq"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
python3 -I - "$T" <<'EOF'
import json, random, sys
r = random.Random(42)
towns = [(-73.57, 45.50), (-71.21, 46.81), (-71.89, 45.40), (-72.55, 46.35), (-68.52, 48.45), (-77.79, 48.10)]
pts = []
for i in range(3000):
    k = i % 10
    if k < 6:
        x, y = towns[k]
        p = (x + r.gauss(0, 0.05), y + r.gauss(0, 0.03))
    elif k < 8:
        p = (r.uniform(-79.5, -57.5), r.uniform(45.0, 62.5))
    elif k == 8:
        p = pts[r.randrange(len(pts))][1:] if pts else (-73.5, 45.5)   # duplicate position
    else:
        # on a cell edge of geo.spq's grid (origin -80, 44; cells of 32 / 2^l degrees), inside Quebec
        c = 32.0 / 2 ** r.randrange(6, 15)
        p = (-80.0 + c * ((r.uniform(-79.5, -57.5) + 80.0) // c), 44.0 + c * ((r.uniform(45.0, 62.5) - 44.0) // c))
    pts.append((i + 1, round(p[0], 7), round(p[1], 7)))
with open(sys.argv[1] + "/targets.jsonl", "w") as f:
    for t, x, y in pts:
        f.write(json.dumps({"layer": "c", "tid": t, "lon": x, "lat": y}) + "\n")
# 200 points of the layer itself (pid = their tid, for spatial.knn_others) and 200 elsewhere (pid > 100000), all distinct
with open(sys.argv[1] + "/queries.jsonl", "w") as f:
    for t, x, y in r.sample(pts, 200):
        f.write(json.dumps({"pid": t, "lon": x, "lat": y}) + "\n")
    for i in range(200):
        f.write(json.dumps({"pid": 100001 + i, "lon": r.uniform(-79.5, -57.5), "lat": r.uniform(45.0, 55.0)}) + "\n")
EOF
$S db init -q "$T/lake" > /dev/null
$S db create -attach "$T/lake" -q -orderby key geo_knn_points
$S db create -attach "$T/lake" -q -orderby key geo_knn_counts
$S db create -attach "$T/lake" -q -orderby tid targets
$S db -attach "$T/lake" load -q -use targets "$T/targets.jsonl"
$S db -attach "$T/lake" $L -o /dev/null -c "from targets | spatial.prepare_knn" < /dev/null
$S db create -attach "$T/lake" -q -orderby pid q
$S db -attach "$T/lake" load -q -use q "$T/queries.jsonl"
failed=0
for n in 1 4 25; do
  for op in spatial.knn spatial.knn_others; do
    x=$([ $op = spatial.knn_others ] && echo "where left.pid != right.tid |" || echo "")
    $S db -attach "$T/lake" $L -f bsup -o "$T/k.bsup" -c "from q | $op 'c', $n"
    $S db -attach "$T/lake" $L -f bsup -o "$T/b.bsup" -c "from q | join (from targets | values {tid, tlon:lon, tlat:lat}) on true | $x
      values {pid:left.pid, tid:right.tid, d:spatial.geodesic(left.lon, left.lat, right.tlon, right.tlat)}
      | aggregate c:=collect({d, tid}) by pid | values {pid, best:[unnest c | sort d, tid | head $n]}
      | unnest i:=[$(seq 0 $((n - 1)) | paste -sd, -)] with pid, best | where i < len(best)
      | values {pid, tid:best[i].tid, rang:i + 1, d:best[i].d}"
    k=$($S -s -c "count()" "$T/k.bsup" | tr -d '\n'); b=$($S -s -c "count()" "$T/b.bsup" | tr -d '\n')
    # the same neighbours at the same ranks, at the same distance
    m=$($S -s -c "from '$T/k.bsup' | join (from '$T/b.bsup') on left.pid = right.pid and left.rang = right.rang
      | where left.tid == right.tid and abs(left.d - right.d) < 1e-6 | count()" | tr -d '\n')
    if [ "$k" = "$b" ] && [ "$m" = "$b" ]; then echo "ok      $op N=$n: $k neighbours, the same"
    else echo "FAILED  $op N=$n: $k neighbours, brute force $b, the same $m"; failed=1; fi
  done
done
# spatial.dbscan and spatial.cluster_within: the clusters of the points of the layer (all, then one in three), against
# DBSCAN computed in Python on all the pairs within eps
for eps in 1500 20000; do
  for m in 1 4; do
    for part in all third; do
      w=$([ $part = third ] && echo "where tid % 3 == 0 |" || echo "")
      op=$([ $m = 1 ] && echo "spatial.cluster_within 'c', $eps" || echo "spatial.dbscan 'c', $eps, $m")
      $S db -attach "$T/lake" $L -j -o "$T/g.json" -c "from targets | $w values {pid:tid, lon, lat} | $op"
      $S db -attach "$T/lake" $L -j -o "$T/p.json" -c "from targets | $w values {a:tid, lon, lat}
        | join (from targets | $w values {b:tid, blon:lon, blat:lat}) on true
        | where left.a < right.b and spatial.geodesic(left.lon, left.lat, right.blon, right.blat)::float64 <= $eps
        | values {a:left.a, b:right.b}"
      r=$($S db -attach "$T/lake" -j -c "from targets | $w values tid" | python3 -I -c '
import json, sys
pts = [json.loads(l) for l in sys.stdin]
pairs = [json.loads(l) for l in open(sys.argv[1])]
got = {r["pid"]: r for r in map(json.loads, open(sys.argv[2]))}
m = int(sys.argv[3])
nb = {p: [] for p in pts}
for e in pairs: nb[e["a"]].append(e["b"]); nb[e["b"]].append(e["a"])
core = {p for p in pts if len(nb[p]) + 1 >= m}
lab = {}
for p in sorted(core):
    if p in lab: continue
    comp, todo = [p], [p]; lab[p] = None
    while todo:
        q = todo.pop()
        for n in nb[q]:
            if n in core and n not in lab: lab[n] = None; comp.append(n); todo.append(n)
    for q in comp: lab[q] = min(comp)
for p in pts:
    if p not in core:
        c = [lab[n] for n in nb[p] if n in core]
        lab[p] = min(c) if c else None
bad = [p for p in pts if p not in got or got[p].get("cluster") != lab[p] or got[p].get("core") != (p in core)]
k = len({v for v in lab.values() if v is not None})
print(f"{len(pts)} {len(got)} {len(bad)} {k}")
' "$T/p.json" "$T/g.json" "$m")
      set -- $r
      if [ "$1" = "$2" ] && [ "$3" = 0 ]; then echo "ok      ${op%% *} eps=$eps minpts=$m $part: $1 points, $4 clusters, the same"
      else echo "FAILED  ${op%% *} eps=$eps minpts=$m $part: $1 points, $2 returned, $3 different"; failed=1; fi
    done
  done
done
# convergence: a chain of 3,000 points 100 m apart, numbered at random, is one cluster at 150 m
python3 -I -c '
import json, random, sys
r = random.Random(7); ids = list(range(1, 3001)); r.shuffle(ids)
for i, t in enumerate(ids): print(json.dumps({"layer": "ch", "tid": t, "lon": -74.0 + i * 0.00127, "lat": 46.0}))' > "$T/chain.jsonl"
$S db create -attach "$T/lake" -q -orderby tid chain
$S db -attach "$T/lake" load -q -use chain "$T/chain.jsonl"
$S db -attach "$T/lake" $L -o /dev/null -c "from chain | spatial.prepare_knn" < /dev/null
r=$($S db -attach "$T/lake" $L -s -c "from chain | values {pid:tid, lon, lat} | spatial.cluster_within 'ch', 150
  | aggregate e:=count() filter (is_error(this)), g:=count(distinct cluster) filter (not is_error(this)) | values f'{e} {g}'" | tr -d '"')
if [ "$r" = "0 1" ]; then echo "ok      spatial.cluster_within: a chain of 3,000 points, one cluster"
else echo "FAILED  spatial.cluster_within: a chain of 3,000 points: errors and clusters $r"; failed=1; fi
exit $failed
