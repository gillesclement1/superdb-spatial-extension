#!/bin/sh
# usage: sh centroid-westbury.sh DATA OUTPUT.svg
# The figure of the page Building Geometries of Geospatial for SuperDB Developers: the municipality of Westbury
# (Estrie), which wraps around a neighbour, with its centroid (spatial.centroid), which falls outside it, and the point that
# spatial.point_on_surface gives, which lies inside.
#   DATA  the repository's data/ (sda/estrie.jsonl)
# Whether each point is in Westbury is the answer of spatial.contains, drawn as the query gives it.  The summary goes to
# stderr: each point and that answer.
set -eu
[ $# -eq 2 ] || { echo "usage: centroid-westbury.sh DATA OUTPUT.svg" >&2; exit 2; }
GEO_LIB=${GEO_LIB:-$(cd "$(dirname "$0")/../../lib" && pwd)}
. "$(dirname "$0")/../geo-lib.sh"
geo_work
geo_libs st-extra
I="$I -I $H/card.spq"
D=$1 OUT=$2

# 1. Westbury, its centroid and its point on the surface, each with spatial.contains
run -o "$T/w.bsup" -c "where name == 'Westbury' | values {fid, g:geometry}" "$D/sda/estrie.jsonl"
run -o "$T/pos.bsup" -c "values {pid:fid, geometry:g} | spatial.point_on_surface" "$T/w.bsup"
run -o "$T/points.bsup" -c "
  from '$T/w.bsup' | join (from '$T/pos.bsup') as {w, s} on w.fid == s.pid
  | values {i:0, label:'spatial.centroid', p:spatial.centroid(w.g), g:w.g}, {i:1, label:'spatial.point_on_surface', p:spatial.point(s.x, s.y), g:w.g}
  | values {i, label, lon:p.coordinates[0], lat:p.coordinates[1], inside:spatial.contains(g, p)}
  | sort i"
run -s -c "values {label, inside}" "$T/points.bsup" >&2

# 2. the figure
run -f line -o "$OUT" -c "
  fn frame(): ( cs_frame([-71.745, 45.445, -71.525, 45.545], 470.0, 16.0, 58.0) )
  fork
    ( from '$D/sda/estrie.jsonl' | where name != 'Westbury' and not grep('aquatique', name)
      | aggregate d:=collect(cs_d(geometry)) | values {o:1, s:cs_path('land', '', join(d, ' '))} )
    ( from '$T/w.bsup' | values {o:2, s:cs_path('shape', '', cs_d(g))} )
    ( from '$D/sda/estrie.jsonl' | where not grep('aquatique', name)
      | aggregate d:=collect(cs_d(geometry)) | values {o:3, s:cs_path('lim', '', join(d, ' '))} )
    ( from '$T/points.bsup' | values {i, p:cs_px(frame(), lon, lat)}
      | aggregate d:=collect(cs_dot(i == 0 ? 'cen' : 'pos', p, 5.5))
      | values {o:7, s:concat(cs_close(frame()), join(d, ''))} )
    ( from '$T/points.bsup' | sort i
      | values cs_keydot(506.0, 96.0 + 52.0 * i, i == 0 ? 'cen' : 'pos', label),
               cs_text(526.0, 114.0 + 52.0 * i, 'mono', concat('inside Westbury: ', inside ? 'true' : 'false'))
      | aggregate d:=collect(this) | values {o:8, s:join(d, '')} )
    ( values {o:9, s:concat(
          cs_text(506.0, 220.0, '', 'The centroid is the balance point of'),
          cs_text(506.0, 236.0, '', 'the shape: Westbury wraps around a'),
          cs_text(506.0, 252.0, '', 'neighbour, and its centroid falls there.'),
          cs_text(506.0, 268.0, '', 'spatial.point_on_surface gives a point inside.'),
          cs_key(506.0, 300.0, 'shape', '', 'Westbury'),
          cs_key(506.0, 322.0, 'land', '', 'Other municipalities'),
          cs_scale(frame(), 506.0, 352.0, 2000.0, '2 km'),
          cs_foot(16.0, frame().top + frame().h + 24.0, [
            'Boundaries: Découpages administratifs (SDA), MRNF (Government of Québec), via Données Québec, CC BY 4.0. Accessed 2026-12-25.',
            'Modified: geometry, code and name only; generalised by the server.']),
          '</svg>')} )
  | aggregate s:=collect(this) | values concat(
      cs_head(760, round(greatest(frame().top + frame().h, 372.0) + 56.0)::int64,
              'Centroid or point on the surface: Westbury',
              'Where to put a label, or a point that stands for the polygon?',
              '.water{fill:#f4f3ee}.mono{font-family:ui-monospace,Menlo,Consolas,monospace;font-size:11.5px}.shape{fill:#9dc8f7;fill-opacity:.8;stroke:#1b64be;stroke-width:1.6;vector-effect:non-scaling-stroke}.key.lim{fill:none}.cen{fill:#f47230;stroke:#ffffff;stroke-width:1.5}.pos{fill:#1b64be;stroke:#ffffff;stroke-width:1.5}',
              '.water{fill:#2a2a28}.shape{fill:#1b64be;stroke:#9dc8f7}.cen{fill:#e76624;stroke:#191919}.pos{fill:#9dc8f7;stroke:#191919}'),
      cs_open(frame(), 'm1'), join([unnest s | sort o | values s], ''))"
