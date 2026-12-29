#!/bin/sh
# usage: sh dbscan-shops.sh DATA OUTPUT.svg
# The map of spatial.dbscan: the shopping areas of Québec City, clusters of DBSCAN on the shops of OpenStreetMap.
#   DATA  the repository's data/ (osm/quebec-city-shops-hex.jsonl, sda/quebec-city.jsonl, grhq/quebec-city-water.jsonl)
# data/ holds counts only: each shop is placed at the centre of its hexagon of 0.01 km² (about 60 m across), one point
# per shop.  A shop is a core point when at least 10 shops lie within 200 m of it, itself included (spatial.dbscan
# 'shops', 200, 10); each cluster is drawn as the convex hull of its shops (spatial.convexhull).  The summary goes to
# stderr: the number of shops of each cluster, the largest first, and of the noise.
set -eu
[ $# -eq 2 ] || { echo "usage: dbscan-shops.sh DATA OUTPUT.svg" >&2; exit 2; }
GEO_LIB=${GEO_LIB:-$(cd "$(dirname "$0")/../../lib" && pwd)}
. "$(dirname "$0")/../geo-lib.sh"
geo_work
geo_libs st-extra geo-hex geo-knn geo-hull
I="$I -I $H/card.spq"
D=$1 OUT=$2

# 1. one point per shop, at the centre of its hexagon, numbered; the layer shops
run -o "$T/shops.bsup" -c "sort c, r | unnest k:=spatial._st_range(n) with c, r | values {c, r, p:spatial.hex_center(c, r, 0.01)}
  | aggregate a:=collect(this) | unnest i:=spatial._st_range(len(a)) with a
  | values {tid:i + 1, c:a[i].c, r:a[i].r, lon:a[i].p[0], lat:a[i].p[1]}" "$D/osm/quebec-city-shops-hex.jsonl"
"$S" db init -q "$T/lake"
for t in "key geo_knn_points" "key geo_knn_counts" "tid shops"; do "$S" db -attach "$T/lake" create -q -orderby $t; done
"$S" db -attach "$T/lake" load -q -use shops "$T/shops.bsup"
# shellcheck disable=SC2086
"$S" db -attach "$T/lake" $I -o /dev/null -c "from shops | values {layer:'shops', tid, lon, lat} | spatial.prepare_knn"
# 2. the clusters, then for each its shops, its hull and its rank by size
# shellcheck disable=SC2086
"$S" db -attach "$T/lake" $I -o "$T/db.bsup" -c "from shops | values {pid:tid, lon, lat} | spatial.dbscan 'shops', 200, 10"
run -o "$T/pts.bsup" -c "
  from '$T/db.bsup' | values {...this, side:'d'} | join (from '$T/shops.bsup') as {d, s} on d.pid == s.tid
  | values {cluster:d.cluster, c:s.c, r:s.r, lon:s.lon, lat:s.lat}"
run -o "$T/clusters.bsup" -c "where cluster is not null
  | aggregate n:=count(), cells:=union([c, r]), pts:=union([lon, lat]) by cluster
  | values {cluster, n, cells:len(cells), hull:len(pts) >= 3 ? spatial.convexhull({type:'MultiPoint', coordinates:[unnest pts]}) : null}
  | sort -r n, cluster | aggregate a:=collect(this) | unnest i:=spatial._st_range(len(a)) with a | values {...a[i], rank:i + 1}" "$T/pts.bsup"
run -s -c "aggregate n:=count() by cluster | sort -r n | values {cluster, shops:n}" "$T/pts.bsup" >&2
K=$(run -f line -c "count()" "$T/clusters.bsup")

# 3. the map
run -f line -o "$OUT" -c "
  fn frame(): ( cs_frame([-71.4, 46.74, -71.15, 46.88], 728.0, 16.0, 58.0) )
  fork
    ( from '$D/sda/quebec-city.jsonl' | aggregate d:=collect(cs_d(geometry)) | values {o:1, s:cs_path('land', '', join(d, ' '))} )
    ( from '$D/grhq/quebec-city-water.jsonl' | aggregate d:=collect(cs_d(geometry)) | values {o:2, s:cs_path('lake', '', join(d, ' '))} )
    ( from '$D/sda/quebec-city.jsonl' | aggregate d:=collect(cs_d(geometry)) | values {o:3, s:cs_path('lim', '', join(d, ' '))} )
    ( from '$T/clusters.bsup' | where hull is not null | aggregate d:=collect(cs_d(hull))
      | values {o:4, s:cs_path('hull', '', join(d, ' '))} )
    ( from '$T/pts.bsup' | values {k:cluster is null ? 0 : 1, c, r, lon, lat} | sort k, c, r | uniq
      | aggregate d:=collect(cs_dot(k == 0 ? 'noise' : 'in', cs_px(frame(), lon, lat), k == 0 ? 1.5 : 2.0))
      | values {o:7, s:concat(cs_close(frame()), join(d, ''))} )
    ( from '$T/clusters.bsup' | where n >= 20 | values {p:cs_px(frame(), spatial.centroid(hull).coordinates[0], spatial.centroid(hull).coordinates[1]), n, rank}
      | aggregate t:=collect(rank == 1 ? cs_text(p[0] - 16.0, p[1] + 10.0, 'lab halo end', f'{n} shops')
                                       : cs_text(p[0] + 10.0, p[1] - 8.0, 'lab halo', f'{n} shops'))
      | values {o:8, s:join(t, '')} )
    ( from '$T/pts.bsup' | aggregate n:=count(), noise:=sum(cluster is null ? 1 : 0)
      | values {o:9, s:concat(
          cs_key(16.0, frame().top + frame().h + 24.0, 'hull', '', 'Cluster ($K, convex hull; label: 20 shops or more)'),
          cs_keydot(316.0, frame().top + frame().h + 24.0, 'in', f'Shop in a cluster: {n - noise}'),
          cs_keydot(486.0, frame().top + frame().h + 24.0, 'noise', f'Noise: {noise}'),
          cs_scale(frame(), 630.0, frame().top + frame().h + 24.0, 2000.0, '2 km'),
          cs_foot(16.0, frame().top + frame().h + 48.0, [
            f'{n} shops (OpenStreetMap, shop=*), each at the centre of its hexagon of 0.01 km²; DBSCAN: at least 10 shops within 200 m make a core.',
            'Shops: © OpenStreetMap contributors, ODbL 1.0 (openstreetmap.org/copyright), via the Overpass API. Accessed 2026-12-25. Counts per hexagon only.',
            'Boundaries: SDA, MRNF; hydrography: GRHQ, MRNF (Government of Québec), via Données Québec, CC BY 4.0. Accessed 2026-12-25.']),
          '</svg>')} )
  | aggregate s:=collect(this) | values concat(
      cs_head(760, round(frame().top + frame().h + 94.0)::int64,
              'Shopping areas of Québec City',
              'Clusters of shops found by DBSCAN (spatial.dbscan, 200 m, 10 shops), without choosing their number',
              '.water,.lake{fill:#dce8f2}.lake{stroke:none}.hull{fill:#f47230;fill-opacity:.22;stroke:#d9480f;stroke-width:1.2;stroke-linejoin:round;vector-effect:non-scaling-stroke}.in{fill:#d9480f}.noise{fill:#8c8c8c}.key.hull{fill-opacity:.35}.end{text-anchor:end}',
              '.hull{fill:#e76624;fill-opacity:.28;stroke:#f0743d}.in{fill:#f0743d}.noise{fill:#7a7a7a}'),
      cs_open(frame(), 'm7'), join([unnest s | sort o | values s], ''))"
