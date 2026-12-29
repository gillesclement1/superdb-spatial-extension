#!/bin/sh
# usage: sh relations-saint-aime.sh DATA OUTPUT.svg
# The figure of the page Relations of Geospatial for SuperDB Developers: the municipality of Saint-Aimé, its
# interior, its boundary (the shell and the ring of its hole, an enclave) and the exterior, with three points and
# what spatial.contains and spatial.intersects say of each.
#   DATA  the repository's data/ (sda/richelieu.jsonl)
# The three points: A, the centroid of Saint-Aimé (inside it); B, the first position of its shell (on the boundary);
# C, the centroid of its hole, taken as a polygon (in the enclave, outside Saint-Aimé).  The answers drawn are those
# of the query, not written by hand.  The summary goes to stderr: each point and its two answers.
set -eu
[ $# -eq 2 ] || { echo "usage: relations-saint-aime.sh DATA OUTPUT.svg" >&2; exit 2; }
GEO_LIB=${GEO_LIB:-$(cd "$(dirname "$0")/../../lib" && pwd)}
. "$(dirname "$0")/../geo-lib.sh"
geo_work
geo_libs st-extra
I="$I -I $H/card.spq"
D=$1 OUT=$2

# 1. Saint-Aimé, and the three points with their answers
run -o "$T/sa.bsup" -c "where name == 'Saint-Aimé' | values {g:geometry}" "$D/sda/richelieu.jsonl"
run -o "$T/points.bsup" -c "
  values {i:0, label:'A', p:spatial.centroid(g), g},
         {i:1, label:'B', p:spatial.point(g.coordinates[0][0][0], g.coordinates[0][0][1]), g},
         {i:2, label:'C', p:spatial.centroid({type:'Polygon', coordinates:[g.coordinates[1]]}), g}
  | values {i, label, lon:p.coordinates[0], lat:p.coordinates[1], contains:spatial.contains(g, p), intersects:spatial.intersects(g, p)}
  | sort i" "$T/sa.bsup"
run -s -c "values {label, contains, intersects}" "$T/points.bsup" >&2

# 2. the figure
run -f line -o "$OUT" -c "
  fn frame(): ( cs_frame([-73.045, 45.862, -72.88, 45.975], 470.0, 16.0, 58.0) )
  fn yes(b): ( b ? 'true' : 'false' )
  fork
    ( from '$D/sda/richelieu.jsonl' | where name != 'Saint-Aimé' and not grep('aquatique', name)
      | aggregate d:=collect(cs_d(geometry)) | values {o:1, s:cs_path('land', '', join(d, ' '))} )
    ( from '$T/sa.bsup' | values {o:2, s:cs_path('hole', '', cs_d({type:'Polygon', coordinates:[g.coordinates[1]]}))} )
    ( from '$T/sa.bsup' | values {o:3, s:cs_path('inside', '', cs_d(g))} )
    ( from '$D/sda/richelieu.jsonl' | where name != 'Saint-Aimé' and not grep('aquatique', name)
      | aggregate d:=collect(cs_d(geometry)) | values {o:4, s:cs_path('lim', '', join(d, ' '))} )
    ( from '$T/sa.bsup' | values {o:5, s:cs_path('bnd', '', cs_d(g))} )
    ( from '$T/points.bsup' | values {i, label, p:cs_px(frame(), lon, lat)}
      | aggregate d:=collect(concat(cs_dot('pt', p, 5.0), cs_text(p[0] + 8.0, p[1] - 6.0, 'lab halo', label)))
      | values {o:7, s:concat(cs_close(frame()), join(d, ''))} )
    ( from '$T/points.bsup' | sort i
      | values cs_text(506.0, 96.0 + 64.0 * i, '', concat(label, ': ', i == 0 ? 'inside' : i == 1 ? 'on the boundary' : 'in the hole')),
               cs_text(522.0, 114.0 + 64.0 * i, 'mono', concat('spatial.contains: ', yes(contains))),
               cs_text(522.0, 130.0 + 64.0 * i, 'mono', concat('spatial.intersects: ', yes(intersects)))
      | aggregate d:=collect(this) | values {o:8, s:join(d, '')} )
    ( values {o:9, s:concat(
          cs_key(506.0, 300.0, 'inside', '', 'Interior of Saint-Aimé'),
          cs_key(506.0, 322.0, 'bndkey', '', 'Boundary: the shell and the hole'),
          cs_key(506.0, 344.0, 'hole', '', 'The hole: an enclave, outside'),
          cs_key(506.0, 366.0, 'land', '', 'Exterior: everything else'),
          cs_scale(frame(), 506.0, 396.0, 2000.0, '2 km'),
          cs_foot(16.0, frame().top + frame().h + 24.0, [
            'Boundaries: Découpages administratifs (SDA), MRNF (Government of Québec), via Données Québec, CC BY 4.0. Accessed 2026-12-25.',
            'Modified: generalised by the server.']),
          '</svg>')} )
  | aggregate s:=collect(this) | values concat(
      cs_head(760, round(frame().top + frame().h + 56.0)::int64,
              'Interior, boundary and exterior: Saint-Aimé',
              'A point is inside a polygon, on its boundary, or outside it; a hole is outside.',
              '.water{fill:#f4f3ee}.mono{font-family:ui-monospace,Menlo,Consolas,monospace;font-size:11.5px}.inside{fill:#f4b183;fill-opacity:.75}.hole{fill:#ffffff}.bnd{fill:none;stroke:#b4451f;stroke-width:2.2;vector-effect:non-scaling-stroke}.key.bndkey{fill:none;stroke:#b4451f;stroke-width:2.2}.key.lim{fill:none}.pt{fill:#191919;stroke:#ffffff;stroke-width:1.5}',
              '.water{fill:#2a2a28}.inside{fill:#a8572b;fill-opacity:.8}.hole{fill:#191919}.bnd,.key.bndkey{stroke:#f0a070}.pt{fill:#efefef;stroke:#191919}'),
      cs_open(frame(), 'm1'), join([unnest s | sort o | values s], ''))"
