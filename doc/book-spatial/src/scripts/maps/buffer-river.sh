#!/bin/sh
# usage: sh buffer-river.sh DATA OUTPUT.svg
# The map of geo_buffer: bands of 10, 50, 100, 250 and 500 m along the Rivière Saint-Charles (Québec City).
#   DATA  the repository's data/ (grhq/saint-charles.jsonl, sda/quebec-city.jsonl, grhq/quebec-city-water.jsonl)
# The segments of the river are joined into one MultiLineString, so that each buffer (scripts/geo-buffer.sh) is
# one polygon, dissolved where the segments meet.  An inset shows the narrow bands at a larger scale.
# The summary goes to stderr: the area of each buffer, and of each band (a buffer minus the one inside it).
set -eu
[ $# -eq 2 ] || { echo "usage: buffer-river.sh DATA OUTPUT.svg" >&2; exit 2; }
GEO_LIB=${GEO_LIB:-$(cd "$(dirname "$0")/../../lib" && pwd)}
. "$(dirname "$0")/../geo-lib.sh"
geo_work
geo_libs st-extra
I="$I -I $H/card.spq"
D=$1 OUT=$2

run -o "$T/river.bsup" -c "aggregate c:=collect(geometry.coordinates)
  | values {fid:1, geometry:{type:'MultiLineString', coordinates:c}}" "$D/grhq/saint-charles.jsonl"
for d in 10 50 100 250 500; do
  SUPER="$S" GEO_LIB="$P" sh "$H/../geo-buffer.sh" $d "$T/river.bsup" "$T/b$d.bsup" 2> /dev/null
done
run -o "$T/bands.bsup" -c "values {d:10, geometry}" "$T/b10.bsup"
for d in 50 100 250 500; do run -c "values {d:$d, geometry}" "$T/b$d.bsup" >> "$T/bands.bsup"; done
run -s -c "values {d, km2:round(spatial.area(geometry) / 1e4) / 1e2} | sort d
  | aggregate b:=collect(this) | unnest i:=spatial._st_range(len(b)) with b
  | values {buffer_m:b[i].d, km2:b[i].km2, band_km2:round((b[i].km2 - (i == 0 ? 0.0 : b[i - 1].km2)) * 100.0) / 100.0}" "$T/bands.bsup" >&2

run -f line -o "$OUT" -c "
  fn frame(): ( cs_frame([-71.39, 46.795, -71.175, 46.912], 728.0, 16.0, 58.0) )
  fn inset(): ( cs_frame_e({xmin:-215450.0, xmax:-213950.0, ymin:317450.0, ymax:318550.0}, 220.0, 16.0 + 728.0 - 230.0, 58.0 + 10.0) )
  const COL = {d10:'#73300b', d50:'#ac4712', d100:'#d9611f', d250:'#ee7f3c', d500:'#f5a066'}
  fn use(u, f): ( concat('<use href=\"#', u, '\" transform=\"translate(', f'{f.left - f.k * f.x0} {f.top + f.k * f.y1}', ') scale(', f'{f.k}', ')\"/>') )
  fn win(f): ( concat('<clipPath id=\"c', f'{round(f.left)}', '\"><rect x=\"', cs_n(f.left), '\" y=\"', cs_n(f.top), '\" width=\"', cs_n(f.w), '\" height=\"', cs_n(f.h), '\"/></clipPath>',
                      '<g clip-path=\"url(#c', f'{round(f.left)}', ')\"><rect class=\"water\" x=\"', cs_n(f.left), '\" y=\"', cs_n(f.top), '\" width=\"', cs_n(f.w), '\" height=\"', cs_n(f.h), '\"/>',
                      use('bg', f), use('bands', f), use('fg', f), '</g><rect class=\"edge\" x=\"', cs_n(f.left), '\" y=\"', cs_n(f.top), '\" width=\"', cs_n(f.w), '\" height=\"', cs_n(f.h), '\"/>') )
  fork
    ( from '$D/sda/quebec-city.jsonl' | aggregate d:=collect(cs_d(geometry))
      | values {o:1, s:concat('<defs><g id=\"bg\">', cs_path('land', '', join(d, ' ')))} )
    ( from '$D/grhq/quebec-city-water.jsonl' | aggregate d:=collect(cs_d(geometry))
      | values {o:2, s:concat(cs_path('lake', '', join(d, ' ')), '</g>')} )
    ( from '$T/bands.bsup' | sort -r d | aggregate p:=collect(cs_path('', COL[f'd{d}'], cs_d(geometry)))
      | values {o:3, s:concat('<g id=\"bands\">', join(p, ''), '</g>')} )
    ( from '$D/sda/quebec-city.jsonl' | aggregate d:=collect(cs_d(geometry))
      | values {o:4, s:concat('<g id=\"fg\">', cs_path('lim', '', join(d, ' ')))} )
    ( from '$T/river.bsup' | values {o:5, s:concat(cs_path('river', '', cs_d(geometry)), '</g></defs>')} )
    ( values {o:6, s:concat(win(frame()),
          '<rect class=\"zoom\" x=\"', cs_n(cs_px_m(frame(), [inset().x0, inset().y1])[0]), '\" y=\"', cs_n(cs_px_m(frame(), [inset().x0, inset().y1])[1]),
          '\" width=\"', cs_n(frame().k * inset().w / inset().k), '\" height=\"', cs_n(frame().k * inset().h / inset().k), '\"/>',
          win(inset()),
          cs_text(inset().left + 6.0, inset().top + inset().h - 6.0, 'f halo', 'Inset: 1.5 km wide'))} )
    ( values {o:9, s:concat(
          cs_key(16.0, frame().top + frame().h + 24.0, '', COL.d10, '0–10 m'),
          cs_key(106.0, frame().top + frame().h + 24.0, '', COL.d50, '10–50 m'),
          cs_key(206.0, frame().top + frame().h + 24.0, '', COL.d100, '50–100 m'),
          cs_key(316.0, frame().top + frame().h + 24.0, '', COL.d250, '100–250 m'),
          cs_key(436.0, frame().top + frame().h + 24.0, '', COL.d500, '250–500 m'),
          cs_scale(frame(), 600.0, frame().top + frame().h + 24.0, 2000.0, '2 km'),
          cs_foot(16.0, frame().top + frame().h + 48.0, [
            'Hydrography: Géobase du réseau hydrographique du Québec (GRHQ), MRNF (Government of Québec), via Données Québec, CC BY 4.0.',
            'Boundaries: Découpages administratifs (SDA), MRNF (Government of Québec), via Données Québec, CC BY 4.0. Accessed 2026-12-25.']),
          '</svg>')} )
  | aggregate s:=collect(this) | values concat(
      cs_head(760, round(frame().top + frame().h + 82.0)::int64,
              'Riparian bands along the Rivière Saint-Charles',
              'Buffers of 10, 50, 100, 250 and 500 m around the river (geo_buffer), Québec City',
              '.river{fill:none;stroke:#1757ac;stroke-width:1;vector-effect:non-scaling-stroke}.zoom{fill:none;stroke:#191919;stroke-width:1}',
              '.river{stroke:#84b9f3}.zoom{stroke:#efefef}'),
      join([unnest s | sort o | values s], ''))"
