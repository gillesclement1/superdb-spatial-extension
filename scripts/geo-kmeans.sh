#!/bin/sh
# usage: sh geo-kmeans.sh K INPUT OUTPUT
# k-means in SuperSQL only (lib/geo-cluster.spq), PostGIS ST_ClusterKMeans(geom, K) OVER (): planar, on the
# coordinates as given.
#   INPUT   points {pid, x, y}, any format super reads
#   OUTPUT  BSUP {pid, x, y, c}: c the cluster, 0 to K - 1 (in the order of the seeds)
# Seeds by farthest-first traversal, 8 a pass, then rounds of Lloyd's algorithm, 10 a pass, until no point changes
# cluster.  SuperDB binary: $SUPER, else super on the PATH.  Library: $GEO_LIB, else ../lib next to this script.
set -eu
H=$(cd "$(dirname "$0")" && pwd)
S=${SUPER:-super}
P=${GEO_LIB:-$(cd "$H/../lib" && pwd)}
[ $# -eq 3 ] || { echo "usage: geo-kmeans.sh K INPUT OUTPUT" >&2; exit 2; }
T=${GEO_WORK:-$(mktemp -d)}; [ -n "${GEO_WORK:-}" ] || trap 'rm -rf "$T"' EXIT
mkdir -p "$T"
L="-I $P/geo.spq -I $P/geo-rel.spq -I $P/geo-knn.spq -I $P/geo-cluster.spq"
# shellcheck disable=SC2086
run() { "$S" $L "$@"; }
run -o "$T/k.bsup" -c "geo_kmeans_start ($1)::int64" "$2"
while n=$(run -f line -c "where kk < k | count()" "$T/k.bsup") && [ -n "$n" ] && [ "$n" != 0 ]; do
  run -o "$T/k2.bsup" -c "geo_kmeans_seeds" "$T/k.bsup"; mv "$T/k2.bsup" "$T/k.bsup"
done
run -o "$T/k2.bsup" -c "geo_kmeans_assign" "$T/k.bsup"; mv "$T/k2.bsup" "$T/k.bsup"
i=0
while n=$(run -f line -c "where moved | count()" "$T/k.bsup") && [ -n "$n" ] && [ "$n" != 0 ]; do
  run -o "$T/k2.bsup" -c "geo_kmeans_rounds" "$T/k.bsup"; mv "$T/k2.bsup" "$T/k.bsup"
  i=$((i + 1)); [ "$i" -lt 100 ] || { echo "geo-kmeans: not converged after 1000 rounds" >&2; exit 1; }
done
run -o "$3" -c "values {pid, x, y, c}" "$T/k.bsup"
