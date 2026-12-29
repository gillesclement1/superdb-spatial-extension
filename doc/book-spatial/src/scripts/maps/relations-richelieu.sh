#!/bin/sh
# usage: sh relations-richelieu.sh DATA OUTPUT.svg
# The figure of polygon relations on the page Relations of Geospatial for SuperDB Developers: the municipality of
# Saint-Denis-sur-Richelieu against its neighbours, the river, and two rectangles, one inside it and one across its
# limit, each coloured by the predicate its DE-9IM matrix gives (spatial.de9im, geo9_*).
#   DATA  the repository's data/ (sda/richelieu.jsonl, grhq/richelieu.jsonl)
# Layer oth holds the other municipalities whose box meets that of Saint-Denis, the water bodies of the river, and the
# two rectangles (made from the centroid and from the first vertex of Saint-Denis); layer sd holds Saint-Denis.  The
# class of a shape is read from the matrix of the pair (shape, Saint-Denis): within, overlaps, touches, disjoint.  The
# summary goes to stderr: each shape, its matrix and its class.
set -eu
[ $# -eq 2 ] || { echo "usage: relations-richelieu.sh DATA OUTPUT.svg" >&2; exit 2; }
GEO_LIB=${GEO_LIB:-$(cd "$(dirname "$0")/../../lib" && pwd)}
. "$(dirname "$0")/../geo-lib.sh"
geo_work
geo_libs st-extra geo-area geo-de9im
I="$I -I $H/card.spq"
D=$1 OUT=$2
N="Saint-Denis-sur-Richelieu"

# 1. the two layers, as MultiPolygons
MP="values {fid, kind, name, geometry:spatial.kindof(geometry) == 'Polygon' ? {type:'MultiPolygon', coordinates:[spatial.coords(geometry)]} : spatial.untyped(geometry)}"
run -o "$T/sd.bsup" -c "where name == '$N' | values {fid, kind:'sd', name, geometry} | $MP" "$D/sda/richelieu.jsonl"
run -o "$T/oth.bsup" -c "
  fork
    ( from '$D/sda/richelieu.jsonl' | where name != '$N' | values {fid, kind:'municipality', name, geometry} )
    ( from '$D/grhq/richelieu.jsonl' | values {fid, kind:'river', name:'the Richelieu', geometry} )
    ( from '$T/sd.bsup'
      | values {c:spatial.centroid(geometry).coordinates, v:geometry.coordinates[0][0][0]}
      | values {fid:1, kind:'box', name:'rectangle A', geometry:spatial.makeenvelope(c[0] - 0.01, c[1] - 0.006, c[0] + 0.01, c[1] + 0.006)},
               {fid:2, kind:'box', name:'rectangle B', geometry:spatial.makeenvelope(v[0] - 0.012, v[1] - 0.008, v[0] + 0.012, v[1] + 0.008)} )
  | $MP"
L=$T/lake
"$S" db init -q "$L"
for t in "eid geo_aedges" "key geo_acells" "key geo_bands" "fid geo_boxes" "a spatial.de9im_contacts" "a geo_across" "fid oth" "fid sd"; do
  "$S" db -attach "$L" create -q -orderby $t
done
"$S" db -attach "$L" load -q -use oth "$T/oth.bsup"
"$S" db -attach "$L" load -q -use sd "$T/sd.bsup"
for l in oth sd; do
  # shellcheck disable=SC2086
  "$S" db -attach "$L" $I -o /dev/null -c "from $l | values {layer:'$l', fid, geometry} | spatial.prepare_area"
done
# shellcheck disable=SC2086
"$S" db -attach "$L" $I -o /dev/null -c "spatial.de9im_contacts 'oth', 'sd' | load de9im_contacts"
# shellcheck disable=SC2086
"$S" db -attach "$L" $I -o "$T/im.bsup" -c "spatial.de9im 'oth', 'sd'"
# the area shared with Saint-Denis, to tell a real overlap from a sliver
# shellcheck disable=SC2086
"$S" db -attach "$L" $I -o /dev/null -c "spatial.crossings 'oth', 'sd' | load geo_across"
# shellcheck disable=SC2086
"$S" db -attach "$L" $I -o "$T/m2.bsup" -c "spatial.intersection_area 'oth', 'sd' | values {a, m2}"
# 2. the class of each shape whose box meets Saint-Denis
run -o "$T/class.bsup" -c "
  from '$T/im.bsup'
  | values {a, im, cls:spatial.im_within(im) ? 'within' : spatial.im_overlaps(im) ? 'overlaps' : spatial.im_touches(im) ? 'touches' : spatial.im_disjoint(im) ? 'disjoint' : 'other'}
  | join (from '$T/oth.bsup') as {c, o} on c.a == o.fid
  | values {fid:o.fid, kind:o.kind, name:o.name, im:c.im, cls:c.cls, geometry:o.geometry}"
run -o "$T/sliver.bsup" -c "
  from '$T/class.bsup' | where kind == 'municipality' and cls == 'overlaps'
  | join (from '$T/m2.bsup') as {k, m} on k.fid == m.a
  | aggregate n:=count(), lo:=min(m.m2), hi:=max(m.m2)"
run -s -c "values {kind, name, im, cls} | sort kind, name" "$T/class.bsup" >&2
run -s -c "values {neighbours_overlapping:n, m2_min:round(lo), m2_max:round(hi)}" "$T/sliver.bsup" >&2

# 3. the figure
run -f line -o "$OUT" -c "
  fn frame(): ( cs_frame([-73.235, 45.67, -73.015, 45.845], 470.0, 16.0, 58.0) )
  fork
    ( from '$D/sda/richelieu.jsonl' | aggregate d:=collect(cs_d(geometry)) | values {o:1, s:cs_path('land', '', join(d, ' '))} )
    ( from '$T/class.bsup' | where kind == 'municipality' and cls == 'touches' | aggregate d:=collect(cs_d(geometry))
      | values {o:2, s:cs_path('tch', '', join(d, ' '))} )
    ( from '$T/class.bsup' | where kind == 'municipality' and cls == 'overlaps' | aggregate d:=collect(cs_d(geometry))
      | values {o:2, s:cs_path('slv', '', join(d, ' '))} )
    ( from '$T/sd.bsup' | values {o:3, s:cs_path('sd', '', cs_d(geometry))} )
    ( from '$D/grhq/richelieu.jsonl' | aggregate d:=collect(cs_d(geometry)) | values {o:4, s:cs_path('riv', '', join(d, ' '))} )
    ( from '$D/sda/richelieu.jsonl' | aggregate d:=collect(cs_d(geometry)) | values {o:5, s:cs_path('lim', '', join(d, ' '))} )
    ( from '$T/class.bsup' | where kind == 'box' | sort fid
      | aggregate d:=collect(cs_path(fid == 1 ? 'boxa' : 'boxb', '', cs_d(geometry))) | values {o:6, s:join(d, '')} )
    ( from '$T/class.bsup' | where kind == 'box' | sort fid
      | values {p:cs_px(frame(), spatial.xmax(geometry), spatial.ymax(geometry)), name}
      | aggregate t:=collect(cs_text(p[0] + 3.0, p[1] - 3.0, 'lab halo', name == 'rectangle A' ? 'A' : 'B'))
      | values {o:7, s:concat(cs_close(frame()), join(t, ''))} )
    ( from '$T/class.bsup'
      | aggregate nt:=sum(kind == 'municipality' and cls == 'touches' ? 1 : 0),
                  nd:=sum(kind == 'municipality' and cls == 'disjoint' ? 1 : 0),
                  rv:=collect(kind == 'river' ? f'{im} {cls}' : null),
                  ba:=collect(kind == 'box' and fid == 1 ? f'{im} {cls}' : null),
                  bb:=collect(kind == 'box' and fid == 2 ? f'{im} {cls}' : null),
                  ti:=collect(kind == 'municipality' and cls == 'touches' ? im : null)
      | join (from '$T/sliver.bsup') as {c, sl} on true
      | values {o:8, s:concat(
          cs_text(506.0, 82.0, '', 'Each shape against Saint-Denis, by the'),
          cs_text(506.0, 98.0, '', 'matrix of the pair and geo9_*:'),
          cs_key(506.0, 124.0, 'boxa', '', 'Rectangle A'),
          cs_text(522.0, 140.0, 'mono', [unnest c.ba | where this is not null][0]),
          cs_key(506.0, 164.0, 'boxb', '', 'Rectangle B'),
          cs_text(522.0, 180.0, 'mono', [unnest c.bb | where this is not null][0]),
          cs_key(506.0, 204.0, 'riv', '', 'The river'),
          cs_text(522.0, 220.0, 'mono', [unnest c.rv | where this is not null][0]),
          cs_key(506.0, 244.0, 'tch', '', f'Neighbours that touch: {c.nt}'),
          cs_text(522.0, 260.0, 'mono', concat([unnest c.ti | where this is not null][0], ' touches')),
          cs_key(506.0, 284.0, 'slv', '', f'Neighbours that overlap: {sl.n}'),
          cs_text(522.0, 300.0, '', f'slivers of {round(sl.lo)::int64} to {round(sl.hi)::int64} m²: limits'),
          cs_text(522.0, 316.0, '', 'generalised one polygon at a time'),
          cs_key(506.0, 340.0, 'land', '', f'Boxes meeting, disjoint: {c.nd}'),
          cs_key(506.0, 362.0, 'sd', '', 'Saint-Denis-sur-Richelieu'),
          cs_scale(frame(), 506.0, 390.0, 2000.0, '2 km'),
          cs_foot(16.0, greatest(frame().top + frame().h, 400.0) + 24.0, [
            'Boundaries: Découpages administratifs (SDA), MRNF; hydrography: Géobase du réseau hydrographique du Québec (GRHQ), MRNF',
            '(Government of Québec), via Données Québec, CC BY 4.0. Accessed 2026-12-25. Rectangles drawn for the figure.']),
          '</svg>')} )
  | aggregate s:=collect(this) | values concat(
      cs_head(760, round(greatest(frame().top + frame().h, 400.0) + 56.0)::int64,
              'Polygons against a polygon: Saint-Denis-sur-Richelieu',
              'Within, overlaps, touches: read from the DE-9IM matrix of each pair (spatial.de9im)',
              '.water{fill:#f4f3ee}.land{fill:#f4f3ee;stroke:none}.key.land{stroke:#8c959f}.key.lim{fill:none}.sd{fill:#f4b183;fill-opacity:.7;stroke:#b4451f;stroke-width:1.6;vector-effect:non-scaling-stroke}.tch{fill:#cfe3c4;stroke:none}.slv{fill:#f7e3a1;stroke:none}.riv{fill:#4a90d9;fill-opacity:.85;stroke:#2f6fb5;stroke-width:.6;vector-effect:non-scaling-stroke}.boxa,.boxb{fill:none;stroke-width:2.2;vector-effect:non-scaling-stroke}.boxa{stroke:#6a4ce2}.boxb{stroke:#191919;stroke-dasharray:5 3}.mono{font-family:ui-monospace,SFMono-Regular,Menlo,monospace;font-size:11.5px}',
              '.water{fill:#2a2a28}.land{fill:#2a2a28}.sd{fill:#a8572b;stroke:#f0a070}.tch{fill:#2f5a3a}.slv{fill:#6b5a22}.riv{fill:#338ced;stroke:#5aa5f5}.boxa{stroke:#9887ef}.boxb{stroke:#efefef}'),
      cs_open(frame(), 'm9'), join([unnest s | sort o | values s], ''))"
