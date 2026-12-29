#!/bin/sh
# usage: sh projections-regions.sh DATA OUTPUT.svg
# The map of spatial.transform and spatial.areas: the administrative regions of Québec drawn three ways, longitude and latitude
# taken as x and y, Web Mercator (EPSG:3857) and Québec Lambert (EPSG:32198), with three circles of 200 km on the
# ground (Tissot's indicatrices) at 46, 52 and 58 degrees north, and the area of Nord-du-Québec in each.
#   DATA  the repository's data/ (sda/regions.jsonl)
# Nord-du-Québec is the region that contains the point 75 W, 52 N.  A circle is the ring of 72 points at 200 km from
# its centre (spatial.project, every 5 degrees of azimuth).  The areas: on the WGS 84 ellipsoid (spatial.area of the longitude
# and latitude), and planar in each projection (spatial.area of projected coordinates is planar, in their units).  The
# summary goes to stderr: the areas of Nord-du-Québec and of the circles.
set -eu
[ $# -eq 2 ] || { echo "usage: projections-regions.sh DATA OUTPUT.svg" >&2; exit 2; }
GEO_LIB=${GEO_LIB:-$(cd "$(dirname "$0")/../../lib" && pwd)}
. "$(dirname "$0")/../geo-lib.sh"
geo_work
geo_libs st-extra
I="$I -I $H/card.spq"
D=$1 OUT=$2

# 1. the regions and the circles in the three systems: ll (degrees), wm (Web Mercator), lam (Québec Lambert); the
# geometries drawn are snapped to a grid of about 2 km (display only: the areas are of the outlines of data/)
run -o "$T/regions.bsup" -c "
  values {g:spatial.transform(geometry, 32198, 4326), lam:geometry}
  | values {nord:spatial.contains(g, spatial.point(-75.0, 52.0)), g, lam}
  | values {nord, g, wm:spatial.transform(g, 4326, 3857), lam}" "$D/sda/regions.jsonl"
run -o "$T/circles.bsup" -c "
  values 46.0, 52.0, 58.0
  | values {lat:this, ring:[unnest [{lat:this, a:spatial._st_range(73)}] | unnest i:=a with lat
                            | values spatial.project(spatial.point(-72.0, lat), 200000.0, (i % 72) * 5.0 * pi() / 180.0).coordinates]}
  | values {lat, g:{type:'Polygon', coordinates:[ring]}}
  | values {lat, g, wm:spatial.transform(g, 4326, 3857), lam:spatial.transform(g, 4326, 32198)}"
run -o "$T/areas.bsup" -c "
  fork
    ( from '$T/regions.bsup' | where nord
      | values {what:'nord', ell:spatial.area(g), wm:spatial.area(wm), lam:spatial.area(lam), deg2:spatial.area(spatial.scale(g, 1000.0, 1000.0)) / 1e6} )
    ( from '$T/circles.bsup' | values {what:f'circle {lat}', ell:spatial.area(g), wm:spatial.area(wm), lam:spatial.area(lam),
                                       deg2:spatial.area(spatial.scale(g, 1000.0, 1000.0)) / 1e6} )
  | values {...this, rwm:wm / ell, rlam:lam / ell} | sort what"
run -o "$T/degree.bsup" -c "values 46.0, 58.0 | values {lat:this, km:spatial.geodesic(-72.0, this, -71.0, this) / 1000.0}"
run -s -c "values {what, ell_km2:round(ell / 1e6), wm_km2:round(wm / 1e6), lam_km2:round(lam / 1e6), deg2:round(deg2 * 100) / 100,
                   rwm:round(rwm * 100) / 100, rlam:round(rlam * 1000) / 1000}" "$T/areas.bsup" >&2
run -s -c "values {lat, km:round(km * 10) / 10}" "$T/degree.bsup" >&2

# 2. the extent of each panel (the regions and the circles), for the frames
EX=$(run -f line -c "
  fork (from '$T/regions.bsup' | values {g, wm, lam}) (from '$T/circles.bsup' | values {g, wm, lam})
  | aggregate a1:=collect(g), a2:=collect(wm), a3:=collect(lam)
  | values {e1:spatial.extent(a1), e2:spatial.extent(a2), e3:spatial.extent(a3)}
  | values f'{e1.xmin} {e1.ymin} {e1.xmax} {e1.ymax} {e2.xmin} {e2.ymin} {e2.xmax} {e2.ymax} {e3.xmin} {e3.ymin} {e3.xmax} {e3.ymax}'")
# shellcheck disable=SC2086
set -- $EX

# 3. the map: three panels side by side, 232 pixels wide, the legend under them; each region one path (snapped to
# half a pixel or so: 0.05 degree, 5 km in Web Mercator, 4 km in Lambert)
run -f line -o "$OUT" -c "
  fn f1(): ( cs_frame_e({xmin:$1, ymin:$2, xmax:$3, ymax:$4}, 232.0, 16.0, 80.0) )
  fn f2(): ( cs_frame_e({xmin:$5, ymin:$6, xmax:$7, ymax:$8}, 232.0, 264.0, 80.0) )
  fn f3(): ( cs_frame_e({xmin:$9, ymin:${10}, xmax:${11}, ymax:${12}}, 232.0, 512.0, 80.0) )
  fn bottom(): ( greatest(f1().top + f1().h, f2().top + f2().h, f3().top + f3().h) )
  fn dd(g): ( spatial.assvg_opts(spatial.snaptogrid(g, 0.05), 1, 2) )
  fn dm(g, s): ( spatial.assvg_opts(spatial.snaptogrid(g, s), 1, 0) )
  fn n0(x): ( f'{round(x)::int64}' )
  fn thou(x): ( x < 1000.0 ? n0(x) : concat(thou(floor(x / 1000.0)), ',', f'{1000 + round(x)::int64 % 1000}'[1:]) )
  fn d3(x): ( concat(f'{round(x * 1000.0)::int64 / 1000}', '.', f'{1000 + round(x * 1000.0)::int64 % 1000}'[1:]) )
  fn d2(x): ( concat(f'{round(x * 100.0)::int64 / 100}', '.', f'{100 + round(x * 100.0)::int64 % 100}'[1:]) )
  fn panel(f, id, a, n, c): ( concat(cs_open(f, id), cs_path('land', '', join(a, ' ')), cs_path('nord', '', join(n, ' ')),
                                     cs_path('tis', '', join(c, ' ')), cs_close(f)) )
  fork
    ( from '$T/regions.bsup' | aggregate a:=collect(nord ? '' : dd(g)), n:=collect(nord ? dd(g) : '')
      | values {o:1, a, n} | join (from '$T/circles.bsup' | aggregate c:=collect(spatial.assvg_opts(g, 1, 3)) | values {o:1, c}) as {r, t} on r.o == t.o
      | values {o:1, s:panel(f1(), 'p1', r.a, r.n, t.c)} )
    ( from '$T/regions.bsup' | aggregate a:=collect(nord ? '' : dm(wm, 5000.0)), n:=collect(nord ? dm(wm, 5000.0) : '')
      | values {o:2, a, n} | join (from '$T/circles.bsup' | aggregate c:=collect(spatial.assvg_opts(wm, 1, 0)) | values {o:2, c}) as {r, t} on r.o == t.o
      | values {o:2, s:panel(f2(), 'p2', r.a, r.n, t.c)} )
    ( from '$T/regions.bsup' | aggregate a:=collect(nord ? '' : dm(lam, 4000.0)), n:=collect(nord ? dm(lam, 4000.0) : '')
      | values {o:3, a, n} | join (from '$T/circles.bsup' | aggregate c:=collect(spatial.assvg_opts(lam, 1, 0)) | values {o:3, c}) as {r, t} on r.o == t.o
      | values {o:3, s:panel(f3(), 'p3', r.a, r.n, t.c)} )
    ( values {o:7, s:concat(
          cs_text(16.0, 72.0, 'h', 'Longitude and latitude as x and y'),
          cs_text(264.0, 72.0, 'h', 'Web Mercator (EPSG:3857)'),
          cs_text(512.0, 72.0, 'h', 'Québec Lambert (EPSG:32198)'))} )
    ( from '$T/areas.bsup' | aggregate n:=any(what == 'nord' ? this : null), c46:=any(what == 'circle 46' ? this : null),
                                        c52:=any(what == 'circle 52' ? this : null), c58:=any(what == 'circle 58' ? this : null)
      | values {o:8, n, c46, c52, c58}
      | join (from '$T/degree.bsup' | aggregate k46:=any(lat == 46.0 ? km : null), k58:=any(lat == 58.0 ? km : null) | values {o:8, k46, k58}) as {a, k} on a.o == k.o
      | values {o:8, s:concat(
          cs_key(16.0, bottom() + 28.0, 'nord', '', 'Nord-du-Québec, one outline measured four ways:'),
          cs_text(36.0, bottom() + 46.0, '', f'on the WGS 84 ellipsoid (spatial.area): {thou(a.n.ell / 1e6)} km²'),
          cs_text(36.0, bottom() + 62.0, '', f'planar in Québec Lambert: {thou(a.n.lam / 1e6)} km² ({round((a.n.rlam - 1.0) * 1000.0) / 10.0} %)'),
          cs_text(36.0, bottom() + 78.0, '', f'planar in Web Mercator: {thou(a.n.wm / 1e6)} km² (× {round(a.n.rwm * 10.0) / 10.0})'),
          cs_text(36.0, bottom() + 94.0, '', f'longitude × latitude: {n0(a.n.deg2)} square degrees, not an area'),
          cs_key(400.0, bottom() + 28.0, 'tis', '', f'Circles of 200 km on the ground, {thou(a.c46.ell / 1e6)} km² each,'),
          cs_text(420.0, bottom() + 46.0, '', 'at 46°, 52° and 58° N (spatial.project); their drawn area:'),
          cs_text(420.0, bottom() + 62.0, '', f'Web Mercator × {d2(a.c46.rwm)}, × {d2(a.c52.rwm)}, × {d2(a.c58.rwm)}'),
          cs_text(420.0, bottom() + 78.0, '', f'Québec Lambert × {d3(a.c46.rlam)}, × {d3(a.c52.rlam)}, × {d3(a.c58.rlam)}'),
          cs_text(420.0, bottom() + 94.0, '', f'1° of longitude: {round(k.k46 * 10.0) / 10.0} km at 46° N, {round(k.k58 * 10.0) / 10.0} km at 58° N'),
          cs_foot(16.0, bottom() + 122.0, [
            'Boundaries: Découpages administratifs (SDA), MRNF (Government of Québec), via Données Québec, CC BY 4.0. Accessed 2026-12-25.',
            'Generalised by the server (0.01°) and snapped to 500 m in Québec Lambert; drawn snapped to about half a pixel.']),
          '</svg>')} )
  | aggregate s:=collect(this) | values concat(
      cs_head(760, round(bottom() + 150.0)::int64,
              'One Québec, three maps: degrees are not metres',
              'The administrative regions and circles of 200 km in three coordinate systems (spatial.transform, spatial.area)',
              '.water{fill:#ecebe6}.h{font-size:11.5px;font-weight:600}.land{stroke:#8f959c;stroke-width:0.6;vector-effect:non-scaling-stroke}.nord{fill:#f2c48d;stroke:#8f959c;stroke-width:0.6;vector-effect:non-scaling-stroke}.key.nord{stroke:#8c959f}.tis{fill:#c2255c;fill-opacity:.25;stroke:#c2255c;stroke-width:1.2;vector-effect:non-scaling-stroke}',
              '.water{fill:#222220}.land{stroke:#6b7178}.nord{fill:#7a5a2e;stroke:#6b7178}.tis{fill:#e64980;stroke:#e64980}'),
      join([unnest s | sort o | values s], ''))"
