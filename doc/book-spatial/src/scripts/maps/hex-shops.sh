#!/bin/sh
# usage: sh hex-shops.sh DATA OUTPUT.svg
# The map of spatial.hex_bin: the shops of OpenStreetMap (shop=*) in the region of Montréal, counted per hexagon of
# 0.25 km².
#   DATA  the repository's data/ (osm/montreal-shops-hex.jsonl, sda/montreal.jsonl, grhq/montreal-water.jsonl)
# The counts were made by fetch-geometry.sh (spatial.hex_bin 0.25 on the shops inside the municipalities of the region);
# each hexagon is drawn by spatial.hex_polygon.  The summary goes to stderr.
set -eu
[ $# -eq 2 ] || { echo "usage: hex-shops.sh DATA OUTPUT.svg" >&2; exit 2; }
GEO_LIB=${GEO_LIB:-$(cd "$(dirname "$0")/../../lib" && pwd)}
. "$(dirname "$0")/../geo-lib.sh"
geo_libs st-extra geo-hex
I="$I -I $H/card.spq"
D=$1 OUT=$2

run -s -c "aggregate hexagons:=count(), shops:=sum(n), most:=max(n)" "$D/osm/montreal-shops-hex.jsonl" >&2

run -f line -o "$OUT" -c "
  fn frame(): ( cs_frame([-73.99, 45.395, -73.47, 45.71], 728.0, 16.0, 58.0) )
  const COL = ['#b6d5f8', '#84b9f3', '#519ced', '#2370cd', '#1757ac', '#0e3d7e']
  const LAB = ['1', '2–4', '5–9', '10–24', '25–49', '50 or more']
  fn cls(n): ( n >= 50 ? 5 : n >= 25 ? 4 : n >= 10 ? 3 : n >= 5 ? 2 : n >= 2 ? 1 : 0 )
  fork
    ( from '$D/sda/montreal.jsonl' | aggregate d:=collect(cs_d(geometry))
      | values {o:1, s:cs_path('land', '', join(d, ' '))} )
    ( from '$D/grhq/montreal-water.jsonl' | aggregate d:=collect(cs_d(geometry))
      | values {o:2, s:cs_path('lake', '', join(d, ' '))} )
    ( from '$D/osm/montreal-shops-hex.jsonl' | values {k:cls(n), d:cs_d(spatial.hex_polygon(c, r, 0.25))}
      | aggregate d:=collect(d) by k
      | values {o:3 + k, s:cs_path('hex', COL[k], join(d, ' '))} )
    ( from '$D/sda/montreal.jsonl' | aggregate d:=collect(cs_d(geometry))
      | values {o:10, s:concat(cs_path('lim', '', join(d, ' ')), cs_close(frame()))} )
    ( from '$D/osm/montreal-shops-hex.jsonl' | aggregate h:=count(), n:=sum(n)
      | values {o:11, s:concat(
          join([unnest [0, 1, 2, 3, 4, 5] | values cs_key(16.0 + 84.0 * this, frame().top + frame().h + 24.0, '', COL[this], LAB[this])], ''),
          cs_scale(frame(), 600.0, frame().top + frame().h + 24.0, 5000.0, '5 km'),
          cs_text(16.0, frame().top + frame().h + 46.0, '', f'{n} shops in {h} hexagons of 0.25 km² (empty hexagons not drawn).'),
          cs_foot(16.0, frame().top + frame().h + 68.0, [
            'Map data from OpenStreetMap, © OpenStreetMap contributors, available under the Open Database License (ODbL) 1.0.',
            'Extracted 2026-12-25. The derived dataset in data/osm/ is licensed under the ODbL 1.0.',
            'Boundaries: SDA, MRNF; hydrography: GRHQ, MRNF (Government of Québec), via Données Québec, CC BY 4.0. Accessed 2026-12-25.']),
          '</svg>')} )
  | aggregate s:=collect(this) | values concat(
      cs_head(760, round(frame().top + frame().h + 112.0)::int64,
              'Shops of OpenStreetMap per hexagon, Montréal',
              'Shops (shop=*) counted in hexagons of 0.25 km² (spatial.hex_bin), the region of Montréal',
              '.water{fill:#e6e6e1}.lake{fill:#dce8f2}.hex{stroke:#ffffff;stroke-width:.3;vector-effect:non-scaling-stroke}',
              '.water{fill:#202020}.lake{fill:#1f3140}.hex{stroke:#191919}'),
      cs_open(frame(), 'm5'), join([unnest s | sort o | values s], ''))"
