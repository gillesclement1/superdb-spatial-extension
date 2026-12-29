#!/bin/sh
# usage: sh geo-frechet.sh INPUT OUTPUT
# Discrete Fréchet distances in SuperSQL only (lib/geo-compare.spq), PostGIS ST_FrechetDistance(a, b) without
# densifying (GEOS's discrete Fréchet distance): planar, in the units of the coordinates (degrees).
#   INPUT   pairs {..., a, b} (two geometries of any type), any format super reads
#   OUTPUT  BSUP {..., a, b, d}: d null when a geometry is empty, an error when one is null or absent, or not valid
# The dynamic program advances 16 rows of every pair a pass (rows: the positions of the geometry with fewer).
# SuperDB binary: $SUPER, else super on the PATH.  Library: $GEO_LIB, else ../lib next to this script.
set -eu
. "$(dirname "$0")/geo-lib.sh"
[ $# -eq 2 ] || { echo "usage: geo-frechet.sh INPUT OUTPUT" >&2; exit 2; }
geo_work
geo_libs geo-compare
run -o "$T/f.bsup" -c "spatial.frechet_start" "$1"
geo_repeat geo-frechet 1000 "not spatial.frechet_done(this)" "$T/f.bsup" "spatial.frechet_rounds"
run -o "$2" -c "spatial.frechet_end" "$T/f.bsup"
