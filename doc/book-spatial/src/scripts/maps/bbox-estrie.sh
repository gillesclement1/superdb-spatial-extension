#!/bin/sh
# usage: sh bbox-estrie.sh DATA OUTPUT.svg
# The map of st_envelope, st_xmin to st_ymax and of the exact test of two polygons (geo_de9im, geo9_intersects): which municipalities of Estrie meet a disc of 15 km
# around the centre of Sherbrooke?  The boxes filter first (four comparisons), the exact test then refines.
#   DATA  the repository's data/ (sda/estrie.jsonl)
# The window is the ring of 72 points at 15 km from 71.89 W, 45.40 N (st_project, every 5 degrees of azimuth).  A
# municipality is rejected when its box (st_xmin, st_ymin, st_xmax, st_ymax) misses the window's box, a candidate
# when the boxes meet, an answer when the candidate also meets the window: st_intersects takes a point and a polygon
# only, so the exact test of two polygons is the DE-9IM matrix of the pair (geo_prepare_area, geo9_contacts,
# geo_de9im, as on the page geo9_* predicates) read by geo9_intersects.  The summary goes to stderr: the count of
# each class.
set -eu
[ $# -eq 2 ] || { echo "usage: bbox-estrie.sh DATA OUTPUT.svg" >&2; exit 2; }
GEO_LIB=${GEO_LIB:-$(cd "$(dirname "$0")/../../lib" && pwd)}
. "$(dirname "$0")/../geo-lib.sh"
geo_work
geo_libs st-extra geo-area geo-de9im
I="$I -I $H/card.spq"
D=$1 OUT=$2

# 1. the window, then the class of each municipality: 0 rejected by the boxes, 1 candidate only, 2 answer
run -o "$T/window.bsup" -c "
  values {ring:[unnest _st_range(73) | values st_project(st_point(-71.89, 45.40), 15000.0, (this % 72) * 5.0 * pi() / 180.0).coordinates]}
  | values {g:{type:'Polygon', coordinates:[ring]}}
  | values {g, box:st_envelope(g)}"
# the exact test: both layers as MultiPolygons, prepared, then the matrix of every pair whose boxes meet
MP="values {fid, geometry:geometry.type == 'Polygon' ? {type:'MultiPolygon', coordinates:[geometry.coordinates]} : geometry}"
run -o "$T/mun.bsup" -c "$MP" "$D/sda/estrie.jsonl"
run -o "$T/win.bsup" -c "values {fid:1, geometry:g} | $MP" "$T/window.bsup"
L=$T/lake
"$S" db init -q "$L"
for t in "eid geo_aedges" "key geo_acells" "key geo_bands" "fid geo_boxes" "a geo9_contacts" "fid mun" "fid win"; do
  "$S" db -attach "$L" create -q -orderby $t
done
"$S" db -attach "$L" load -q -use mun "$T/mun.bsup"
"$S" db -attach "$L" load -q -use win "$T/win.bsup"
for l in mun win; do
  # shellcheck disable=SC2086
  "$S" db -attach "$L" $I -o /dev/null -c "from $l | values {layer:'$l', fid, geometry} | geo_prepare_area"
done
# shellcheck disable=SC2086
"$S" db -attach "$L" $I -o /dev/null -c "geo9_contacts 'mun', 'win' | load geo9_contacts"
# shellcheck disable=SC2086
"$S" db -attach "$L" $I -o "$T/im.bsup" -c "geo_de9im 'mun', 'win'"
run -o "$T/class.bsup" -c "
  from '$D/sda/estrie.jsonl' | values {...this, side:'m'}
  | join (from '$T/window.bsup') as {m, w} on true
  | values {fid:m.fid, geometry:m.geometry, box:st_envelope(m.geometry),
            hit:st_xmin(m.geometry) <= st_xmax(w.g) and st_xmax(m.geometry) >= st_xmin(w.g)
                and st_ymin(m.geometry) <= st_ymax(w.g) and st_ymax(m.geometry) >= st_ymin(w.g)}
  | values {...this, side:'c'}
  | left join (from '$T/im.bsup') as {c, i} on c.fid == i.a
  | values {fid:c.fid, geometry:c.geometry, box:c.box, k:not c.hit ? 0 : (i.im is not null and geo9_intersects(i.im)) ? 2 : 1}"
run -s -c "aggregate n:=count() by k | sort k" "$T/class.bsup" >&2

# 2. the map: the municipalities by class, their boxes, the window and its box; the legend on the right
run -f line -o "$OUT" -c "
  fn frame(): ( cs_frame([-72.5, 45.08, -71.28, 45.76], 470.0, 16.0, 58.0) )
  fork
    ( from '$T/class.bsup' | aggregate d0:=collect(k == 0 ? cs_d(geometry) : ''), d1:=collect(k == 1 ? cs_d(geometry) : ''),
                                       d2:=collect(k == 2 ? cs_d(geometry) : ''), d:=collect(cs_d(geometry))
      | values {o:1, s:concat(cs_open(frame(), 'm1'), cs_path('land', '', join(d0, ' ')), cs_path('cand', '', join(d1, ' ')),
                             cs_path('ans', '', join(d2, ' ')), cs_path('lim', '', join(d, ' ')))} )
    ( from '$T/class.bsup' | aggregate b0:=collect(k == 0 ? cs_d(box) : ''), b1:=collect(k == 1 ? cs_d(box) : ''),
                                       b2:=collect(k == 2 ? cs_d(box) : '')
      | values {o:2, s:concat(cs_path('bx1', '', join(b1, ' ')), cs_path('bx2', '', join(b2, ' ')))} )
    ( from '$T/window.bsup' | values {o:3, s:concat(cs_path('wbox', '', cs_d(box)), cs_path('win', '', cs_d(g)), cs_close(frame()))} )
    ( from '$T/class.bsup' | aggregate r:=sum(k == 0 ? 1 : 0), c:=sum(k == 1 ? 1 : 0), a:=sum(k == 2 ? 1 : 0), n:=count()
      | values {o:9, s:concat(
          cs_text(502.0, 82.0, '', 'Filter by box, then refine.  The four'),
          cs_text(502.0, 98.0, '', 'numbers of a box rule out most of the'),
          cs_text(502.0, 114.0, '', f'{n} municipalities at once; the exact'),
          cs_text(502.0, 130.0, '', 'test runs on the few that are left.'),
          cs_key(502.0, 162.0, 'win', '', 'The window: 15 km around Sherbrooke'),
          cs_key(502.0, 184.0, 'wbox', '', 'Its box (st_envelope)'),
          cs_key(502.0, 214.0, 'land', '', f'Rejected by the boxes: {r}'),
          cs_text(522.0, 230.0, 'f', 'st_xmin … st_ymax: four comparisons'),
          cs_key(502.0, 252.0, 'cand', '', f'Candidates refused by the exact test: {c}'),
          cs_text(522.0, 268.0, 'f', f'{c + a} boxes meet the window\'s box'),
          cs_key(502.0, 290.0, 'ans', '', f'Answers, the polygons meet: {a}'),
          cs_text(522.0, 306.0, 'f', 'exact test: geo_de9im, geo9_intersects'),
          cs_text(502.0, 336.0, '', 'The box of each candidate is drawn'),
          cs_text(502.0, 352.0, '', 'in the colour of its class.'),
          cs_scale(frame(), 502.0, 376.0, 10000.0, '10 km'),
          cs_foot(502.0, frame().top + frame().h - 36.0, [
            'Boundaries: Découpages administratifs (SDA),',
            'MRNF (Government of Québec), via Données',
            'Québec, CC BY 4.0. Accessed 2026-12-25.']),
          '</svg>')} )
  | aggregate s:=collect(this) | values concat(
      cs_head(760, round(frame().top + frame().h + 16.0)::int64,
              'Filter by box, then refine: the municipalities of Estrie near Sherbrooke',
              'Which municipalities meet a disc of 15 km? Bounding boxes first (st_envelope, st_xmin…), then the exact test (geo9_intersects)',
              '.water{fill:#ecebe6}.cand{fill:#f2c48d;stroke:none}.ans{fill:#c2255c;fill-opacity:.55;stroke:none}.key.cand{stroke:#8c959f}.key.ans{stroke:#8c959f}.bx0,.bx1,.bx2{fill:none;vector-effect:non-scaling-stroke}.bx0{stroke:#b5bac0;stroke-width:0.5}.bx1{stroke:#d9480f;stroke-width:1.1}.bx2{stroke:#a01848;stroke-width:1.1}.win{fill:none;stroke:#191919;stroke-width:2.2;vector-effect:non-scaling-stroke}.wbox{fill:none;stroke:#191919;stroke-width:1.2;stroke-dasharray:5 3;vector-effect:non-scaling-stroke}.key.win{fill:none;stroke:#191919;stroke-width:2}.key.wbox{fill:none;stroke:#191919;stroke-dasharray:3 2}',
              '.water{fill:#222220}.cand{fill:#7a5a2e}.ans{fill:#e64980}.bx0{stroke:#4a4f55}.bx1{stroke:#f0743d}.bx2{stroke:#f783ac}.win,.wbox,.key.win,.key.wbox{stroke:#efefef}'),
      join([unnest s | sort o | values s], ''))"
