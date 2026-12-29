#!/bin/sh
# shellcheck disable=SC2086  # $L is split on purpose (super -I options)
# usage: sh validation/errors/validate.sh   (exit 1 on a difference; a few seconds)
# Needs: super on the PATH or $SUPER.
# The st_* functions and spatial.bbox on values they do not take: a GeometryCollection, an empty geometry, an unknown
# type, null, a value that is not a geometry, coordinates that are not numbers (or not at the depth of the type), a
# bbox that is not numbers.  Each gives the right value (collections, where the function supports
# them) or an explicit error, never a silent 0 or null; the result must equal validation/errors/expected.sup.
set -eu
cd "$(dirname "$0")/../.."
S=${SUPER:-super}
L="-I validation/import.spq"
$S $L -s -c '
  values
    {f:"spatial.area", k, r:spatial.area(g)}, {f:"spatial.length", k, r:spatial.length(g)}, {f:"spatial.perimeter", k, r:spatial.perimeter(g)},
    {f:"spatial.numgeometries", k, r:spatial.numgeometries(g)}, {f:"spatial.geometryn", k, r:spatial.geometryn(g, 2)},
    {f:"spatial.npoints", k, r:spatial.npoints(g)}, {f:"spatial.isempty", k, r:spatial.isempty(g)}, {f:"spatial.xmin", k, r:spatial.xmin(g)},
    {f:"spatial.envelope", k, r:spatial.envelope(g)}, {f:"spatial.expand", k, r:spatial.expand(g, 1)},
    {f:"spatial.distance", k, r:spatial.distance(g, spatial.point(-71.2, 46.8))}, {f:"spatial.asgeojson", k, r:spatial.asgeojson(g)},
    {f:"spatial.astext", k, r:spatial.astext(g)}, {f:"spatial.force2d", k, r:spatial.force2d(g)},
    {f:"spatial.flipcoordinates", k, r:spatial.flipcoordinates(g)}, {f:"spatial.geohash", k, r:spatial.geohash(g)},
    {f:"spatial.reverse_geom", k, r:spatial.reverse_geom(g)}, {f:"spatial.isclosed", k, r:spatial.isclosed(g)},
    {f:"spatial.centroid", k, r:spatial.centroid(g)}, {f:"spatial.x", k, r:spatial.x(g)}, {f:"spatial.bbox", k, r:spatial.bbox(g)},
    {f:"spatial.to_multipolygon", k, r:spatial.to_multipolygon(g)}, {f:"spatial.contains", k, r:spatial.contains(g, spatial.point(0.5, 0.5))},
    {f:"spatial.intersects", k, r:spatial.intersects(spatial.point(0.5, 0.5), g)}, {f:"spatial.covers", k, r:spatial.covers(g, spatial.point(0.5, 0.5))},
    {f:"spatial.within", k, r:spatial.within(spatial.point(0.5, 0.5), g)}, {f:"spatial.asbinary", k, r:spatial.asbinary(g)},
    {f:"spatial.asewkb", k, r:spatial.asewkb(g)}, {f:"spatial.ashexewkb", k, r:spatial.ashexewkb(g)}
  | sort f, k' validation/errors/cases.sup > "${TMPDIR:-/tmp}/errors.$$.sup"
if cmp -s "${TMPDIR:-/tmp}/errors.$$.sup" validation/errors/expected.sup; then
  rm -f "${TMPDIR:-/tmp}/errors.$$.sup"; echo "errors: same results"
else
  diff "${TMPDIR:-/tmp}/errors.$$.sup" validation/errors/expected.sup | head -20; rm -f "${TMPDIR:-/tmp}/errors.$$.sup"; exit 1
fi
