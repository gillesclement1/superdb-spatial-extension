#!/bin/sh
# usage: sh kde-bandwidths.sh DATA OUTPUT.svg
# The figure of the bandwidth on the page of spatial.kde: the density of the shops of OpenStreetMap in the centre of
# Montréal, quartic kernel, with three bandwidths side by side (250 m, 1 km, 3 km), at the centres of hexagons of
# 0.1 km² on land.
#   DATA  the repository's data/ (osm/hex-01ha.jsonl, montreal/land.jsonl, montreal/admin.jsonl)
# The shops come as counts per hexagon of 0.01 km², put back as that many points at the centre of their hexagon, as in
# kde.sh.  The classes are the same in the three panels; the peak of each panel (its densest centre, and its density)
# is the answer of the query.  The summary goes to stderr: for each bandwidth, the peak and where it is.
set -eu
[ $# -eq 2 ] || { echo "usage: kde-bandwidths.sh DATA OUTPUT.svg" >&2; exit 2; }
. "$(dirname "$0")/map-lib.sh"
geo_work
geo_libs geo-hex geo-scan geo-points st-extra
I="$I -I $H/map-svg.spq"
D=$1 OUT=$2
# the box of the panels, in Québec Lambert (EPSG:32198): from the Plateau to downtown
X0=-405000.0 Y0=176000.0 X1=-389000.0 Y1=188000.0

# 1. the shops, prepared for spatial.kde
map_lake
for t in "key geo_knn_points" "key geo_knn_counts" "c osm" "c cells"; do "$S" db -attach "$L" create -q -orderby $t; done
"$S" db -attach "$L" load -q -use osm "$D/osm/hex-01ha.jsonl"
rundb -o /dev/null -c "from osm
  | unnest k:=spatial.SEQ[0:n] with c, r
  | values {layer:'shops', tid:f'{c}_{r}_{k}', p:spatial.hex_center(c, r, 0.01)}
  | values {layer, tid, lon:p[0], lat:p[1]} | spatial.prepare_knn"
# 2. the hexagons of 0.1 km² on land whose centre is in the box, and the density at each for three bandwidths
map_cells "$D/montreal/land.jsonl" 0.1 "$T/all.bsup"
run -o "$T/cells.bsup" -c "
  values {c, r, q:spatial.transform(spatial.point(spatial.hex_center(c, r, 0.1)[0], spatial.hex_center(c, r, 0.1)[1]), 4326, 32198).coordinates}
  | where q[0] >= $X0 and q[0] <= $X1 and q[1] >= $Y0 and q[1] <= $Y1 | values {c, r}" "$T/all.bsup"
"$S" db -attach "$L" load -q -use cells "$T/cells.bsup"
for h in 250 1000 3000; do
  rundb -o "$T/kde-$h.bsup" -c "from cells | values {cid:f'{c}_{r}', p:spatial.hex_center(c, r, 0.1)}
    | values {cid, lon:p[0], lat:p[1]} | spatial.kde 'shops', $h.0
    | values {h:$h, c:split(cid, '_')[0]::int64, r:split(cid, '_')[1]::int64, density}"
done
run -o "$T/kde.bsup" -c "pass" "$T/kde-250.bsup" "$T/kde-1000.bsup" "$T/kde-3000.bsup"
run -o "$T/peak.bsup" -c "
  sort h, -density | aggregate top:=collect({c, r, density}) by h
  | values {h, c:top[0].c, r:top[0].r, density:top[0].density, p:spatial.hex_center(top[0].c, top[0].r, 0.1)}
  | sort h" "$T/kde.bsup"
run -s -c "values {h, peak:round(density), lon:round(p[0] * 1000) / 1000, lat:round(p[1] * 1000) / 1000}" "$T/peak.bsup" >&2

# 3. the figure: three panels of 232 pixels
run -f line -o "$OUT" -c "
  const COL = ['#f7f7f4', '#fdd8b5', '#fdae6b', '#f3782b', '#c94a06', '#7f2704']
  const LAB = ['under 25', '25 to 100', '100 to 200', '200 to 400', '400 to 800', '800 or more']
  const LEFT = [16.0, 260.0, 504.0]
  const HL = ['h = 250 m', 'h = 1 km', 'h = 3 km']
  fn fr(i): ( {k:232.0 / ($X1 - $X0), x0:$X0, y1:$Y1, top:84.0, left:LEFT[i], mw:232.0, mh:round(232.0 * ($Y1 - $Y0) / ($X1 - $X0))} )
  fn popen(i): (
    concat('<clipPath id=\"p', f'{i}', '\"><rect x=\"', msvg_num(fr(i).left), '\" y=\"84\" width=\"232\" height=\"', msvg_num(fr(i).mh),
           '\"/></clipPath><g clip-path=\"url(#p', f'{i}', ')\"><rect class=\"water\" x=\"', msvg_num(fr(i).left), '\" y=\"84\" width=\"232\" height=\"',
           msvg_num(fr(i).mh), '\"/><g transform=\"translate(', msvg_num(fr(i).left - fr(i).k * fr(i).x0), ' ', msvg_num(84.0 + fr(i).k * fr(i).y1),
           ') scale(', msvg_num(fr(i).k), ')\">'))
  fn cls(d): ( d >= 800.0 ? 5 : d >= 400.0 ? 4 : d >= 200.0 ? 3 : d >= 100.0 ? 2 : d >= 25.0 ? 1 : 0 )
  fork
    ( from '$D/montreal/land.jsonl' | aggregate d:=collect(msvg_d(geometry))
      | values {o:0.5, s:concat('<defs>', '<path id=\"land0\" class=\"land\" d=\"', join(d, ' '), '\"/>')} )
    ( from '$D/montreal/admin.jsonl' | aggregate d:=collect(msvg_d(geometry))
      | values {o:0.6, s:concat('<path id=\"lim0\" class=\"lim\" d=\"', join(d, ' '), '\"/>', '</defs>')} )
    ( from '$T/kde.bsup' | where cls(density) > 0
      | aggregate d:=collect(msvg_d(spatial.transform(spatial.hex_polygon(c, r, 0.1), 4326, 32198))) by h, k:=cls(density)
      | aggregate paths:=collect(msvg_path('', COL[k], join(d, ' '))) by h
      | join (from '$T/peak.bsup') as {kd, pk} on kd.h == pk.h
      | values {i:pk.h == 250 ? 0 : pk.h == 1000 ? 1 : 2, paths:kd.paths, pk}
      | values {o:i + 1.0, s:concat(popen(i), '<use href=\"#land0\"/>', join(paths, ''), '<use href=\"#lim0\"/>',
          '<circle class=\"pk\" cx=\"', msvg_num(spatial.transform(spatial.point(pk.p[0], pk.p[1]), 4326, 32198).coordinates[0]),
          '\" cy=\"', msvg_num(-st_transform(spatial.point(pk.p[0], pk.p[1]), 4326, 32198).coordinates[1]),
          '\" r=\"', msvg_num(4.0 / fr(i).k), '\"/>', msvg_close(),
          msvg_text(fr(i).left, 76.0, 'h', HL[i]),
          msvg_text(fr(i).left, 84.0 + fr(i).mh + 16.0, 'f', f'peak: {round(pk.density)::int64} shops per km²'))} )
    ( values {o:9.0, s:concat(
          msvg_text(16.0, 84.0 + fr(0).mh + 44.0, '', 'Shops per km²:'),
          msvg_key(110.0, 84.0 + fr(0).mh + 44.0, COL[0], LAB[0]),
          msvg_key(205.0, 84.0 + fr(0).mh + 44.0, COL[1], LAB[1]),
          msvg_key(305.0, 84.0 + fr(0).mh + 44.0, COL[2], LAB[2]),
          msvg_key(410.0, 84.0 + fr(0).mh + 44.0, COL[3], LAB[3]),
          msvg_key(515.0, 84.0 + fr(0).mh + 44.0, COL[4], LAB[4]),
          msvg_key(620.0, 84.0 + fr(0).mh + 44.0, COL[5], LAB[5]),
          msvg_scalebar(fr(0), 16.0, 84.0 + fr(0).mh + 68.0, 2000.0, '2 km'),
          msvg_text(110.0, 84.0 + fr(0).mh + 68.0, 'f', 'The dot marks the densest centre of each panel.  Hexagons of 0.1 km² on land; none drawn under 25.'),
          msvg_text(16.0, 84.0 + fr(0).mh + 88.0, 'f', '© OpenStreetMap contributors, ODbL 1.0. Limits: Ville de Montréal, CC BY 4.0.'),
          '</svg>')} )
    ( values {o:0.0, s:concat(msvg_head(760, (84.0 + fr(0).mh + 100.0)::int64,
                'One set of shops, three bandwidths',
                'Kernel density of the shops of OpenStreetMap in the centre of Montréal (spatial.kde), h = 250 m, 1 km, 3 km'),
                '<style>.h{font-weight:600}.pk{fill:#1f2328;stroke:#ffffff;stroke-width:1.5;vector-effect:non-scaling-stroke}</style>')} )
  | sort o | values s"
