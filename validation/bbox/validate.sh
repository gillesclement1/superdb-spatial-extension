#!/bin/sh
# shellcheck disable=SC2086  # $L is split on purpose
# usage: sh validation/bbox/validate.sh   (exit 1 at the first difference)
# The stored bbox (spatial.addbbox) changes no answer of the predicates that read it: spatial.contains, spatial.within, spatial.covers,
# spatial.coveredby, spatial.intersects, spatial.disjoint and spatial.dwithin give the same values, errors included, with and without
# it, in both forms (typed and GeoJSON); an error is the same error (its "on" is the argument, with its bbox).  Synthetic layers: jittered cells (MultiPolygon, 96 vertices each),
# rectangles with a hole on integer coordinates (points exactly on their edges and vertices), lines, an empty
# polygon, a collection, points; points inside, outside, on the boundaries, near the boxes and far from them.
# Then the box tests themselves on boxes across the antimeridian (west > east, RFC 7946 section 5.2) and near a pole.
set -eu
export LC_ALL=C
cd "$(dirname "$0")/../.."
S=${SUPER:-super}
L="-I validation/import.spq"
T=${KEEP:-$(mktemp -d)}; [ -n "${KEEP:-}" ] || trap 'rm -rf "$T"' EXIT
awk 'function jit(s) { seed = (seed * 16807) % 2147483647; return (seed / 2147483647 - 0.5) * s / 50 }
BEGIN { seed = 42; m = 24; s = 0.05; f = 0
  for (i = 0; i < 4; i++) for (j = 0; j < 4; j++) {
    f++; ax = -71.5 + i * s; ay = 46.5 + j * s; r = ""
    for (k = 0; k < m; k++) r = r sprintf("[%.9f,%.9f],", ax + k * s / m, ay + (k ? jit(s) : 0))
    for (k = 0; k < m; k++) r = r sprintf("[%.9f,%.9f],", ax + s + (k ? jit(s) : 0), ay + k * s / m)
    for (k = 0; k < m; k++) r = r sprintf("[%.9f,%.9f],", ax + s - k * s / m, ay + s + (k ? jit(s) : 0))
    for (k = 0; k < m; k++) r = r sprintf("[%.9f,%.9f],", ax + (k ? jit(s) : 0), ay + s - k * s / m)
    printf "{\"fid\":%d,\"geometry\":{\"type\":\"MultiPolygon\",\"coordinates\":[[[%s[%.9f,%.9f]]]]}}\n", f, r, ax, ay }
  # rectangles with a hole, on integer coordinates
  for (i = 0; i < 3; i++) { f++; x = -75 + 4 * i
    printf "{\"fid\":%d,\"geometry\":{\"type\":\"Polygon\",\"coordinates\":[[[%d,45],[%d,45],[%d,48],[%d,48],[%d,45]],[[%d,46],[%d,47],[%d,47],[%d,46],[%d,46]]]}}\n", f, x, x + 3, x + 3, x, x, x + 1, x + 1, x + 2, x + 2, x + 1 }
  f++; printf "{\"fid\":%d,\"geometry\":{\"type\":\"LineString\",\"coordinates\":[[-72,45],[-71,45.5],[-70,45]]}}\n", f
  f++; printf "{\"fid\":%d,\"geometry\":{\"type\":\"MultiLineString\",\"coordinates\":[[[-75,49],[-74,49]],[[-73,50],[-73,51]]]}}\n", f
  f++; printf "{\"fid\":%d,\"geometry\":{\"type\":\"Polygon\",\"coordinates\":[]}}\n", f
  f++; printf "{\"fid\":%d,\"geometry\":{\"type\":\"GeometryCollection\",\"geometries\":[{\"type\":\"Point\",\"coordinates\":[-71,46]},{\"type\":\"Polygon\",\"coordinates\":[[[-71,46],[-70,46],[-70,47],[-71,46]]]}]}}\n", f
  f++; printf "{\"fid\":%d,\"geometry\":{\"type\":\"Point\",\"coordinates\":[-71.4,46.6]}}\n", f
  f++; printf "{\"fid\":%d,\"geometry\":{\"type\":\"Polygon\",\"coordinates\":[[[179.5,-1],[180,-1],[180,1],[179.5,1],[179.5,-1]]]}}\n", f
  # projected coordinates (metres): the exact test is on the centimetre grid
  f++; printf "{\"fid\":%d,\"geometry\":{\"type\":\"Polygon\",\"coordinates\":[[[400000,5000000],[401000,5000000],[401000,5001000],[400000,5001000],[400000,5000000]]]}}\n", f
}' > "$T/g.json"
awk 'function rnd() { seed = (seed * 16807) % 2147483647; return seed / 2147483647 }
BEGIN { seed = 7; p = 0
  for (k = 0; k < 250; k++) printf "{\"pid\":%d,\"p\":{\"type\":\"Point\",\"coordinates\":[%.9f,%.9f]}}\n", p++, -71.55 + rnd() * 0.3, 46.45 + rnd() * 0.3
  for (k = 0; k < 150; k++) printf "{\"pid\":%d,\"p\":{\"type\":\"Point\",\"coordinates\":[%.9f,%.9f]}}\n", p++, -76 + rnd() * 13, 44 + rnd() * 8
  for (x = -76; x <= -63; x += 0.5) for (y = 44.5; y <= 48.5; y += 0.5) printf "{\"pid\":%d,\"p\":{\"type\":\"Point\",\"coordinates\":[%s,%s]}}\n", p++, x, y
  printf "{\"pid\":%d,\"p\":{\"type\":\"Point\",\"coordinates\":[-71.4,46.6]}}\n", p++
  printf "{\"pid\":%d,\"p\":{\"type\":\"Point\",\"coordinates\":[179.75,0]}}\n", p++
  printf "{\"pid\":%d,\"p\":{\"type\":\"Point\",\"coordinates\":[-179.9,0]}}\n", p++
  printf "{\"pid\":%d,\"p\":{\"type\":\"Point\",\"coordinates\":[180,1]}}\n", p++
  printf "{\"pid\":%d,\"p\":{\"type\":\"Point\",\"coordinates\":[]}}\n", p++
  # within a centimetre of the projected square, outside its raw box: on its boundary once on the centimetre grid
  printf "{\"pid\":%d,\"p\":{\"type\":\"Point\",\"coordinates\":[401000.004,5000500]}}\n", p++
  printf "{\"pid\":%d,\"p\":{\"type\":\"Point\",\"coordinates\":[400500,5001000.004]}}\n", p++
  printf "{\"pid\":%d,\"p\":{\"type\":\"Point\",\"coordinates\":[399999.996,4999999.996]}}\n", p++
  printf "{\"pid\":%d,\"p\":{\"type\":\"Point\",\"coordinates\":[401000.006,5000500]}}\n", p++
  printf "{\"pid\":%d,\"p\":{\"type\":\"Point\",\"coordinates\":[400999.996,5000500]}}\n", p++
  printf "{\"pid\":%d,\"p\":{\"type\":\"Point\",\"coordinates\":[400500,5000500]}}\n", p++
  printf "{\"pid\":%d,\"p\":{\"type\":\"Point\",\"coordinates\":[402000,5000500]}}\n", p++
}' > "$T/p.json"
# the pairs, each predicate, with the geometry as given, typed, and with its bbox in both forms
Q='values {fid, pid, g:geometry, p} | values {fid, pid, g, p, t:spatial.typed(g), q:spatial.typed(p)}
  | values {fid, pid, forms:[[{g, p}, {g:spatial.addbbox(g), p}], [{g:t, p:q}, {g:spatial.addbbox(t), p:q}], [{g:t, p}, {g:spatial.addbbox(t), p}]]}
  | values {fid, pid, r:[unnest forms | unnest this | values
      [spatial.contains(g, p), spatial.within(p, g), spatial.covers(g, p), spatial.coveredby(p, g), spatial.intersects(g, p),
       spatial.intersects(p, g), spatial.disjoint(g, p), spatial.dwithin(g, p, 0.0), spatial.dwithin(p, g, 100.0),
       spatial.dwithin(g, p, 1000), spatial.dwithin(g, p, 50000.0), spatial.dwithin(g, p, 3000000.0), spatial.dwithin(g, p, -1.0),
       spatial.dwithin(g, p, null)]
      -- an error by its message: its "on" is the argument as given, with or without its bbox
      | values [unnest this | values is_error(this) ? concat("error: ", under(this).message) : f"{this}"] | values f"{this}"]}
  | values {fid, pid, ok:r[0] == r[1] and r[2] == r[3] and r[4] == r[5], r}'
"$S" -o "$T/g.bsup" "$T/g.json"; "$S" -o "$T/p.bsup" "$T/p.json"
"$S" $L -s -c "from '$T/g.bsup' | values {k:0, fid, geometry} | join (from '$T/p.bsup' | values {k:0, pid, p}) as {G, P} on G.k = P.k
  | values {fid:G.fid, geometry:G.geometry, pid:P.pid, p:P.p} | $Q" > "$T/r.sup"
n=$(grep -c . "$T/r.sup"); bad=$(grep -c 'ok:false' "$T/r.sup" || true)
pruned=$("$S" $L -f line -c "from '$T/g.bsup' | values {k:0, g:spatial.addbbox(spatial.typed(geometry))} | join (from '$T/p.bsup' | values {k:0, p:spatial.typed(p)}) as {G, P} on G.k = P.k
  | values {g:G.g, p:P.p} | where not is_error(p) and len(p.coordinates) > 0 and spatial._gt_is_area(g) and len(g.coordinates) > 0
  | values {o:spatial._st_bb_out(g, p.coordinates[0], p.coordinates[1]), f:spatial._st_dw_far(g, p, 1000.0)}
  | aggregate out:=count() filter (o), far:=count() filter (f), n:=count()
  | values f'{out} {far} {n}'")
echo "pairs: $n, differences: $bad; point x polygon pairs ruled out by the box: $pruned (outside, farther than 1 km, of)"
[ "$bad" -eq 0 ] || { grep 'ok:false' "$T/r.sup" | head -5; exit 1; }
# the box tests: across the antimeridian, near a pole, grown past 180 degrees
"$S" $L -s -c "values
  {c:1, got:spatial._st_bb_out2([170.0, -10.0, -170.0, 10.0], 175.0, 0.0), want:false},
  {c:2, got:spatial._st_bb_out2([170.0, -10.0, -170.0, 10.0], -175.0, 0.0), want:false},
  {c:3, got:spatial._st_bb_out2([170.0, -10.0, -170.0, 10.0], 0.0, 0.0), want:true},
  {c:4, got:spatial._st_bb_out2([170.0, -10.0, -170.0, 10.0], -170.0, 10.0), want:false},
  {c:5, got:spatial._st_bb_out2([170.0, -10.0, -170.0, 10.0], 180.0, 10.000001), want:true},
  {c:6, got:spatial._st_bb_out2([-1.0, -1.0, 0.0, 1.0, 1.0, 5.0], 1.0, 1.0), want:false},
  {c:7, got:spatial._st_bb_out2([-1.0, -1.0, 0.0, 1.0, 1.0, 5.0], 1.0, 1.5), want:true},
  {c:8, got:spatial._st_bb_far([170.0, -10.0, -170.0, 10.0], -165.0, 0.0, 600000.0), want:false},
  {c:9, got:spatial._st_bb_far([170.0, -10.0, -170.0, 10.0], -165.0, 0.0, 500000.0), want:true},
  {c:10, got:spatial._st_bb_far([175.0, -10.0, 179.0, 10.0], -179.0, 0.0, 250000.0), want:false},
  {c:11, got:spatial._st_bb_far([175.0, -10.0, 179.0, 10.0], -179.0, 0.0, 200000.0), want:true},
  {c:12, got:spatial._st_bb_far([0.0, 89.5, 1.0, 89.9], 180.0, 89.905, 1000.0), want:false},
  {c:17, got:spatial._st_bb_far([0.0, 88.0, 1.0, 88.5], 180.0, 88.0, 1000.0), want:true},
  {c:13, got:spatial._st_bb_far([0.0, 0.0, 1.0, 1.0], 100.0, 0.5, 20000000.0), want:false},
  {c:14, got:spatial._st_bb_far([0.0, 0.0, 1.0, 1.0], 0.5, 1.0 + 1000.0 / 110000.0 + 2e-7 + 1e-9, 1000.0), want:true},
  {c:15, got:spatial._st_bb_far([0.0, 0.0, 1.0, 1.0], 0.5, 1.0089, 1000.0), want:false},
  {c:16, got:spatial._st_bb_far(null, 50.0, 50.0, 1.0), want:false}
  | where got != want" > "$T/u.sup"
[ ! -s "$T/u.sup" ] || { echo "box tests:"; cat "$T/u.sup"; exit 1; }
# the grid: the exact tests round to 1e-7 degree (spatial._geo_int), so a point within half a step outside the raw box is on
# the boundary (west edge x = -73.1234567, point x = -73.12345674: about 3 mm west, rounded onto the edge); the box
# must not rule it out: the same answers with and without it, on each edge, at a corner and across the antimeridian
"$S" $L -s -c "values
  {c:1, g:{type:'Polygon',coordinates:[[[-73.1234567,45.0],[-73.0,45.0],[-73.0,45.5],[-73.1234567,45.5],[-73.1234567,45.0]]]}, x:-73.12345674, y:45.2},
  {c:2, g:{type:'Polygon',coordinates:[[[-73.1234567,45.0],[-73.0,45.0],[-73.0,45.5],[-73.1234567,45.5],[-73.1234567,45.0]]]}, x:-72.99999996, y:45.2},
  {c:3, g:{type:'Polygon',coordinates:[[[-73.1234567,45.0],[-73.0,45.0],[-73.0,45.5],[-73.1234567,45.5],[-73.1234567,45.0]]]}, x:-73.05, y:44.99999996},
  {c:4, g:{type:'Polygon',coordinates:[[[-73.1234567,45.0],[-73.0,45.0],[-73.0,45.5],[-73.1234567,45.5],[-73.1234567,45.0]]]}, x:-73.05, y:45.50000004},
  {c:5, g:{type:'Polygon',coordinates:[[[-73.1234567,45.0],[-73.0,45.0],[-73.0,45.5],[-73.1234567,45.5],[-73.1234567,45.0]]]}, x:-73.12345674, y:44.99999996},
  {c:6, g:{type:'Polygon',coordinates:[[[-73.1234567,45.0],[-73.0,45.0],[-73.0,45.5],[-73.1234567,45.5],[-73.1234567,45.0]]]}, x:-73.12345676, y:45.2},
  {c:7, g:{type:'Polygon',coordinates:[[[179.5,-1.0],[180.0,-1.0],[180.0,1.0],[179.5,1.0],[179.5,-1.0]]]}, x:180.00000004, y:0.0},
  {c:8, g:{type:'Polygon',coordinates:[[[179.5,-1.0],[180.0,-1.0],[180.0,1.0],[179.5,1.0],[179.5,-1.0]]]}, x:179.49999996, y:0.0}
  | values {c, g, b:spatial.addbbox(spatial.typed(g)), t:spatial.typed(g), p:spatial._gt_point(x, y)}
  | values {c, r:[unnest [[t, p], [b, p]] | values f'{[spatial.intersects(this[0], this[1]), spatial.covers(this[0], this[1]),
      spatial.contains(this[0], this[1]), spatial.coveredby(this[1], this[0]), spatial.disjoint(this[0], this[1]),
      spatial.dwithin(this[0], this[1], 0.0), spatial.dwithin(this[1], this[0], 0.001)]}']}
  | where r[0] != r[1]" > "$T/grid.sup"
[ ! -s "$T/grid.sup" ] || { echo "grid:"; cat "$T/grid.sup"; exit 1; }
# the margins: the distance (spatial.distance, as spatial.dwithin computes it) from a point to the box is never d or less when
# the test rules the point out (boxes of 0.1 to 5 degrees, latitudes 0 to 85, distances 100 m to 500 km)
"$S" $L -s -c "values {s:0.1}, {s:1.0}, {s:5.0} | unnest y:=[0.0, 30.0, 45.0, 60.0, 75.0, 85.0] with s
  | unnest d:=[100.0, 10000.0, 500000.0] with s, y
  | unnest a:=range(72) with s, y, d
  | values {s, y, d, b:[-71.0, y, -71.0 + s, y + s], x:-71.0 + s / 2.0 + cos(a * 5.0 * pi() / 180.0) * (s / 2.0 + d / 50000.0),
            py:y + s / 2.0 + sin(a * 5.0 * pi() / 180.0) * (s / 2.0 + d / 70000.0)}
  | where py < 89.0 and py > -89.0 and spatial._st_bb_far(b, x, py, d)
  | values {s, y, d, x, py, m:spatial.distance(spatial.makeenvelope(b[0], b[1], b[2], b[3]), spatial._gt_point(x, py))}
  | where m <= d" > "$T/m.sup"
[ ! -s "$T/m.sup" ] || { echo "margins:"; head -5 "$T/m.sup"; exit 1; }
echo ok
