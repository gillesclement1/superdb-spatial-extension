#!/bin/sh
# usage: sh geo-frechet.sh INPUT OUTPUT
# Discrete Fréchet distances in SuperSQL only (lib/geo-compare.spq), PostGIS ST_FrechetDistance(a, b) without
# densifying (GEOS's discrete Fréchet distance): planar, in the units of the coordinates (degrees).
#   INPUT   pairs {..., a, b} (two geometries of any type), any format super reads
#   OUTPUT  BSUP {..., a, b, d}: d null when a geometry is empty
# The dynamic program advances 16 rows of every pair a pass (rows: the positions of the geometry with fewer).
# SuperDB binary: $SUPER, else super on the PATH.  Library: $GEO_LIB, else ../lib next to this script.
set -eu
H=$(cd "$(dirname "$0")" && pwd)
S=${SUPER:-super}
P=${GEO_LIB:-$(cd "$H/../lib" && pwd)}
[ $# -eq 2 ] || { echo "usage: geo-frechet.sh INPUT OUTPUT" >&2; exit 2; }
T=${GEO_WORK:-$(mktemp -d)}; [ -n "${GEO_WORK:-}" ] || trap 'rm -rf "$T"' EXIT
mkdir -p "$T"
L="-I $P/geo.spq -I $P/geo-rel.spq -I $P/st.spq -I $P/st-extra.spq -I $P/geo-compare.spq"
# shellcheck disable=SC2086
run() { "$S" $L "$@"; }
run -o "$T/f.bsup" -c "geo_frechet_start" "$1"
i=0
while n=$(run -f line -c "where not geo_frechet_done(this) | count()" "$T/f.bsup") && [ -n "$n" ] && [ "$n" != 0 ]; do
  run -o "$T/f2.bsup" -c "geo_frechet_rounds" "$T/f.bsup"; mv "$T/f2.bsup" "$T/f.bsup"
  i=$((i + 1)); [ "$i" -lt 1000 ] || { echo "geo-frechet: no end" >&2; exit 1; }
done
run -o "$2" -c "geo_frechet_end" "$T/f.bsup"
