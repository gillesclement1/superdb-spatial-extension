#!/bin/sh
# shellcheck disable=SC2086  # $L is split on purpose (super -I options)
# usage: sh validation/errors/validate.sh   (exit 1 on a difference; a few seconds)
# Needs: super on the PATH or $SUPER.
# The st_* functions and geo_bbox on values they do not take: a GeometryCollection, an empty geometry, an unknown
# type, null, a value that is not a geometry, coordinates that are not numbers (or not at the depth of the type), a
# bbox that is not numbers.  Each gives the right value (collections, where the function supports
# them) or an explicit error, never a silent 0 or null; the result must equal validation/errors/expected.sup.
set -eu
cd "$(dirname "$0")/../.."
S=${SUPER:-super}
L="-I lib/geo-types.spq -I lib/geo.spq -I lib/geo-rel.spq -I lib/st.spq -I lib/st-extra.spq -I lib/geo-formats.spq"
$S $L -s -c '
  values
    {f:"st_area", k, r:st_area(g)}, {f:"st_length", k, r:st_length(g)}, {f:"st_perimeter", k, r:st_perimeter(g)},
    {f:"st_numgeometries", k, r:st_numgeometries(g)}, {f:"st_geometryn", k, r:st_geometryn(g, 2)},
    {f:"st_npoints", k, r:st_npoints(g)}, {f:"st_isempty", k, r:st_isempty(g)}, {f:"st_xmin", k, r:st_xmin(g)},
    {f:"st_envelope", k, r:st_envelope(g)}, {f:"st_expand", k, r:st_expand(g, 1)},
    {f:"st_distance", k, r:st_distance(g, st_point(-71.2, 46.8))}, {f:"st_asgeojson", k, r:st_asgeojson(g)},
    {f:"st_astext", k, r:st_astext(g)}, {f:"st_force2d", k, r:st_force2d(g)},
    {f:"st_flipcoordinates", k, r:st_flipcoordinates(g)}, {f:"st_geohash", k, r:st_geohash(g)},
    {f:"st_reverse", k, r:st_reverse(g)}, {f:"st_isclosed", k, r:st_isclosed(g)},
    {f:"st_centroid", k, r:st_centroid(g)}, {f:"st_x", k, r:st_x(g)}, {f:"geo_bbox", k, r:geo_bbox(g)},
    {f:"geo_to_multipolygon", k, r:geo_to_multipolygon(g)}, {f:"st_contains", k, r:st_contains(g, st_point(0.5, 0.5))},
    {f:"st_intersects", k, r:st_intersects(st_point(0.5, 0.5), g)}, {f:"st_covers", k, r:st_covers(g, st_point(0.5, 0.5))},
    {f:"st_within", k, r:st_within(st_point(0.5, 0.5), g)}, {f:"st_asbinary", k, r:st_asbinary(g)},
    {f:"st_asewkb", k, r:st_asewkb(g)}, {f:"st_ashexewkb", k, r:st_ashexewkb(g)}
  | sort f, k' validation/errors/cases.sup > "${TMPDIR:-/tmp}/errors.$$.sup"
if cmp -s "${TMPDIR:-/tmp}/errors.$$.sup" validation/errors/expected.sup; then
  rm -f "${TMPDIR:-/tmp}/errors.$$.sup"; echo "errors: same results"
else
  diff "${TMPDIR:-/tmp}/errors.$$.sup" validation/errors/expected.sup | head -20; rm -f "${TMPDIR:-/tmp}/errors.$$.sup"; exit 1
fi
