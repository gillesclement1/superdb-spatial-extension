#!/bin/sh
# usage: sh types-figure.sh DATA OUTPUT.svg
# The figure of the geometry types (st_accessors, st_constructors, spatial.typed): a Point, a LineString, a Polygon with a
# hole and a MultiPolygon from the extracts of data/, each drawn beside the start of its typed SUP value.
#   DATA  the repository's data/ (meq/capitale-nationale.jsonl, grhq/saint-charles.jsonl, sda/richelieu.jsonl,
#         montreal/admin.jsonl)
# The Point is the school nearest to the first position of the LineString (no name: the extract has none); the
# LineString the longest piece of the Rivière Saint-Charles; the Polygon the municipality of Saint-Aimé, whose inner
# ring is an enclave (another municipality); the MultiPolygon the city of Côte-Saint-Luc, in three parts, taken back
# from Québec Lambert to longitude and latitude.  The values are typed (spatial.typed), their numbers shortened to 4
# decimals for the figure.  The summary goes to stderr: the kind, parts, rings and positions of each geometry.
set -eu
[ $# -eq 2 ] || { echo "usage: types-figure.sh DATA OUTPUT.svg" >&2; exit 2; }
GEO_LIB=${GEO_LIB:-$(cd "$(dirname "$0")/../../lib" && pwd)}
. "$(dirname "$0")/../geo-lib.sh"
geo_work
geo_libs st-extra
I="$I -I $H/card.spq"
D=$1 OUT=$2

# 1. the four geometries, typed: i 0 to 3, with what is drawn around them (ctx, a MultiLineString or MultiPolygon of
# the same source)
run -o "$T/line.bsup" -c "values {fid, g:spatial.typed(geometry), km:spatial.length(geometry)} | sort -r km | head 1" "$D/grhq/saint-charles.jsonl"
run -o "$T/geoms.bsup" -c "
  fork
    ( from '$D/meq/capitale-nationale.jsonl' | values {...this, side:'s'}
      | join (from '$T/line.bsup') as {s, l} on true
      | values {d:spatial.distance(spatial.point(s.lon, s.lat), spatial.point(spatial.coords(l.g)[0][0], spatial.coords(l.g)[0][1])), p:spatial.point(s.lon, s.lat)}
      | sort d | head 1 | values {i:0, g:spatial.typed(p)} )
    ( from '$T/line.bsup' | values {i:1, g} )
    ( from '$D/sda/richelieu.jsonl' | where name == 'Saint-Aimé' | values {i:2, g:spatial.typed(geometry)} )
    ( from '$D/montreal/admin.jsonl' | where name == 'Côte-Saint-Luc' | values {i:3, g:spatial.typed(spatial.transform(geometry, 32198, 4326))} )
  | values {i, g, kind:spatial.kindof(g), parts:len(spatial.parts(g)), n:spatial.npoints(g),
            rings:spatial.kindof(g) == 'Polygon' ? 1 + spatial.numinteriorrings(g) : spatial.kindof(g) == 'MultiPolygon' ? len(spatial.parts(g)) : 0,
            c:[(spatial.xmin(g) + spatial.xmax(g)) / 2.0, (spatial.ymin(g) + spatial.ymax(g)) / 2.0],
            h:spatial.kindof(g) == 'Point' ? 0.006 : 1.1 * greatest((spatial.ymax(g) - spatial.ymin(g)) / 2.0,
                                                             (spatial.xmax(g) - spatial.xmin(g)) / 2.0 * cos(spatial.ymin(g) * pi() / 180.0))}
  | sort i"
run -s -c "values {i, kind, parts, rings, n}" "$T/geoms.bsup" >&2

# 2. the figure: two rows of two panels, each a map of 130 pixels and the start of its value
run -f line -o "$OUT" -c "
  const LEFT = [16.0, 388.0, 16.0, 388.0]
  const TOP = [70.0, 70.0, 268.0, 268.0]
  -- a square frame around the geometry: h, half its height in degrees of latitude
  fn frame(i, c, h): ( cs_frame([c[0] - h / cos(c[1] * pi() / 180.0), c[1] - h, c[0] + h / cos(c[1] * pi() / 180.0), c[1] + h],
                                130.0, LEFT[i], TOP[i]) )
  fn r4(x): ( f'{round(x * 10000.0) / 10000.0}' )
  fn pos(p): ( concat('[', r4(p[0]), ',', r4(p[1]), ']') )
  fn mono(x, y, s): ( cs_text(x, y, 'mono', s) )
  -- the lines of each value: its first positions, what is left, its type
  fn lines(i, g, n): (
    i == 0 ? [concat('{coordinates:', pos(spatial.coords(g)), '}'), '::spatial.Point']
    : i == 1 ? [concat('{coordinates:[', pos(spatial.coords(g)[0]), ','), concat('  ', pos(spatial.coords(g)[1]), ','), f'  … {n - 2} more positions]}', '::spatial.LineString']
    : i == 2 ? [concat('{coordinates:[[', pos(spatial.coords(g)[0][0]), ','), f'  … {len(spatial.coords(g)[0]) - 1} more: the shell],',
                concat(' [', pos(spatial.coords(g)[1][0]), ','), f'  … {len(spatial.coords(g)[1]) - 1} more: the hole]]}', '::spatial.Polygon']
    : [concat('{coordinates:[[[', pos(spatial.coords(g)[0][0][0]), ','), f'  … {len(spatial.coords(g)[0][0]) - 1} more]],',
       concat(' [[', pos(spatial.coords(g)[1][0][0]), ', …]],'), concat(' [[', pos(spatial.coords(g)[2][0][0]), ', …]]]}'), '::spatial.MultiPolygon']
  )
  const TITLES = ['Point: one position', 'LineString: a run of positions', 'Polygon: rings, the first the shell',
                  'MultiPolygon: an array of polygons']
  const DEPTH = ['coordinates: Position', 'coordinates: [Position]', 'coordinates: [[Position]]', 'coordinates: [[[Position]]]']
  const WHAT = ['a school (Ministère de l’Éducation)', 'the Rivière Saint-Charles (GRHQ)', 'Saint-Aimé and its enclave (SDA)',
                'Côte-Saint-Luc, three parts (Montréal)']
  fork
    ( from '$T/geoms.bsup'
      | values {i, f:frame(i, c, h), g, n, side:'g'}
      | join (
          fork
            ( from '$D/grhq/saint-charles.jsonl' | aggregate d:=collect(cs_d(geometry)) | values {k:[0, 1], d:join(d, ' ')} )
            ( from '$D/sda/richelieu.jsonl' | aggregate d:=collect(cs_d(geometry)) | values {k:[2], d:join(d, ' ')} )
            ( from '$D/montreal/admin.jsonl' | aggregate d:=collect(cs_d(spatial.transform(geometry, 32198, 4326))) | values {k:[3], d:join(d, ' ')} )
          | unnest k:=k with d | values {i:k, d} ) as {a, x} on a.i == x.i
      | values {i:a.i, f:a.f, g:a.g, n:a.n, ctx:x.d}
      | values {o:i, s:concat(
          cs_text(LEFT[i], TOP[i] - 10.0, 'h', TITLES[i]),
          cs_open(f, f'f{i}'),
          cs_path(i <= 1 ? 'ctxl' : 'ctxa', '', ctx),
          i == 0 ? '' : i == 1 ? cs_path('ln', '', cs_d(g)) : cs_path('area', '', cs_d(g)),
          cs_close(f),
          f'<g clip-path=\"url(#f{i})\">',
          i == 0 ? cs_dot('pt', cs_px(f, spatial.coords(g)[0], spatial.coords(g)[1]), 4.5) : '',
          i == 1 ? join([unnest [{c:spatial.coords(g), f}] | unnest p:=c with f | values cs_dot('vx', cs_px(f, p[0], p[1]), 1.6)], '') : '',
          '</g>',
          cs_text(LEFT[i] + 142.0, TOP[i] + 12.0, 's2', DEPTH[i]),
          join([unnest [{l:lines(i, g, n), x:LEFT[i] + 142.0, y:TOP[i] + 34.0}] | unnest k:=spatial._st_range(len(l)) with l, x, y
                | values mono(x, y + 15.0 * k, l[k])], ''),
          cs_text(LEFT[i], TOP[i] + f.h + 16.0, 'f', WHAT[i]))} )
    ( values {o:8, s:concat(
          '<path class=\"arr\" d=\"M 271 108 v 12 M 328 108 v 12\"/>',
          cs_text(271.0, 132.0, 'ann mid', 'x = longitude'), cs_text(328.0, 146.0, 'ann mid', 'y = latitude'),
          cs_text(16.0, 470.0, '', 'Every position is [longitude, latitude], in degrees: x first, as in GeoJSON (RFC 7946), not latitude first.'),
          cs_text(16.0, 486.0, '', 'The kind is the name of the type, not a field; the depth of the arrays follows from it.'),
          cs_foot(16.0, 510.0, [
            'Schools: Localisation des établissements d’enseignement du réseau scolaire au Québec, Ministère de l’Éducation and Ministère de l’Enseignement',
            'supérieur (Government of Québec), via Données Québec, CC BY 4.0; location only.  Hydrography: GRHQ, MRNF, via Données Québec, CC BY 4.0.',
            'Boundaries: Découpages administratifs (SDA), MRNF, via Données Québec, CC BY 4.0; Limites administratives de l’agglomération de Montréal,',
            'Ville de Montréal open data, CC BY 4.0.  Accessed 2026-12-25.  Values shortened to 4 decimals.']),
          '</svg>')} )
  | aggregate s:=collect(this) | values concat(
      cs_head(760, 574,
              'Four geometries and their typed values',
              'A Point, a LineString, a Polygon with a hole and a MultiPolygon, each beside the start of its SUP value (spatial.typed)',
              '.water{fill:#ecebe6}.h{font-size:11.5px;font-weight:600}.s2{fill:#666666;font-size:11px}.mono{font-family:ui-monospace,SFMono-Regular,Menlo,monospace;font-size:10.5px}.area{fill:#7c4dcc;fill-opacity:.35;stroke:#7c4dcc;stroke-width:1.2;vector-effect:non-scaling-stroke}.ln{fill:none;stroke:#1c7ed6;stroke-width:1.8;vector-effect:non-scaling-stroke}.vx{fill:#1c7ed6;stroke:#ffffff;stroke-width:.5}.pt{fill:#d9480f;stroke:#ffffff;stroke-width:1.5}.ann{font-size:10px;fill:#c2255c}.mid{text-anchor:middle}.ctxl{fill:none;stroke:#8fb8de;stroke-width:1;vector-effect:non-scaling-stroke}.ctxa{fill:#f4f3ee;stroke:#a5abb2;stroke-width:.6;vector-effect:non-scaling-stroke}.arr{stroke:#c2255c;stroke-width:1;fill:none}',
              '.water{fill:#222220}.s2{fill:#9c9c9c}.area{fill:#9d7ee6;stroke:#9d7ee6}.ln{stroke:#4dabf7}.vx{fill:#4dabf7;stroke:#191919}.pt{fill:#f0743d;stroke:#191919}.ann{fill:#e64980}.ctxl{stroke:#30485c}.ctxa{fill:#2a2a28;stroke:#5a6067}.arr{stroke:#e64980}'),
      join([unnest s | sort o | values s], ''))"
