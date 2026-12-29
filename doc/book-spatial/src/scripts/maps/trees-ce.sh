#!/bin/sh
# usage: sh trees-ce.sh DATA OUTPUT.svg
# The map of spatial.clark_evans and spatial.kest: the public trees of a square of 1 km in the Plateau-Mont-Royal
# (Montréal), and L(r) - r, the departure of Ripley's L from a random pattern, for r up to 150 m.
#   DATA  the repository's data/ (montreal/trees-plateau.jsonl)
# The square is {xmin:-396900, ymin:183600, xmax:-395900, ymax:184600} in Québec Lambert (EPSG:32198), inside the
# borough, whose inventory includes the trees of streets and parks.  Clark-Evans: each tree's distance to its
# nearest tree (spatial.knn_others), area 1 km², Donnelly's correction with the perimeter of 4 km; K: Ripley's
# isotropic correction.  The summary goes to stderr.
set -eu
[ $# -eq 2 ] || { echo "usage: trees-ce.sh DATA OUTPUT.svg" >&2; exit 2; }
GEO_LIB=${GEO_LIB:-$(cd "$(dirname "$0")/../../lib" && pwd)}
. "$(dirname "$0")/map-lib.sh"
geo_work
geo_libs geo-points geo-pattern st-extra
I="$I -I $H/card.spq"
D=$1 OUT=$2
SQ="{xmin:-396900.0, ymin:183600.0, xmax:-395900.0, ymax:184600.0}"

# 1. Clark-Evans
map_lake
for t in "key geo_knn_points" "key geo_knn_counts" "tid trees"; do "$S" db -attach "$L" create -q -orderby $t; done
run -o "$T/trees.bsup" -c "values {tid:f'{lon} {lat}', lon, lat}" "$D/montreal/trees-plateau.jsonl"
"$S" db -attach "$L" load -q -use trees "$T/trees.bsup"
rundb -o /dev/null -c "from trees | values {layer:'trees', tid, lon, lat} | spatial.prepare_knn"
rundb -o "$T/ce.bsup" -c "from trees | values {pid:tid, lon, lat} | spatial.knn_others 'trees', 1 | values {d}
  | spatial.clark_evans 1.0e6, 4000.0"
run -s -c "values {n, d_obs, d_exp, r, z, r_donnelly, p_donnelly}" "$T/ce.bsup" >&2
# 2. L(r) - r, every 2.5 m up to 150 m
run -o "$T/l.bsup" -c "values {lon, lat} | spatial.kest 32198, $SQ, 150.0, 60 | values {r, dl:l_iso - r}" \
  "$D/montreal/trees-plateau.jsonl"
run -s -c "where r > 0.0 | sort dl | head 1 | values {r_min:r, dl_min:dl}" "$T/l.bsup" >&2
run -s -c "sort -r dl | head 1 | values {r_max:r, dl_max:dl}" "$T/l.bsup" >&2

# 3. the card: the map on the left, the curve on the right
run -f line -o "$OUT" -c "
  fn frame(): ( cs_frame_e($SQ, 400.0, 16.0, 58.0) )
  -- the chart: r from 0 to 150 m on 260 pixels from x 466, L - r from -10 to 20 m on 240 pixels from y 110
  fn cx(r): ( 466.0 + r * 260.0 / 150.0 )
  fn cy(v): ( 350.0 - (v + 10.0) * 240.0 / 30.0 )
  fn th(n): ( n < 1000 ? f'{n}' : concat(f'{n / 1000}', ' ', f'{1000 + n % 1000}'[1:]) )
  fork
    ( values {o:1, s:concat(cs_open(frame(), 'mt'), cs_path('land', '', concat('M ', f'{-396900} {-184600}', ' h 1000 v 1000 h -1000 z')))} )
    ( from '$D/montreal/trees-plateau.jsonl' | values cs_px(frame(), lon, lat)
      | values f'M{round(this[0] * 10.0) / 10.0} {round(this[1] * 10.0) / 10.0}h0'
      | aggregate d:=collect(this)
      | values {o:2, s:concat(cs_close(frame()), '<path class=\"tree\" d=\"', join(d, ''), '\"/>',
                              cs_scale(frame(), 26.0, frame().top + frame().h - 12.0, 200.0, '200 m'))} )
    ( values {o:3, s:concat(
        join([unnest [-10.0, -5.0, 0.0, 5.0, 10.0, 15.0, 20.0]
              | values concat('<path class=\"', this == 0.0 ? 'zero' : 'grid', '\" d=\"M ', cs_n(cx(0.0)), ' ', cs_n(cy(this)),
                              ' H ', cs_n(cx(150.0)), '\"/>', cs_text(cx(0.0) - 6.0, cy(this) + 4.0, 'f r', f'{this::int64}'))], ''),
        join([unnest [0.0, 50.0, 100.0, 150.0]
              | values concat('<path class=\"grid\" d=\"M ', cs_n(cx(this)), ' ', cs_n(cy(-10.0)), ' V ', cs_n(cy(20.0)), '\"/>',
                              cs_text(cx(this) - (this == 0.0 ? 3.0 : this == 150.0 ? 9.0 : 6.0), cy(-10.0) + 16.0, 'f', f'{this::int64}'))], ''),
        cs_text(cx(0.0), 76.0, 'b', 'L(r) − r, in metres'),
        cs_text(cx(0.0), 90.0, 'f', 'above 0: more trees within r than at random'),
        cs_text(cx(150.0), cy(-10.0) + 30.0, 'f r', 'distance r (m)'),
        cs_text(cx(100.0), cy(0.0) + 14.0, 'f', 'random (Poisson)'))} )
    ( from '$T/l.bsup' | sort r | values f'{cs_n(cx(r))} {cs_n(cy(dl))}' | aggregate p:=collect(this)
      | values {o:4, s:concat('<path class=\"curve\" d=\"M ', join(p, ' L '), '\"/>')} )
    ( from '$T/ce.bsup'
      | values {o:5, s:concat(
          cs_text(cx(0.0), cy(-10.0) + 58.0, 'b', f'Clark-Evans R = {round(r_donnelly * 100.0) / 100.0} (Donnelly), p < 0.001'),
          cs_text(cx(0.0), cy(-10.0) + 74.0, 'f', f'mean distance to the nearest tree {round(d_obs * 10.0) / 10.0} m,'),
          cs_text(cx(0.0), cy(-10.0) + 88.0, 'f', f'{round((d_exp + (0.0514 + 0.0412 / sqrt(n::float64)) * 4000.0 / n::float64) * 10.0) / 10.0} m expected at random'),
          cs_text(16.0, frame().top + frame().h + 24.0, '',
            f'{th(n)} public trees, streets and parks, in a square of 1 km² of the Plateau-Mont-Royal.'),
          cs_foot(16.0, frame().top + frame().h + 46.0, [
            'Contains data from Ville de Montréal, \"Arbres publics sur le territoire de la Ville\", Données ouvertes de la Ville de Montréal,',
            'CC BY 4.0. Subset and attributes removed by the authors. Not endorsed by the Ville de Montréal. Accessed 2026-12-25.']),
          '</svg>')} )
  | aggregate s:=collect(this) | values concat(
      cs_head(760, round(frame().top + frame().h + 76.0)::int64,
              'Public trees of the Plateau-Mont-Royal: grouped, and at what scale',
              'Clark-Evans ratio (spatial.clark_evans) and Ripley\'s L function (spatial.kest) on 1 km²',
              '.tree{fill:none;stroke:#2f7d32;stroke-width:2.2;stroke-linecap:round}.grid{stroke:#e3e3e3;stroke-width:1}.zero{stroke:#8c8c8c;stroke-width:1;stroke-dasharray:4 3}.curve{fill:none;stroke:#2f7d32;stroke-width:2}.b{font-weight:600}.r{text-anchor:end}',
              '.tree,.curve{stroke:#7cc47f}.grid{stroke:#333333}.zero{stroke:#8c8c8c}'),
      join([unnest s | sort o | values s], ''))"
