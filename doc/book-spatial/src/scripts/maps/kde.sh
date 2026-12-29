#!/bin/sh
# usage: sh kde.sh DATA OUTPUT.svg
# The map of spatial.kde: the density of shops of OpenStreetMap in Montréal, quartic kernel of 1 km, at the centres of
# hexagons of 0.25 km² on land.
#   DATA  the repository's data/ (osm/hex-01ha.jsonl, montreal/land.jsonl, montreal/admin.jsonl)
# The shops come as counts per hexagon of 0.01 km² (about 60 m a side): each count is put back as that many points at
# the centre of its hexagon, a shift of at most 62 m, small beside the bandwidth.
set -eu
[ $# -eq 2 ] || { echo "usage: kde.sh DATA OUTPUT.svg" >&2; exit 2; }
. "$(dirname "$0")/map-lib.sh"
geo_work
geo_libs geo-hex geo-scan geo-points st-extra
I="$I -I $H/map-svg.spq"
D=$1 OUT=$2

# 1. the shops as a layer of points, prepared for spatial.kde
map_lake
for t in "key geo_knn_points" "key geo_knn_counts" "c osm"; do "$S" db -attach "$L" create -q -orderby $t; done
"$S" db -attach "$L" load -q -use osm "$D/osm/hex-01ha.jsonl"
rundb -o /dev/null -c "from osm
  | unnest k:=spatial.SEQ[0:n] with c, r
  | values {layer:'shops', tid:f'{c}_{r}_{k}', p:spatial.hex_center(c, r, 0.01)}
  | values {layer, tid, lon:p[0], lat:p[1]} | spatial.prepare_knn"
# 2. the density at the centres of the hexagons of 0.25 km² on land, h = 1,000 m
map_cells "$D/montreal/land.jsonl" 0.25 "$T/cells.bsup"
"$S" db -attach "$L" create -q -orderby c cells
"$S" db -attach "$L" load -q -use cells "$T/cells.bsup"
rundb -o "$T/kde.bsup" -c "from cells | values {cid:f'{c}_{r}', p:spatial.hex_center(c, r, 0.25)}
  | values {cid, lon:p[0], lat:p[1]} | spatial.kde 'shops', 1000.0
  | values {c:split(cid, '_')[0]::int64, r:split(cid, '_')[1]::int64, n, density,
            class:density >= 200.0 ? 5 : density >= 100.0 ? 4 : density >= 50.0 ? 3 : density >= 20.0 ? 2 : density >= 5.0 ? 1 : 0}"
# 3. the map
run -f line -o "$OUT" -c "
  const COL = ['#f7f7f4', '#fdd8b5', '#fdae6b', '#f3782b', '#c94a06', '#7f2704']
  const LAB = ['under 5', '5 to 20', '20 to 50', '50 to 100', '100 to 200', '200 or more']
  fn frame(): ( msvg_frame({xmin:-430500.0, ymin:170500.0, xmax:-385500.0, ymax:205000.0}, 728.0, 58.0) )
  fork
    ( from '$D/montreal/land.jsonl' | aggregate d:=collect(msvg_d(geometry))
      | values {o:1, s:msvg_path('land', '', join(d, ' '))} )
    ( from '$D/montreal/admin.jsonl' | aggregate d:=collect(msvg_d(geometry))
      | values {o:4, s:msvg_path('lim', '', join(d, ' '))} )
    ( from '$T/kde.bsup' | where class > 0 | aggregate d:=collect(msvg_d(spatial.transform(spatial.hex_polygon(c, r, 0.25), 4326, 32198))) by class
      | values {o:2, s:msvg_path('', COL[class], join(d, ' '))} )
    ( from '$D/osm/hex-01ha.jsonl' | aggregate n:=sum(n)
      | values {o:9, s:concat(
          msvg_close(),
          msvg_text(16.0, frame().top + frame().mh + 26.0, '', 'Shops per km²:'),
          msvg_key(110.0, frame().top + frame().mh + 26.0, COL[0], LAB[0]),
          msvg_key(205.0, frame().top + frame().mh + 26.0, COL[1], LAB[1]),
          msvg_key(300.0, frame().top + frame().mh + 26.0, COL[2], LAB[2]),
          msvg_key(400.0, frame().top + frame().mh + 26.0, COL[3], LAB[3]),
          msvg_key(505.0, frame().top + frame().mh + 26.0, COL[4], LAB[4]),
          msvg_key(610.0, frame().top + frame().mh + 26.0, COL[5], LAB[5]),
          msvg_scalebar(frame(), 30.0, frame().top + frame().mh - 14.0, 5000.0, '5 km'),
          msvg_text(16.0, frame().top + frame().mh + 50.0, 'f',
            f'{n} shops (shop=*), quartic kernel of 1 km, densities at the centres of hexagons of 0.25 km² on land (none drawn under 5).'),
          msvg_text(16.0, frame().top + frame().mh + 64.0, 'f',
            '© OpenStreetMap contributors, ODbL 1.0. Limits: Ville de Montréal, CC BY 4.0.'),
          '</svg>')} )
    ( values {o:0, s:concat(msvg_head(760, (frame().top + frame().mh + 76.0)::int64,
                'Density of shops, Montréal',
                'Kernel density of the points of OpenStreetMap tagged shop=* (spatial.kde)'), msvg_open(frame()))} )
  | sort o, s | values s"
