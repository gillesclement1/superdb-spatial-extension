#!/bin/sh
# usage: sh de9im-richelieu.sh DATA OUTPUT.svg
# The map of the geo9_* predicates: the municipalities of the lower Richelieu valley and the river, from Chambly to
# the St. Lawrence, by the DE-9IM matrix of each pair (spatial.de9im) and the predicates read from it.
#   DATA  the repository's data/ (sda/richelieu.jsonl, grhq/richelieu.jsonl)
# The municipalities (SDA) and the three water bodies of the river (GRHQ) are prepared as layers mun and riv
# (spatial.prepare_area); spatial.de9im_contacts then spatial.de9im give the matrix of every pair whose boxes meet.  A municipality is
# coloured by the first predicate that holds for one of its pairs: overlaps, touches, within, disjoint.  The summary
# goes to stderr: the number of pairs of each matrix, then the municipalities of each class.
set -eu
[ $# -eq 2 ] || { echo "usage: de9im-richelieu.sh DATA OUTPUT.svg" >&2; exit 2; }
GEO_LIB=${GEO_LIB:-$(cd "$(dirname "$0")/../../lib" && pwd)}
. "$(dirname "$0")/../geo-lib.sh"
geo_work
geo_libs st-extra geo-area geo-de9im
I="$I -I $H/card.spq"
D=$1 OUT=$2

# 1. the two layers, as MultiPolygons, then the matrices
MP="values {fid, geometry:geometry.type == 'Polygon' ? {type:'MultiPolygon', coordinates:[geometry.coordinates]} : geometry}"
run -o "$T/mun.bsup" -c "$MP" "$D/sda/richelieu.jsonl"
run -o "$T/riv.bsup" -c "$MP" "$D/grhq/richelieu.jsonl"
L=$T/lake
"$S" db init -q "$L"
for t in "eid geo_aedges" "key geo_acells" "key geo_bands" "fid geo_boxes" "a spatial.de9im_contacts" "fid mun" "fid riv"; do
  "$S" db -attach "$L" create -q -orderby $t
done
"$S" db -attach "$L" load -q -use mun "$T/mun.bsup"
"$S" db -attach "$L" load -q -use riv "$T/riv.bsup"
for l in mun riv; do
  # shellcheck disable=SC2086
  "$S" db -attach "$L" $I -o /dev/null -c "from $l | values {layer:'$l', fid, geometry} | spatial.prepare_area"
done
# shellcheck disable=SC2086
"$S" db -attach "$L" $I -o /dev/null -c "spatial.de9im_contacts 'mun', 'riv' | load de9im_contacts"
# shellcheck disable=SC2086
"$S" db -attach "$L" $I -o "$T/im.bsup" -c "spatial.de9im 'mun', 'riv'"
run -s -c "aggregate pairs:=count() by im | sort -r pairs" "$T/im.bsup" >&2
# 2. the class of each municipality: 3 overlaps, 2 touches, 1 within, 0 disjoint (the boxes meet), null no pair
run -o "$T/class.bsup" -c "
  from '$T/im.bsup' | values {a, k:spatial.im_overlaps(im) ? 3 : spatial.im_touches(im) ? 2 : spatial.im_within(im) ? 1 : 0}
  | aggregate k:=max(k) by a
  | values {...this, side:'k'} | join (from '$D/sda/richelieu.jsonl') as {c, m} on c.a == m.fid
  | values {fid:m.fid, name:m.name, k:c.k, geometry:m.geometry}"
run -s -c "aggregate names:=collect(name) by k | sort -r k | values {k, n:len(names), names}" "$T/class.bsup" >&2

# 3. the map, the legend on the right
run -f line -o "$OUT" -c "
  fn frame(): ( cs_frame([-73.42, 45.4, -72.98, 46.07], 360.0, 16.0, 58.0) )
  fn short(n): ( replace(replace(n, '-sur-Richelieu', ''), '-de-Richelieu', '') )
  fork
    ( from '$D/sda/richelieu.jsonl' | aggregate d:=collect(cs_d(geometry)) | values {o:1, s:cs_path('land', '', join(d, ' '))} )
    ( from '$T/class.bsup' | where k == 3 | aggregate d:=collect(cs_d(geometry)) | values {o:2, s:cs_path('ov', '', join(d, ' '))} )
    ( from '$D/grhq/richelieu.jsonl' | aggregate d:=collect(cs_d(geometry)) | values {o:3, s:cs_path('riv', '', join(d, ' '))} )
    ( from '$D/sda/richelieu.jsonl' | aggregate d:=collect(cs_d(geometry)) | values {o:4, s:cs_path('lim', '', join(d, ' '))} )
    ( from '$T/class.bsup' | where k == 3 | values {p:cs_px(frame(), spatial.centroid(geometry).coordinates[0], spatial.centroid(geometry).coordinates[1]), name}
      | sort name | aggregate t:=collect(cs_text(p[0] - 4.0, p[1] + 3.0, 'lab halo', short(name)))
      | values {o:7, s:concat(cs_close(frame()), join(t, ''))} )
    ( from '$T/im.bsup' | aggregate n:=count() by im | sort -r n | aggregate l:=collect(f'{im}: {n} pairs')
      | values {o:8, s:concat(
          cs_text(400.0, 82.0, '', 'Each pair of a municipality and a water body of'),
          cs_text(400.0, 98.0, '', 'the river whose boxes meet gets its DE-9IM matrix:'),
          cs_text(416.0, 120.0, 'mono', l[0]), cs_text(416.0, 136.0, 'mono', len(l) > 1 ? l[1] : ''),
          cs_text(416.0, 152.0, 'mono', len(l) > 2 ? l[2] : ''))} )
    ( from '$T/class.bsup' | aggregate ov:=sum(k == 3 ? 1 : 0), t:=sum(k == 2 ? 1 : 0), w:=sum(k == 1 ? 1 : 0), d:=sum(k == 0 ? 1 : 0)
      | values {o:9, s:concat(
          cs_key(400.0, 186.0, 'ov', '', f'Overlaps the river (spatial.im_overlaps): {ov}'),
          cs_key(400.0, 208.0, 'land', '', f'Touches it only (spatial.im_touches): {t}'),
          cs_key(400.0, 230.0, 'land', '', f'Within it (spatial.im_within): {w}'),
          cs_key(400.0, 252.0, 'land', '', f'Disjoint, boxes meeting: {d}'),
          cs_key(400.0, 274.0, 'riv', '', 'The Richelieu (GRHQ water bodies)'),
          cs_text(400.0, 310.0, '', 'The limits run down the river, not along its'),
          cs_text(400.0, 326.0, '', 'banks: every municipality that meets the river'),
          cs_text(400.0, 342.0, '', 'overlaps it (212101212), none merely touches it.'),
          cs_text(400.0, 358.0, '', 'A touch needs a shared line, exactly: limits and'),
          cs_text(400.0, 374.0, '', 'shores from two sources rarely share one.'),
          cs_scale(frame(), 400.0, 410.0, 10000.0, '10 km'),
          cs_foot(400.0, frame().top + frame().h - 65.0, [
            'Boundaries: Découpages administratifs (SDA), MRNF',
            '(Government of Québec), via Données Québec, CC BY 4.0.',
            'Hydrography: Géobase du réseau hydrographique du Québec',
            '(GRHQ), MRNF, via Données Québec, CC BY 4.0.',
            'Accessed 2026-12-25.']),
          '</svg>')} )
  | aggregate s:=collect(this) | values concat(
      cs_head(760, round(frame().top + frame().h + 16.0)::int64,
              'The Richelieu and its municipalities, from Chambly to Sorel-Tracy',
              'Which municipalities does the river touch or run through? DE-9IM matrices (spatial.de9im) and geo9_* predicates',
              '.water{fill:#e6e6e1}.land{fill:#f4f3ee;stroke:none}.ov{fill:#b7dfc0;stroke:none}.riv{fill:#4a90d9;stroke:#2f6fb5;stroke-width:.6;vector-effect:non-scaling-stroke}.key.land{stroke:#8c959f}.mono{font-family:ui-monospace,SFMono-Regular,Menlo,monospace;font-size:11.5px}.lab{font-size:9.5px}',
              '.water{fill:#202020}.land{fill:#2a2a28}.ov{fill:#2f5a3a}.riv{fill:#338ced;stroke:#5aa5f5}'),
      cs_open(frame(), 'm8'), join([unnest s | sort o | values s], ''))"
