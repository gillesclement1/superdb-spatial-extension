#!/bin/sh
# usage: sh geo-kmeans.sh K INPUT OUTPUT
# k-means in SuperSQL only (lib/geo-cluster.spq), PostGIS ST_ClusterKMeans(geom, K) OVER (): planar, on the
# coordinates as given.
#   INPUT   points {pid, x, y}, any format super reads
#   OUTPUT  BSUP {pid, x, y, c}: c the cluster, 0 to K - 1 (in the order of the seeds)
# Seeds by farthest-first traversal, 8 a pass, then rounds of Lloyd's algorithm, 10 a pass, until no point changes
# cluster.  SuperDB binary: $SUPER, else super on the PATH.  Library: $GEO_LIB, else ../lib next to this script.
set -eu
. "$(dirname "$0")/geo-lib.sh"
[ $# -eq 3 ] || { echo "usage: geo-kmeans.sh K INPUT OUTPUT" >&2; exit 2; }
geo_work
geo_libs geo-cluster
run -o "$T/k.bsup" -c "spatial.kmeans_start ($1)::int64" "$2"
# the seeds, 8 a pass
geo_repeat geo-kmeans 100000 "kk < k" "$T/k.bsup" "spatial.kmeans_seeds"
run -o "$T/k2.bsup" -c "spatial.kmeans_assign" "$T/k.bsup"; mv "$T/k2.bsup" "$T/k.bsup"
# Lloyd, 10 rounds a pass, until no point moves (at most 1000 rounds)
geo_repeat geo-kmeans 100 "moved" "$T/k.bsup" "spatial.kmeans_rounds"
run -o "$3" -c "values {pid, x, y, c}" "$T/k.bsup"
