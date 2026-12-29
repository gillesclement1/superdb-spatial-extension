#!/bin/sh
# usage: sh ehs.sh DATA OUTPUT.svg
# The map of spatial.emerging_hotspots: motor vehicle thefts reported by the SPVM in Montréal, 2015 to 2025, per
# hexagon of 1 km² on land and per year; space-time Gi* with the six neighbours and the previous year (k = 1), 199
# permutations, threshold 0.05, classes of ArcGIS Pro.
#   DATA  the repository's data/ (spvm/hex-1km-year.jsonl, montreal/land.jsonl, montreal/admin.jsonl)
set -eu
[ $# -eq 2 ] || { echo "usage: ehs.sh DATA OUTPUT.svg" >&2; exit 2; }
. "$(dirname "$0")/map-lib.sh"
geo_work
geo_libs geo-hex geo-scan geo-emerging st-extra
I="$I -I $H/map-svg.spq"
D=$1 OUT=$2

# 1. the cube: every hexagon on land at every year, 0 when no theft
map_cells "$D/montreal/land.jsonl" 1.0 "$T/cells.bsup"
run -o "$T/cube.bsup" -c "
  fork
    ( from '$T/cells.bsup' | unnest t:=[2015,2016,2017,2018,2019,2020,2021,2022,2023,2024,2025] with c, r
      | values {c, r, t, n:0, land:true} )
    ( from '$D/spvm/hex-1km-year.jsonl' | values {c, r, t:year, n, land:false} )
  | aggregate v:=sum(n), land:=or(land) by c, r, t | where land
  | values {id:f'{c}_{r}', c, r, t, v}"
# 2. the weights, the emerging hot spots
map_lake
for t in "wid geo_weights" "id cube"; do "$S" db -attach "$L" create -q -orderby $t; done
"$S" db -attach "$L" load -q -use cube "$T/cube.bsup"
rundb -o /dev/null -c "from cube | where t == 2015 | values {id, geometry:spatial.hex_polygon(c, r, 1.0)}
  | spatial.weights_contig 'hex', true | load geo_weights"
rundb -o "$T/ehs.bsup" -c "from cube | values {id, t, v} | spatial.emerging_hotspots 'hex', 1, 199, 1, 0.05
  | values {c:split(id, '_')[0]::int64, r:split(id, '_')[1]::int64, tau, p_value, classification}"
# 3. the map: the classes found, in a fixed order
run -f line -o "$OUT" -c "
  const CLS = ['intensifying hotspot', 'persistent hotspot', 'consecutive hotspot', 'new hotspot', 'sporadic hotspot',
               'oscillating hotspot', 'diminishing hotspot', 'historical hotspot',
               'no pattern detected',
               'new coldspot', 'consecutive coldspot', 'sporadic coldspot', 'oscillating coldspot',
               'intensifying coldspot', 'persistent coldspot', 'diminishing coldspot', 'historical coldspot']
  const COL = ['#67001f', '#b2182b', '#e34a33', '#ffd23f', '#fdbb84', '#f4a582', '#c994c7', '#d8b98a',
               '#e1e1e1',
               '#d1e5f0', '#c6dbef', '#a6cde3', '#92c5de', '#053061', '#3d84c4', '#6baed6', '#b9b9d9']
  fn frame(): ( msvg_frame({xmin:-430500.0, ymin:170500.0, xmax:-385500.0, ymax:205000.0}, 728.0, 58.0) )
  fn cls_k(ckc): ( [unnest [{a:[0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16], q:ckc}] | unnest i:=a with q | where CLS[i] == q | values i][0] )
  fn rank_of(rko, rkarr): ( len([unnest [{a:rkarr, q:rko}] | unnest x:=a with q | where x < q]) )
  fn key_at(kai, kao): ( msvg_key(16.0 + (kai % 4) * 182.0, frame().top + frame().mh + 26.0 + (kai / 4) * 18.0, COL[kao], CLS[kao]) )
  fork
    ( from '$D/montreal/land.jsonl' | aggregate d:=collect(msvg_d(geometry))
      | values {o:1, s:msvg_path('land', '', join(d, ' '))} )
    ( from '$D/montreal/admin.jsonl' | aggregate d:=collect(msvg_d(geometry))
      | values {o:4, s:msvg_path('lim', '', join(d, ' '))} )
    ( from '$T/ehs.bsup' | values {...this, k:cls_k(classification)}
      | aggregate d:=collect(msvg_d(spatial.transform(spatial.hex_polygon(c, r, 1.0), 4326, 32198))) by k
      | values {o:2, s:msvg_path('cell', COL[k], join(d, ' '))} )
    ( from '$T/ehs.bsup' | values cls_k(classification)
      | aggregate ks:=union(this), n:=count() | values {ks:[unnest ks | sort this], n}
      | values {o:9, s:concat(
          msvg_close(),
          join([unnest [{a:ks}] | unnest x:=a with a | values key_at(rank_of(x, a), x)], ''),
          msvg_scalebar(frame(), 30.0, frame().top + frame().mh - 14.0, 5000.0, '5 km'),
          msvg_text(16.0, frame().top + frame().mh + 26.0 + ((len(ks) + 3) / 4) * 18.0 + 6.0, 'f',
            f'{n} hexagons of 1 km² on land, 2015 to 2025; space-time Gi* (6 neighbours, the previous year), 199 permutations, p ≤ 0.05.'),
          msvg_text(16.0, frame().top + frame().mh + 26.0 + ((len(ks) + 3) / 4) * 18.0 + 20.0, 'f',
            'Thefts: Actes criminels, SPVM, Ville de Montréal open data, CC BY 4.0. Limits: Ville de Montréal, CC BY 4.0.'),
          '</svg>'),
          h:frame().top + frame().mh + 26.0 + ((len(ks) + 3) / 4) * 18.0 + 32.0} )
    ( values {o:0, s:msvg_open(frame())} )
  | sort o, s
  | aggregate parts:=collect(s), h:=max(h)
  | values concat(msvg_head(760, h::int64, 'Emerging hot spots of motor vehicle thefts, Montréal',
                            'Trend of the hot spots, year by year, 2015 to 2025 (spatial.emerging_hotspots)'), join(parts, ''))"
