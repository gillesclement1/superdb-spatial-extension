#!/bin/sh
# usage: sh krige.sh DATA OUTPUT.svg
# The map of geo_krige: the mean temperature of July 2026 in southern Québec, ordinary kriging of the monthly means
# of the stations of ECCC (MSC GeoMet, climate-monthly) at the centres of hexagons of 100 km².
#   DATA  the repository's data/ (eccc/stations-2026-07.jsonl, sda/regions.jsonl)
# The stations: those south of 50° N with at least 20 days of valid means; stations at the same place (several
# instruments of one site) count once, with the mean of their means.  The variogram: exponential, fitted on
# bins of 40 km up to 400 km (spatial.variogram, spatial.variogram_fit); the 30 nearest stations for each hexagon.
# Hexagons whose standard error is above 1.5 °C (far from every station) are left blank.
set -eu
[ $# -eq 2 ] || { echo "usage: krige.sh DATA OUTPUT.svg" >&2; exit 2; }
. "$(dirname "$0")/map-lib.sh"
geo_work
geo_libs geo-hex geo-scan geo-krige st-extra
I="$I -I $H/map-svg.spq"
D=$1 OUT=$2
ST="where days >= 20 and lat < 50.0 | aggregate v:=avg(t), tid:=min(sid) by lon, lat | values {tid, lon, lat, v}"

# 1. the variogram
M=$(run -s -c "$ST | spatial.variogram 32198, 400000.0, 40000.0 | spatial.variogram_fit 'Exp'
  | values {model, nugget, psill, range}" "$D/eccc/stations-2026-07.jsonl")
# 2. the hexagons of 100 km² in the regions of Québec, in the frame of the map; kriging at their centres
map_cells "$D/sda/regions.jsonl" 100.0 "$T/cells.bsup"
run -o "$T/krige.bsup" -c "
  fork
    ( from '$D/eccc/stations-2026-07.jsonl' | $ST )
    ( from '$T/cells.bsup' | values {cid:f'{c}_{r}', p:spatial.hex_center(c, r, 100.0)}
      | values {cid, lon:p[0], lat:p[1], xy:spatial.transform({type:'Point', coordinates:p}, 4326, 32198).coordinates}
      | where xy[0] > -840000.0 and xy[0] < 530000.0 and xy[1] < 710000.0 | values {cid, lon, lat} )
  | spatial.krige_points 32198, $M, 30, null
  | values {c:split(cid, '_')[0]::int64, r:split(cid, '_')[1]::int64, t:pred, sd:sqrt(var),
            class:sqrt(var) > 1.5 ? -1 : pred >= 21.0 ? 5 : pred >= 20.0 ? 4 : pred >= 19.0 ? 3 : pred >= 18.0 ? 2 : pred >= 17.0 ? 1 : 0}"
# 3. the map
run -f line -o "$OUT" -c "
  const COL = ['#fff1e0', '#fdd0a2', '#fdae6b', '#f3782b', '#c94a06', '#7f2704']
  const LAB = ['under 17', '17 to 18', '18 to 19', '19 to 20', '20 to 21', '21 °C or more']
  fn frame(): ( msvg_frame({xmin:-830000.0, ymin:110000.0, xmax:520000.0, ymax:700000.0}, 728.0, 58.0) )
  fn col(cc): ( cc < 0 ? '#d4d4d4' : COL[cc] )
  fork
    ( from '$T/krige.bsup' | where class >= 0 | aggregate d:=collect(msvg_d(spatial.transform(spatial.hex_polygon(c, r, 100.0), 4326, 32198))) by class
      | values {o:2, s:msvg_path('', col(class), join(d, ' '))} )
    ( from '$D/sda/regions.jsonl'
      | values spatial.snaptogrid(spatial.clipbybox2d(geometry, {xmin:-840000.0, ymin:100000.0, xmax:530000.0, ymax:710000.0}), 1500.0)
      | aggregate d:=collect(msvg_d(this))
      | values {o:4, s:msvg_path('lim', '', join(d, ' '))} )
    ( from '$D/eccc/stations-2026-07.jsonl' | $ST
      | values spatial.transform({type:'Point', coordinates:[lon, lat]}, 4326, 32198).coordinates
      | values f'<circle cx=\"{round(this[0])}\" cy=\"{round(0.0 - this[1])}\" r=\"{round(2.6 / frame().k)}\"/>'
      | aggregate d:=collect(this) | values {o:5, s:concat('<g fill=\"#1f2328\" stroke=\"#ffffff\" stroke-width=\"0.8\" vector-effect=\"non-scaling-stroke\">', join(d, ''), '</g>')} )
    ( from '$D/eccc/stations-2026-07.jsonl' | $ST | aggregate n:=count()
      | values {o:9, s:concat(
          msvg_close(),
          msvg_text(16.0, frame().top + frame().mh + 26.0, '', 'July mean:'),
          msvg_key(90.0, frame().top + frame().mh + 26.0, COL[0], LAB[0]),
          msvg_key(180.0, frame().top + frame().mh + 26.0, COL[1], LAB[1]),
          msvg_key(270.0, frame().top + frame().mh + 26.0, COL[2], LAB[2]),
          msvg_key(360.0, frame().top + frame().mh + 26.0, COL[3], LAB[3]),
          msvg_key(450.0, frame().top + frame().mh + 26.0, COL[4], LAB[4]),
          msvg_key(540.0, frame().top + frame().mh + 26.0, COL[5], LAB[5]),
          msvg_key(650.0, frame().top + frame().mh + 26.0, '#eeeeee', 'error > 1.5'),
          msvg_scalebar(frame(), 30.0, frame().top + frame().mh - 14.0, 100000.0, '100 km'),
          msvg_text(16.0, frame().top + frame().mh + 50.0, 'f',
            f'{n} stations (dots), monthly means; ordinary kriging, exponential variogram, 30 nearest stations, hexagons of 100 km².'),
          msvg_text(16.0, frame().top + frame().mh + 64.0, 'f',
            'Temperatures: ECCC, MSC GeoMet API (climate-monthly). Limits: Découpages administratifs (SDA), MRNF, CC BY 4.0.'),
          '</svg>')} )
    ( values {o:0, s:concat(msvg_head(760, (frame().top + frame().mh + 76.0)::int64,
                'Mean temperature of July 2026, southern Québec',
                'Ordinary kriging of the monthly means of the weather stations (spatial.krige_points)'), msvg_open_bg(frame(), 'out'))} )
  | sort o, s | values s"
