#!/bin/sh
# usage: sh gi.sh DATA OUTPUT.svg
# The map of spatial.gi: hot and cold spots of contaminated sites in Montréal, Gi* on hexagons of 1 km².
#   DATA  the repository's data/ (gtc/hex-1km.jsonl, montreal/land.jsonl, montreal/admin.jsonl)
# The hexagons are those whose centre is on land (spatial.scan of the land on the grid of geo_hex), with 0 when no site
# falls in them; the weights are the six neighbours of each hexagon (spatial.weights_contig, queen), binary.
set -eu
[ $# -eq 2 ] || { echo "usage: gi.sh DATA OUTPUT.svg" >&2; exit 2; }
. "$(dirname "$0")/map-lib.sh"
geo_work
geo_libs geo-hex geo-scan geo-stats st-extra
I="$I -I $H/map-svg.spq"
D=$1 OUT=$2

# 1. the hexagons of 1 km² on land
map_cells "$D/montreal/land.jsonl" 1.0 "$T/cells.bsup"
# 2. the number of sites of each hexagon, 0 when none
run -o "$T/hex.bsup" -c "
  fork
    ( from '$T/cells.bsup' | values {c, r, n:0, land:true} )
    ( from '$D/gtc/hex-1km.jsonl' | values {c, r, n, land:false} )
  | aggregate v:=sum(n), land:=or(land) by c, r | where land
  | values {id:f'{c}_{r}', c, r, v}"
# 3. the weights, Gi*
map_lake
"$S" db -attach "$L" create -q -orderby wid geo_weights
"$S" db -attach "$L" create -q -orderby id hex
"$S" db -attach "$L" load -q -use hex "$T/hex.bsup"
rundb -o /dev/null -c "from hex | values {id, geometry:spatial.hex_polygon(c, r, 1.0)}
  | spatial.weights_contig 'hex', true | load geo_weights"
rundb -o "$T/gi.bsup" -c "from hex | values {id, v} | spatial.gi_star 'hex'
  | join (from hex) as {g, h} on g.id == h.id
  | values {c:h.c, r:h.r, v:h.v, z:g.z,
            class:g.z >= 2.58 ? 6 : g.z >= 1.96 ? 5 : g.z >= 1.65 ? 4 : g.z <= -2.58 ? 0 : g.z <= -1.96 ? 1 : g.z <= -1.65 ? 2 : 3}"
# 4. the map
run -f line -o "$OUT" -c "
  const COL = ['#2166ac', '#67a9cf', '#c6dbef', '#e1e1e1', '#fcc5ae', '#ef8a62', '#b2182b']
  const LAB = ['Cold 99 %', 'Cold 95 %', 'Cold 90 %', 'Not significant', 'Hot 90 %', 'Hot 95 %', 'Hot 99 %']
  fn frame(): ( msvg_frame({xmin:-430500.0, ymin:170500.0, xmax:-385500.0, ymax:205000.0}, 728.0, 58.0) )
  fork
    ( from '$D/montreal/land.jsonl' | aggregate d:=collect(msvg_d(geometry))
      | values {o:1, s:msvg_path('land', '', join(d, ' '))} )
    ( from '$D/montreal/admin.jsonl' | aggregate d:=collect(msvg_d(geometry))
      | values {o:4, s:msvg_path('lim', '', join(d, ' '))} )
    ( from '$T/gi.bsup' | aggregate d:=collect(msvg_d(spatial.transform(spatial.hex_polygon(c, r, 1.0), 4326, 32198))) by class
      | values {o:2, s:msvg_path('cell', COL[class], join(d, ' '))} )
    ( from '$T/gi.bsup' | aggregate n:=count()
      | values {o:9, s:concat(
          msvg_close(),
          msvg_key(16.0, frame().top + frame().mh + 26.0, COL[0], LAB[0]),
          msvg_key(116.0, frame().top + frame().mh + 26.0, COL[1], LAB[1]),
          msvg_key(216.0, frame().top + frame().mh + 26.0, COL[2], LAB[2]),
          msvg_key(316.0, frame().top + frame().mh + 26.0, COL[3], LAB[3]),
          msvg_key(446.0, frame().top + frame().mh + 26.0, COL[4], LAB[4]),
          msvg_key(546.0, frame().top + frame().mh + 26.0, COL[5], LAB[5]),
          msvg_key(646.0, frame().top + frame().mh + 26.0, COL[6], LAB[6]),
          msvg_scalebar(frame(), 30.0, frame().top + frame().mh - 14.0, 5000.0, '5 km'),
          msvg_text(16.0, frame().top + frame().mh + 50.0, 'f',
            f'{n} hexagons of 1 km² on land; Gi* of the number of sites, binary weights of the 6 neighbours, the hexagon included.'),
          msvg_text(16.0, frame().top + frame().mh + 64.0, 'f',
            'Sites: Répertoire des terrains contaminés (GTC), MELCCFP, via Données Québec, CC BY 4.0. Limits: Ville de Montréal, CC BY 4.0.'),
          '</svg>')} )
    ( values {o:0, s:concat(msvg_head(760, (frame().top + frame().mh + 76.0)::int64,
                'Hot and cold spots of contaminated sites, Montréal',
                'Getis-Ord Gi* on hexagons of 1 km² (spatial.gi_star)'), msvg_open(frame()))} )
  | sort o, s | values s"
