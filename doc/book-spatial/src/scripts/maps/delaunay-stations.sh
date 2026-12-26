#!/bin/sh
# usage: sh delaunay-stations.sh DATA OUTPUT.svg
# The map of geo_delaunay: the Delaunay triangles of the weather stations of the map of geo_krige, each filled with
# the mean of the July 2026 temperatures of its three corners (a triangulated irregular network, the simplest
# surface through the stations).
#   DATA  the repository's data/ (eccc/stations-2026-07.jsonl, sda/regions.jsonl)
# The stations are those of krige.sh: south of 50° N, at least 20 days of valid means, stations at the same place
# once with the mean of their means.  The triangles come from geo_delaunay in the box [-80, 44.5, -57, 50.5]; each is
# kept once.  The summary goes to stderr: the number of stations and of triangles.
set -eu
[ $# -eq 2 ] || { echo "usage: delaunay-stations.sh DATA OUTPUT.svg" >&2; exit 2; }
GEO_LIB=${GEO_LIB:-$(cd "$(dirname "$0")/../../lib" && pwd)}
. "$(dirname "$0")/../geo-lib.sh"
geo_work
geo_libs st-extra geo-voronoi
I="$I -I $H/card.spq"
D=$1 OUT=$2
ST="where days >= 20 and lat < 50.0 | aggregate v:=avg(t), sid:=min(sid) by lon, lat | values {sid, lon, lat, v}"

# 1. the stations, numbered in the order of their identifier, as layer st; their triangles, each once
run -o "$T/st.bsup" -c "$ST | sort sid | aggregate a:=collect(this) | unnest i:=_st_range(len(a)) with a
  | values {tid:i + 1, sid:a[i].sid, lon:a[i].lon, lat:a[i].lat, v:a[i].v}" "$D/eccc/stations-2026-07.jsonl"
"$S" db init -q "$T/lake"
for t in "key geo_knn_points" "key geo_knn_counts" "tid st"; do "$S" db -attach "$T/lake" create -q -orderby $t; done
"$S" db -attach "$T/lake" load -q -use st "$T/st.bsup"
# shellcheck disable=SC2086
"$S" db -attach "$T/lake" $I -o /dev/null -c "from st | values {layer:'st', tid, lon, lat} | geo_prepare_knn"
# shellcheck disable=SC2086
"$S" db -attach "$T/lake" $I -o "$T/tri.bsup" -c "from st | values {pid:tid, lon, lat} | geo_delaunay 'st', [-80.0, 44.5, -57.0, 50.5]
  | values [unnest [pid, a, b] | sort this] | sort this | uniq"
# 2. each triangle with its corners and the mean of their temperatures
run -o "$T/tris.bsup" -c "
  from '$T/tri.bsup' | aggregate a:=collect(this) | unnest i:=_st_range(len(a)) with a | values {t:i, c:a[i]}
  | unnest c with t | values {t, tid:this.c}
  | values {...this, side:'t'} | join (from '$T/st.bsup') as {x, s} on x.tid == s.tid
  | sort x.t, s.tid | aggregate p:=collect([s.lon, s.lat]), v:=avg(s.v) by t:=x.t
  | values {t, v, geometry:{type:'Polygon', coordinates:[[p[0], p[1], p[2], p[0]]]}}"
echo "stations: $(run -f line -c 'count()' "$T/st.bsup"), triangles: $(run -f line -c 'count()' "$T/tris.bsup")" >&2

# 3. the map, the classes of the map of geo_krige
run -f line -o "$OUT" -c "
  fn frame(): ( cs_frame_e({xmin:-830000.0, ymin:110000.0, xmax:520000.0, ymax:770000.0}, 728.0, 16.0, 58.0) )
  const COL = ['#fff1e0', '#fdd0a2', '#fdae6b', '#f3782b', '#c94a06', '#7f2704']
  const LAB = ['under 17', '17 to 18', '18 to 19', '19 to 20', '20 to 21', '21 °C or more']
  fn cls(v): ( v >= 21.0 ? 5 : v >= 20.0 ? 4 : v >= 19.0 ? 3 : v >= 18.0 ? 2 : v >= 17.0 ? 1 : 0 )
  fork
    ( from '$D/sda/regions.jsonl' | aggregate d:=collect(st_assvg_opts(st_snaptogrid(st_clipbybox2d(geometry, {xmin:-840000.0, ymin:100000.0, xmax:530000.0, ymax:780000.0}), 1500.0), 1, 0)) | values {o:1, s:cs_path('land', '', join(d, ' '))} )
    ( from '$T/tris.bsup' | values {k:cls(v), d:cs_d(geometry)} | aggregate d:=collect(d) by k
      | values {o:2 + k, s:cs_path('tri', COL[k], join(d, ' '))} )
    ( from '$D/sda/regions.jsonl' | aggregate d:=collect(st_assvg_opts(st_snaptogrid(st_clipbybox2d(geometry, {xmin:-840000.0, ymin:100000.0, xmax:530000.0, ymax:780000.0}), 1500.0), 1, 0)) | values {o:9, s:cs_path('lim', '', join(d, ' '))} )
    ( from '$T/st.bsup' | aggregate d:=collect(cs_dot('stn', cs_px(frame(), lon, lat), 2.6))
      | values {o:10, s:concat(cs_close(frame()), join(d, ''))} )
    ( from '$T/tris.bsup' | aggregate n:=count()
      | values {o:11, s:concat(
          cs_text(16.0, frame().top + frame().h + 24.0, '', 'Mean of the corners:'),
          cs_key(136.0, frame().top + frame().h + 24.0, '', COL[0], LAB[0]),
          cs_key(226.0, frame().top + frame().h + 24.0, '', COL[1], LAB[1]),
          cs_key(316.0, frame().top + frame().h + 24.0, '', COL[2], LAB[2]),
          cs_key(406.0, frame().top + frame().h + 24.0, '', COL[3], LAB[3]),
          cs_key(496.0, frame().top + frame().h + 24.0, '', COL[4], LAB[4]),
          cs_key(586.0, frame().top + frame().h + 24.0, '', COL[5], LAB[5]),
          cs_scale(frame(), 30.0, frame().top + frame().h - 14.0, 100000.0, '100 km'),
          cs_foot(16.0, frame().top + frame().h + 48.0, [
            f'{n} triangles of the weather stations (dots), the stations of the map of geo_krige; a triangle whose circumcentre lies outside the box is left out.',
            'Temperatures: Environment and Climate Change Canada, MSC GeoMet API (climate-monthly), monthly means of July 2026, under the ECCC',
            'Data Servers End-use Licence; not endorsed by ECCC. Accessed 2026-12-25.',
            'Limits: Découpages administratifs (SDA), MRNF (Government of Québec), via Données Québec, CC BY 4.0. Accessed 2026-12-25.']),
          '</svg>')} )
  | aggregate s:=collect(this) | values concat(
      cs_head(760, round(frame().top + frame().h + 107.0)::int64,
              'The weather stations of southern Québec, triangulated',
              'Delaunay triangles (geo_delaunay), each filled with the mean July 2026 temperature of its three stations',
              '.water{fill:#e6e6e1}.land{fill:#f7f7f4;stroke:none}.tri{stroke:#ffffff;stroke-width:.8;stroke-linejoin:round;vector-effect:non-scaling-stroke;fill-opacity:.9}.lim{stroke:#59606a;stroke-opacity:.6}.stn{fill:#1f2328;stroke:#ffffff;stroke-width:.8}',
              '.water{fill:#202020}.tri{stroke:#191919}.lim{stroke:#b4bac1}.stn{fill:#efefef;stroke:#191919}'),
      cs_open(frame(), 'm9'), join([unnest s | sort o | values s], ''))"
