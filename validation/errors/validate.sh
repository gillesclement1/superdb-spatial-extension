#!/bin/sh
# shellcheck disable=SC2086  # $L is split on purpose (super -I options)
# usage: sh validation/errors/validate.sh   (exit 1 on a difference; a few seconds)
# Needs: super on the PATH or $SUPER.
# The st_* functions and geos.bbox on values they do not take: a GeometryCollection, an empty geometry, an unknown
# type, null, a value that is not a geometry, coordinates that are not numbers (or not at the depth of the type), a
# bbox that is not numbers.  Each gives the right value (collections, where the function supports
# them) or an explicit error, never a silent 0 or null; the result must equal validation/errors/expected.sup.
set -eu
cd "$(dirname "$0")/../.."
S=${SUPER:-super}
L="-I validation/import.spq"
$S $L -s -c '
  values
    {f:"geos.area", k, r:geos.area(g)}, {f:"geos.length", k, r:geos.length(g)}, {f:"geos.perimeter", k, r:geos.perimeter(g)},
    {f:"geos.numgeometries", k, r:geos.numgeometries(g)}, {f:"geos.geometryn", k, r:geos.geometryn(g, 2)},
    {f:"geos.npoints", k, r:geos.npoints(g)}, {f:"geos.isempty", k, r:geos.isempty(g)}, {f:"geos.xmin", k, r:geos.xmin(g)},
    {f:"geos.envelope", k, r:geos.envelope(g)}, {f:"geos.expand", k, r:geos.expand(g, 1)},
    {f:"geos.distance", k, r:geos.distance(g, geos.point(-71.2, 46.8))}, {f:"geos.asgeojson", k, r:geos.asgeojson(g)},
    {f:"geos.astext", k, r:geos.astext(g)}, {f:"geos.force2d", k, r:geos.force2d(g)},
    {f:"geos.flipcoordinates", k, r:geos.flipcoordinates(g)}, {f:"geos.geohash", k, r:geos.geohash(g)},
    {f:"geos.reverse_geom", k, r:geos.reverse_geom(g)}, {f:"geos.isclosed", k, r:geos.isclosed(g)},
    {f:"geos.centroid", k, r:geos.centroid(g)}, {f:"geos.x", k, r:geos.x(g)}, {f:"geos.bbox", k, r:geos.bbox(g)},
    {f:"geos.to_multipolygon", k, r:geos.to_multipolygon(g)}, {f:"geos.contains", k, r:geos.contains(g, geos.point(0.5, 0.5))},
    {f:"geos.intersects", k, r:geos.intersects(geos.point(0.5, 0.5), g)}, {f:"geos.covers", k, r:geos.covers(g, geos.point(0.5, 0.5))},
    {f:"geos.within", k, r:geos.within(geos.point(0.5, 0.5), g)}, {f:"geos.asbinary", k, r:geos.asbinary(g)},
    {f:"geos.asewkb", k, r:geos.asewkb(g)}, {f:"geos.ashexewkb", k, r:geos.ashexewkb(g)}
  | sort f, k' validation/errors/cases.sup > "${TMPDIR:-/tmp}/errors.$$.sup"
if cmp -s "${TMPDIR:-/tmp}/errors.$$.sup" validation/errors/expected.sup; then
  rm -f "${TMPDIR:-/tmp}/errors.$$.sup"; echo "errors: same results"
else
  diff "${TMPDIR:-/tmp}/errors.$$.sup" validation/errors/expected.sup | head -20; rm -f "${TMPDIR:-/tmp}/errors.$$.sup"; exit 1
fi
