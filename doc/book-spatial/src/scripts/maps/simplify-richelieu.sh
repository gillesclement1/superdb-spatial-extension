#!/bin/sh
# usage: sh simplify-richelieu.sh DATA OUTPUT.svg
# The map of geo_simplify and spatial.hausdorffdistance: the 73 municipalities of the lower Richelieu valley simplified
# at 100 m and at 500 m, two ways: polygon by polygon (naive), and by the recipe of geo_simplify, which simplifies
# each shared boundary once.
#   DATA  the repository's data/ (sda/richelieu.jsonl)
# Both ways run the same steps of the page geo_simplify (spatial.dp_vertices to spatial.dp_rebuild, tolerance in metres);
# the naive way moves the grid coordinates (X, NX) of each polygon apart before spatial.dp_degrees, so that no vertex is
# shared and every ring is simplified on its own, as ST_Simplify does.  For each result:
#   - the vertices (spatial.npoints) and the largest Hausdorff distance between a municipality and its simplified
#     outline, in metres (spatial.hausdorffdistance in Québec Lambert, EPSG:32198);
#   - the broken segments: the simplified segments that run along a boundary shared in the input (the input edge
#     that leaves their first vertex belongs to two municipalities) and that the neighbour does not have; each
#     opens a gap or an overlap;
#   - the area of the overlaps, from spatial.intersection_area on the result against itself (pairs of different
#     municipalities);
#   - the repair checks of geo_simplify (spatial.dp_conflicts, spatial.dp_swallow), for the recipe; the recipe also runs at
#     1 m, where nearly nothing is simplified, to count the crossings already in the input (its neighbours overlap
#     where the source generalised them separately).
# The summary goes to stderr; the map shows the input and both results at 500 m.
set -eu
[ $# -eq 2 ] || { echo "usage: simplify-richelieu.sh DATA OUTPUT.svg" >&2; exit 2; }
GEO_LIB=${GEO_LIB:-$(cd "$(dirname "$0")/../../lib" && pwd)}
. "$(dirname "$0")/../geo-lib.sh"
geo_work
geo_libs st-extra geo-simplify geo-area geo-compare
I="$I -I $H/card.spq"
D=$1 OUT=$2
OFFS="[$(seq -s, -f %.0f 0 4095 | sed 's/,$//')]"

run -o "$T/in.bsup" -c "values {fid, geometry:geometry.type == 'Polygon' ? {type:'MultiPolygon', coordinates:[geometry.coordinates]} : geometry}" \
  "$D/sda/richelieu.jsonl"
# the edges of the input shared by two municipalities, {X, Y, NX, NY} in both directions
run -o "$T/v.bsup" -c "values {fid, geometry} | spatial.dp_vertices" "$T/in.bsup"
run -o "$T/shared.bsup" -c "
  values {fid, a:{X, Y, NX, NY}}
  | values {fid, k:a.X < a.NX or (a.X == a.NX and a.Y < a.NY) ? a : {X:a.NX, Y:a.NY, NX:a.X, NY:a.Y}}
  | distinct this | aggregate n:=count() by k | where n > 1
  | unnest [k, {X:k.NX, Y:k.NY, NX:k.X, NY:k.Y}]" "$T/v.bsup"

# overlaps IN W: the overlaps of the polygons of IN against each other, {a, b, m2} for a != b, to W/ia.bsup
overlaps() {
  L=$2/olake
  "$S" db init -q "$L"
  for t in "eid geo_aedges" "key geo_acells" "key geo_bands" "fid geo_boxes" "a geo_across" "fid a" "fid b"; do
    "$S" db -attach "$L" create -q -orderby $t
  done
  "$S" db -attach "$L" load -q -use a "$1"
  "$S" db -attach "$L" load -q -use b "$1"
  for l in a b; do
    # shellcheck disable=SC2086
    "$S" db -attach "$L" $I -o /dev/null -c "from $l | values {layer:'$l', fid, geometry} | spatial.prepare_area"
  done
  # shellcheck disable=SC2086
  "$S" db -attach "$L" $I -o /dev/null -c "spatial.crossings 'a', 'b' | load geo_across"
  # shellcheck disable=SC2086
  "$S" db -attach "$L" $I -o "$2/ia.bsup" -c "spatial.intersection_area 'a', 'b' | where a != b"
}
# simplify MODE TOL: MODE naive or recipe, TOL in metres; leaves $T/MODE-TOL/out.bsup and stats.bsup
simplify() {
  W=$T/$1-$2
  L=$W/lake
  mkdir -p "$W"
  "$S" db init -q "$L"
  for t in "fid geo_dp_v" "fid geo_dp_deg" "fid geo_dp_ch" "c geo_dp_keep" "fid geo_dp_pts" "c geo_dp_drop" \
           "c geo_dp_lp" "key geo_dp_cel" "c st0"; do
    "$S" db -attach "$L" create -q -orderby $t
  done
  case $1 in
    naive) run -o "$W/v.bsup" -c "values {...this, X:X + fid * 1099511627776, NX:NX + fid * 1099511627776}" "$T/v.bsup" ;;
    *) cp "$T/v.bsup" "$W/v.bsup" ;;
  esac
  "$S" db -attach "$L" load -q -use geo_dp_v "$W/v.bsup"
  # shellcheck disable=SC2086
  "$S" db -attach "$L" $I -o /dev/null -c "from geo_dp_v | spatial.dp_degrees | load geo_dp_deg"
  # shellcheck disable=SC2086
  "$S" db -attach "$L" $I -o /dev/null -c "
    fork (from geo_dp_v | where not is_error(this)) (from geo_dp_deg)
    | join as {V, D} on V.X = D.X and V.Y = D.Y
    | values {...V, node:D.deg != 2}
    | spatial.dp_chains | count {...this, c} | values {c, fr, ch} | load geo_dp_ch"
  # shellcheck disable=SC2086
  "$S" db -attach "$L" $I -o /dev/null -c "from geo_dp_ch | values {c, fr, coordinates:[unnest ch | values [x, y]]} | spatial.dp_start | load st0"
  r=0
  while :; do
    n=$((r + 1))
    "$S" db -attach "$L" create -q -orderby c st$n
    # shellcheck disable=SC2086
    "$S" db -attach "$L" $I -o /dev/null -c "from st$r | where not keep and not drop | spatial.dp_round $2.0, true | load st$n" 2> /dev/null || break
    r=$n
    [ $r -lt 60 ] || { echo "simplify-richelieu.sh: no end to the rounds" >&2; exit 1; }
  done
  "$S" db -attach "$L" -o /dev/null -c "fork $(for i in $(seq 0 $r); do printf '(from st%d | where keep) ' "$i"; done) | values {c, k} | load geo_dp_keep"
  "$S" db -attach "$L" -o /dev/null -c "fork $(for i in $(seq 1 $r); do printf '(from st%d | where drop) ' "$i"; done)
    | values {c, s, e, k, u, v, su, sv, eu, ev} | load geo_dp_drop"
  # shellcheck disable=SC2086
  "$S" db -attach "$L" $I -o /dev/null -c "spatial.dp_kept_points | load geo_dp_pts"
  # shellcheck disable=SC2086
  "$S" db -attach "$L" $I -o "$W/out.bsup" -c "spatial.dp_rebuild | values {fid, geometry:spatial.untyped(geometry)}"
  # the repair checks (on the moved grid for the naive way: they then see each polygon alone)
  # shellcheck disable=SC2086
  "$S" db -attach "$L" $I -o /dev/null -c "spatial.dp_segments | spatial.dp_cells $OFFS | load geo_dp_cel"
  # shellcheck disable=SC2086
  "$S" db -attach "$L" $I -o /dev/null -c "spatial.dp_loops | load geo_dp_lp"
  # shellcheck disable=SC2086
  cr=$("$S" db -attach "$L" $I -f line -c 'spatial.dp_conflicts | aggregate n:=count() | values n')
  # shellcheck disable=SC2086
  sw=$("$S" db -attach "$L" $I -f line -c "spatial.dp_swallow $OFFS | aggregate n:=count() | values n")
  overlaps "$W/out.bsup" "$W"
  # the segments of the result {fid, X, Y, NX, NY} on the 1e-7 grid, broken when shared in the input and not by the neighbour
  run -o "$W/seg.bsup" -c "values {fid, geometry} | spatial.dp_vertices | values {fid, X, Y, NX, NY, x, y, nx:NX / 1e7, ny:NY / 1e7}" "$W/out.bsup"
  run -o "$W/broken.bsup" -c "
    fn norm(a): ( a.X < a.NX or (a.X == a.NX and a.Y < a.NY) ? {X:a.X, Y:a.Y, NX:a.NX, NY:a.NY} : {X:a.NX, Y:a.NY, NX:a.X, NY:a.Y} )
    from '$W/seg.bsup' | values {...this, side:'s'}
    | join (from '$T/v.bsup' | values {fid, X, Y, NX, NY}) as {s, o} on s.fid == o.fid and s.X == o.X and s.Y == o.Y
    | values {s, oe:{X:o.X, Y:o.Y, NX:o.NX, NY:o.NY}}
    | values {...this, side:'e'}
    | join (from '$T/shared.bsup') as {e, h} on e.oe.X == h.X and e.oe.Y == h.Y and e.oe.NX == h.NX and e.oe.NY == h.NY
    | values {s:e.s, key:norm(e.s)}
    | values {...this, side:'k'}
    | join (from '$W/seg.bsup' | values {fid, key:norm(this)} | distinct this | aggregate n:=count() by key) as {k, c} on k.key == c.key
    | where c.n < 2
    | values {fid:k.s.fid, geometry:{type:'LineString', coordinates:[[k.s.x, k.s.y], [k.s.nx, k.s.ny]]}}"
  run -o "$W/stats.bsup" -c "
    fork
      ( from '$W/out.bsup' | values {...this, side:'o'} | join (from '$T/in.bsup') as {o, i} on o.fid == i.fid
        | aggregate n:=sum(spatial.npoints(o.geometry)),
                    h:=max(spatial.hausdorffdistance(spatial.transform(i.geometry, 4326, 32198), spatial.transform(o.geometry, 4326, 32198)))
        | values {k:1, n, h} )
      ( from '$W/broken.bsup' | aggregate b:=count() | values {k:1, b} )
      ( from '$W/ia.bsup' | aggregate m2:=sum(m2) | values {k:1, m2:m2 / 2.0} )
    | aggregate n:=max(n), h:=max(h), b:=max(b), m2:=max(m2) by k
    | values {mode:'$1', tol:$2, n, h, b:coalesce(b, 0), m2:coalesce(m2, 0.0), crossings:coalesce(${cr:-0}, 0), swallowed:coalesce(${sw:-0}, 0)}"
  run -s -c "values {mode, tol, vertices:n, worst_m:round(h), broken:b, overlaps_ha:round(m2 / 1000.0) / 10, crossings, swallowed}" "$W/stats.bsup" >&2
}
mkdir -p "$T/input"
overlaps "$T/in.bsup" "$T/input"
run -o "$T/input/stats.bsup" -c "
  fork
    ( from '$T/in.bsup' | aggregate n:=sum(spatial.npoints(geometry)), p:=count() | values {k:1, n, p} )
    ( from '$T/input/ia.bsup' | aggregate m2:=sum(m2), q:=sum(a < b and m2 > 1.0 ? 1 : 0) | values {k:1, m2:m2 / 2.0, q} )
  | aggregate n:=max(n), p:=max(p), m2:=max(m2), q:=max(q) by k
  | values {mode:'input', tol:0, n, p, m2, pairs:q}"
run -s -c "values {mode, polygons:p, vertices:n, overlaps_ha:round(m2 / 1000.0) / 10, overlapping_pairs:pairs}" "$T/input/stats.bsup" >&2
# the recipe at 1 m first: nearly nothing simplified, so its crossings are those of the input itself
simplify recipe 1
for m in naive recipe; do
  for t in 100 500; do simplify $m $t; done
done

# the map: the input, then both ways at 500 m, side by side; the broken segments in red; the table under them
run -f line -o "$OUT" -c "
  const BOX = [-73.45, 45.38, -72.95, 46.07]
  fn f(i): ( cs_frame(BOX, 232.0, 16.0 + 248.0 * i, 80.0) )
  fn bottom(): ( f(0).top + f(0).h )
  fn panel(i, d, id): ( concat(cs_open(f(i), id), cs_path('land', '', join(d, ' ')), cs_path('lim', '', join(d, ' '))) )
  fn thou(x): ( x < 1000.0 ? f'{round(x)::int64}' : concat(thou(floor(x / 1000.0)), ',', f'{1000 + round(x)::int64 % 1000}'[1:]) )
  fn km2(x): ( concat(f'{round(x / 1e4)::int64 / 100}', '.', f'{100 + round(x / 1e4)::int64 % 100}'[1:]) )
  fn row(y, cells): ( concat(cs_text(16.0, y, '', cells[0]), cs_text(250.0, y, 'num', cells[1]), cs_text(345.0, y, 'num', cells[2]),
                             cs_text(470.0, y, 'num', cells[3]), cs_text(590.0, y, 'num', cells[4])) )
  fork
    ( from '$T/in.bsup' | aggregate d:=collect(cs_d(geometry)) | values {o:1, s:concat(panel(0, d, 'p0'), cs_close(f(0)))} )
    ( from '$T/naive-500/out.bsup' | aggregate d:=collect(cs_d(geometry)) | values {o:2, s:panel(1, d, 'p1')} )
    ( fork (from '$T/naive-500/broken.bsup' | values cs_d(geometry)) (values '') | aggregate d:=collect(this)
      | values {o:3, s:concat(cs_path('brk', '', join(d, ' ')), cs_close(f(1)))} )
    ( from '$T/recipe-500/out.bsup' | aggregate d:=collect(cs_d(geometry)) | values {o:4, s:panel(2, d, 'p2')} )
    ( fork (from '$T/recipe-500/broken.bsup' | values cs_d(geometry)) (values '') | aggregate d:=collect(this)
      | values {o:5, s:concat(cs_path('brk', '', join(d, ' ')), cs_close(f(2)))} )
    ( fork (from '$T/input/stats.bsup') (from '$T/naive-100/stats.bsup') (from '$T/naive-500/stats.bsup')
           (from '$T/recipe-100/stats.bsup') (from '$T/recipe-500/stats.bsup')
      | aggregate i:=any(mode == 'input' ? this : null), n1:=any(mode == 'naive' and tol == 100 ? this : null),
                  n5:=any(mode == 'naive' and tol == 500 ? this : null), r1:=any(mode == 'recipe' and tol == 100 ? this : null),
                  r5:=any(mode == 'recipe' and tol == 500 ? this : null)
      | values {o:6, s:concat(
          cs_text(16.0, 72.0, 'h', f'The input: {i.p} municipalities'),
          cs_text(264.0, 72.0, 'h', 'Polygon by polygon, 500 m'),
          cs_text(512.0, 72.0, 'h', 'geo_simplify, 500 m'),
          cs_key(16.0, bottom() + 26.0, 'brk', '', 'A broken segment: it ran along a boundary shared by two municipalities, and the neighbour no longer has it'),
          row(bottom() + 54.0, ['', 'vertices', 'worst distance', 'broken segments', 'overlaps']),
          row(bottom() + 70.0, ['Input', thou(i.n), '', '', f'{km2(i.m2)} km²']),
          row(bottom() + 86.0, ['Polygon by polygon, 100 m', thou(n1.n), f'{round(n1.h)::int64} m', thou(n1.b), f'{km2(n1.m2)} km²']),
          row(bottom() + 102.0, ['Polygon by polygon, 500 m', thou(n5.n), f'{round(n5.h)::int64} m', thou(n5.b), f'{km2(n5.m2)} km²']),
          row(bottom() + 118.0, ['geo_simplify, 100 m', thou(r1.n), f'{round(r1.h)::int64} m', thou(r1.b), f'{km2(r1.m2)} km²']),
          row(bottom() + 134.0, ['geo_simplify, 500 m', thou(r5.n), f'{round(r5.h)::int64} m', thou(r5.b), f'{km2(r5.m2)} km²']),
          cs_text(16.0, bottom() + 160.0, 'f', 'Worst distance: the largest Hausdorff distance between a municipality and its simplified outline (spatial.hausdorffdistance, Québec Lambert).'),
          cs_text(16.0, bottom() + 173.0, 'f', f'Overlaps: area covered by two municipalities (spatial.intersection_area). The input already overlaps, in {i.pairs} pairs, where its source generalised'),
          cs_text(16.0, bottom() + 186.0, 'f', 'neighbours separately; geo_simplify keeps every boundary that the input shares, and simplifies the others as they are.'),
          cs_foot(16.0, bottom() + 210.0, [
            'Boundaries: Découpages administratifs (SDA), MRNF (Government of Québec), via Données Québec, CC BY 4.0. Accessed 2026-12-25.']),
          '</svg>')} )
  | aggregate s:=collect(this) | values concat(
      cs_head(760, round(bottom() + 230.0)::int64,
              'Simplify without breaking shared boundaries',
              'The municipalities of the lower Richelieu valley, simplified polygon by polygon and by geo_simplify (Douglas-Peucker)',
              '.water{fill:#ecebe6}.h{font-size:11.5px;font-weight:600}.num{font-variant-numeric:tabular-nums}.brk{fill:none;stroke:#e03131;stroke-width:1.6;vector-effect:non-scaling-stroke}.key.brk{fill:#e03131;stroke:none}',
              '.water{fill:#222220}.brk{stroke:#ff6b6b}.key.brk{fill:#ff6b6b}'),
      join([unnest s | sort o | values s], ''))"
