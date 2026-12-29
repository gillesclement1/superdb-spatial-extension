#!/bin/sh
# usage: sh geodesic-regions.sh DATA OUTPUT.svg
# The map of spatial.geodesic, spatial.distance, spatial.distancesphere, spatial.azimuth and spatial.project: from the centre of the region of
# Montréal to those of Côte-Nord and of Nord-du-Québec, the geodesic (the shortest path on the WGS 84 ellipsoid) and
# the straight segment of the map, drawn in Québec Lambert (EPSG:32198) and in Web Mercator (EPSG:3857).
#   DATA  the repository's data/ (sda/regions.jsonl)
# A region is the one that contains a known point: Montréal (73.57 W, 45.50 N), Côte-Nord (Sept-Îles, 66.38 W,
# 50.21 N), Nord-du-Québec (75 W, 52 N); its centre is the centroid of its outline in Lambert (spatial.centroid), taken
# back to longitude and latitude.  The geodesic is drawn by 100 points at equal distances along it (spatial.project from
# Montréal, in the direction spatial.azimuth gives); the straight segment of each map by 200 points cut in the map's
# coordinates and taken back to longitude and latitude.  The gap is the largest distance from a point of the
# geodesic to that segment (spatial.distance), its excess the segment's length on the ground (spatial.length) less the
# geodesic's.  The summary goes to stderr.
set -eu
[ $# -eq 2 ] || { echo "usage: geodesic-regions.sh DATA OUTPUT.svg" >&2; exit 2; }
GEO_LIB=${GEO_LIB:-$(cd "$(dirname "$0")/../../lib" && pwd)}
. "$(dirname "$0")/../geo-lib.sh"
geo_work
geo_libs st-extra
I="$I -I $H/card.spq"
D=$1 OUT=$2

# 1. the three centres, then the two pairs: the geodesic and the straight segments of the two maps
run -o "$T/centres.bsup" -c "
  values {g:spatial.transform(geometry, 32198, 4326), c:spatial.transform(spatial.centroid(geometry), 32198, 4326)}
  | values spatial.contains(g, spatial.point(-73.57, 45.50)) ? {k:0, name:'Montréal', c}
         : spatial.contains(g, spatial.point(-66.38, 50.21)) ? {k:1, name:'Côte-Nord', c}
         : spatial.contains(g, spatial.point(-75.0, 52.0)) ? {k:2, name:'Nord-du-Québec', c} : null
  | where this is not null | sort k" "$D/sda/regions.jsonl"
run -o "$T/pairs.bsup" -c "
  fn seg(a, b, code, n): (
    {type:'LineString', coordinates:[unnest [{a:spatial.transform(a, 4326, code).coordinates, b:spatial.transform(b, 4326, code).coordinates, code, r:spatial._st_range(n + 1), n}]
      | unnest i:=r with a, b, code, n
      | values spatial.transform(spatial.point(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n), code, 4326).coordinates]}
  )
  fn geod(a, b, n): (
    {type:'LineString', coordinates:[unnest [{a, d:spatial.distance(a, b), z:spatial.azimuth(a, b), r:spatial._st_range(n + 1), n}]
      | unnest i:=r with a, d, z, n | values spatial.project(a, d * i / n, z).coordinates]}
  )
  fn gap(geo, line): ( [unnest [{p:geo.coordinates, line}] | unnest q:=p with line
                        | values spatial.distance(spatial.point(q[0], q[1]), line) | aggregate m:=max(this) | values m][0] )
  fn far(geo, line): ( [unnest [{p:geo.coordinates, line}] | unnest q:=p with line
                        | values {d:spatial.distance(spatial.point(q[0], q[1]), line), q} | sort -r d | head 1 | values spatial.point(q[0], q[1])][0] )
  from '$T/centres.bsup' | where k > 0 | values {...this, side:'b'}
  | join (from '$T/centres.bsup' | where k == 0) as {b, a} on true
  | values {k:b.k, name:b.name, a:a.c, b:b.c, d:spatial.distance(a.c, b.c), dsph:spatial.distancesphere(a.c, b.c),
            az:spatial.azimuth(a.c, b.c) * 180.0 / pi(), geo:geod(a.c, b.c, 100), lam:seg(a.c, b.c, 32198, 200), wm:seg(a.c, b.c, 3857, 200),
            mlam:spatial.distance(spatial.transform(a.c, 4326, 32198), spatial.transform(b.c, 4326, 32198)),
            mwm:spatial.distance(spatial.transform(a.c, 4326, 3857), spatial.transform(b.c, 4326, 3857))}
  | values {...this, glam:gap(geo, lam), gwm:gap(geo, wm), pwm:far(geo, wm), xlam:spatial.length(lam) - d, xwm:spatial.length(wm) - d,
            miss:spatial.distance(spatial.point(geo.coordinates[100][0], geo.coordinates[100][1]), b)}
  | sort k"
run -s -c "values {name, d_km:round(d) / 1000, sphere_km:round(dsph) / 1000, az:round(az * 10) / 10, end_m:round(miss * 1000) / 1000,
                   lambert:{gap_km:round(glam / 100) / 10, excess_m:round(xlam), map_km:round(mlam / 100) / 10},
                   mercator:{gap_km:round(gwm / 100) / 10, excess_m:round(xwm), map_km:round(mwm / 100) / 10}}" "$T/pairs.bsup" >&2

# 2. the map: Lambert on the left, Web Mercator on the right, the box 80 W to 60 W, 44.5 N to 57.5 N
EM=$(run -f line -c "
  values [spatial.transform(spatial.point(-80.0, 44.5), 4326, 3857).coordinates, spatial.transform(spatial.point(-60.0, 57.5), 4326, 3857).coordinates]
  | values f'{this[0][0]} {this[0][1]} {this[1][0]} {this[1][1]}'")
# shellcheck disable=SC2086
set -- $EM
run -f line -o "$OUT" -c "
  const BOX = [-80.0, 44.5, -60.0, 57.5]
  fn fl(): ( cs_frame(BOX, 356.0, 16.0, 80.0) )
  fn fm(): ( cs_frame_e({xmin:$1, ymin:$2, xmax:$3, ymax:$4}, 356.0, 388.0, 80.0) )
  fn bottom(): ( greatest(fl().top + fl().h, fm().top + fm().h) )
  fn wm(g): ( spatial.assvg_opts(spatial.transform(g, 4326, 3857), 1, 0) )
  fn lam(g): ( spatial.assvg_opts(spatial.transform(g, 4326, 32198), 1, 0) )
  fn pxm(p): ( cs_px_m(fm(), spatial.transform(p, 4326, 3857).coordinates) )
  fn pxl(p): ( cs_px_m(fl(), spatial.transform(p, 4326, 32198).coordinates) )
  -- the inset: 90 km of Web Mercator around the largest gap, 120 pixels wide, in the north-east of the right map
  fn fi(c): ( cs_frame_e({xmin:c[0] - 45000.0, ymin:c[1] - 45000.0, xmax:c[0] + 45000.0, ymax:c[1] + 45000.0}, 120.0, 612.0, 92.0) )
  fn cs_ibox(f, x0, y0, x1, y1): (
    concat('<rect class=\"ibox\" x=\"', cs_n(cs_px_m(f, [x0, y1])[0]), '\" y=\"', cs_n(cs_px_m(f, [x0, y1])[1]), '\" width=\"',
           cs_n(cs_px_m(f, [x1, y0])[0] - cs_px_m(f, [x0, y1])[0]), '\" height=\"', cs_n(cs_px_m(f, [x1, y0])[1] - cs_px_m(f, [x0, y1])[1]), '\"/>')
  )
  fn thou(x): ( x < 1000.0 ? f'{x}' : concat(thou(floor(x / 1000.0)), ',', f'{1000 + x::int64 % 1000}'[1:]) )
  fn km(x): ( concat(thou((round(x / 100.0)::int64 / 10)::float64), '.', f'{round(x / 100.0)::int64 % 10}') )
  fork
    ( from '$D/sda/regions.jsonl' | values spatial.snaptogrid(geometry, 3000.0)
      | aggregate d:=collect(spatial.assvg_opts(this, 1, 0))
      | values {o:1, s:concat(cs_open(fl(), 'g1'), cs_path('land', '', join(d, ' ')))} )
    ( from '$T/pairs.bsup' | aggregate d:=collect(concat(cs_path('str', '', lam(lam)), cs_path('geo', '', lam(geo))))
      | values {o:2, s:concat(join(d, ''), cs_close(fl()))} )
    ( from '$D/sda/regions.jsonl' | values spatial.snaptogrid(spatial.transform(spatial.transform(geometry, 32198, 4326), 4326, 3857), 4000.0)
      | aggregate d:=collect(spatial.assvg_opts(this, 1, 0))
      | values {o:3, s:concat(cs_open(fm(), 'g2'), cs_path('land', '', join(d, ' ')))} )
    ( from '$T/pairs.bsup' | aggregate d:=collect(concat(cs_path('str', '', wm(wm)), cs_path('geo', '', wm(geo))))
      | values {o:4, s:concat(join(d, ''), cs_close(fm()))} )
    ( from '$T/pairs.bsup' | where k == 1
      | values {f:fi(spatial.transform(pwm, 4326, 3857).coordinates), geo, wm, gwm}
      | values {o:7, s:concat(
          cs_ibox(fm(), f.x0, f.y1 - f.h / f.k, f.x0 + f.w / f.k, f.y1),
          '<rect class=\"bg\" x=\"', cs_n(f.left - 4.0), '\" y=\"', cs_n(f.top - 4.0), '\" width=\"', cs_n(f.w + 8.0), '\" height=\"',
          cs_n(f.h + 24.0), '\" rx=\"4\"/>', cs_open(f, 'g3'), cs_path('str', '', wm(wm)), cs_path('geo', '', wm(geo)), cs_close(f),
          cs_text(f.left, f.top + f.h + 15.0, 'f', f'The largest gap: {km(gwm)} km'))} )
    ( from '$T/centres.bsup'
      | aggregate d:=collect(concat(cs_dot('ctr', pxl(c), 3.5), cs_dot('ctr', pxm(c), 3.5),
                                    cs_text(pxl(c)[0] + 6.0, pxl(c)[1] + (k == 0 ? 14.0 : -6.0), 'lab halo', name),
                                    cs_text(pxm(c)[0] + 6.0, pxm(c)[1] + (k == 0 ? 14.0 : -6.0), 'lab halo', name)))
      | values {o:5, s:concat(join(d, ''),
                             cs_text(16.0, 72.0, 'h', 'Québec Lambert (EPSG:32198)'), cs_text(388.0, 72.0, 'h', 'Web Mercator (EPSG:3857)'))} )
    ( from '$T/pairs.bsup' | sort k
      | aggregate r:=collect(this)
      | values {o:8, s:concat(
          cs_key(16.0, bottom() + 28.0, 'kgeo', '', 'The geodesic: the shortest path on the ellipsoid (spatial.project along spatial.azimuth)'),
          cs_key(16.0, bottom() + 48.0, 'kstr', '', 'The straight segment of each map, taken back to the ground'),
          cs_text(16.0, bottom() + 76.0, 'b', f'Montréal to {r[0].name}: {km(r[0].d)} km on the ellipsoid (spatial.distance), {km(r[0].dsph)} km on the sphere (spatial.distancesphere)'),
          cs_text(28.0, bottom() + 93.0, '', f'Lambert: the straight segment passes up to {km(r[0].glam)} km from the geodesic, {round(r[0].xlam)::int64} m longer; measured on the map, {km(r[0].mlam)} km'),
          cs_text(28.0, bottom() + 110.0, '', f'Mercator: up to {km(r[0].gwm)} km from it, {km(r[0].xwm)} km longer on the ground; measured on the map, {km(r[0].mwm)} km'),
          cs_text(16.0, bottom() + 136.0, 'b', f'Montréal to {r[1].name}: {km(r[1].d)} km on the ellipsoid, {km(r[1].dsph)} km on the sphere; heading {round(r[1].az)::int64}°, almost due north'),
          cs_text(28.0, bottom() + 153.0, '', f'Almost along a meridian, itself a geodesic: both segments within {km(greatest(r[1].glam, r[1].gwm))} km of it; on the maps, {km(r[1].mlam)} and {km(r[1].mwm)} km'),
          cs_foot(16.0, bottom() + 180.0, [
            'Boundaries: Découpages administratifs (SDA), MRNF (Government of Québec), via Données Québec, CC BY 4.0. Accessed 2026-12-25.',
            'Generalised by the server (0.01°) and snapped to 500 m in Québec Lambert. A centre is the centroid of its region in Lambert.']),
          '</svg>')} )
  | aggregate s:=collect(this) | values concat(
      cs_head(760, round(bottom() + 208.0)::int64,
              'The straight line of a map is not the shortest path',
              'From the centre of Montréal to those of Côte-Nord and Nord-du-Québec: the geodesic and the straight segment of two maps',
              '.water{fill:#ecebe6}.h{font-size:11.5px;font-weight:600}.b{font-weight:600}.land{stroke:#b5bac0;stroke-width:0.5;vector-effect:non-scaling-stroke}.geo{fill:none;stroke:#c2255c;stroke-width:2.4;vector-effect:non-scaling-stroke}.str{fill:none;stroke:#191919;stroke-width:1.4;stroke-dasharray:5 3;vector-effect:non-scaling-stroke}.key.kgeo{fill:#c2255c;stroke:none}.key.kstr{fill:none;stroke:#191919;stroke-width:1.4;stroke-dasharray:4 2}.ctr{fill:#191919;stroke:#ffffff;stroke-width:1.5}.ibox{fill:none;stroke:#59606a;stroke-width:1;stroke-dasharray:3 2}',
              '.water{fill:#222220}.land{stroke:#4a4f55}.geo{stroke:#e64980}.str{stroke:#efefef}.key.kgeo{fill:#e64980}.key.kstr{stroke:#efefef}.ctr{fill:#ffffff;stroke:#191919}.ibox{stroke:#b4bac1}'),
      join([unnest s | sort o | values s], ''))"
