#!/bin/sh
# usage: sh flood-schools.sh DATA OUTPUT.svg
# The map of the st_* predicates: the schools around Maniwaki (MRC de La Vallée-de-la-Gatineau) inside a flood
# zone, within 100 m of one, or farther.
#   DATA  the repository's data/ (bdzi/maniwaki.jsonl, meq/maniwaki.jsonl, sda/maniwaki.jsonl,
#         grhq/maniwaki-water.jsonl)
# A school is in the MRC when one of its municipalities contains it (spatial.contains); it is in a flood zone when a
# zone contains it (spatial.contains), near one when it is within 100 m of a zone (spatial.dwithin, metres on the ellipsoid).
# The summary goes to stderr: the number of schools of each class.
set -eu
[ $# -eq 2 ] || { echo "usage: flood-schools.sh DATA OUTPUT.svg" >&2; exit 2; }
GEO_LIB=${GEO_LIB:-$(cd "$(dirname "$0")/../../lib" && pwd)}
. "$(dirname "$0")/../geo-lib.sh"
geo_work
geo_libs st-extra
I="$I -I $H/card.spq"
D=$1 OUT=$2

# 1. the schools of the MRC (code 83) in the box of the map, one row per school, its class
run -static -o "$T/schools.bsup" -c "
  SELECT s.lon, s.lat, s.level FROM '$D/meq/maniwaki.jsonl' AS s CROSS JOIN '$D/sda/maniwaki.jsonl' AS m
  WHERE m.mrc = '83' AND s.lon BETWEEN -76.03 AND -75.89 AND s.lat BETWEEN 46.35 AND 46.405
    AND spatial.contains(m.geometry, spatial.point(s.lon, s.lat))"
run -static -o "$T/class.bsup" -c "
  SELECT s.lon, s.lat, s.level,
         max(CASE WHEN spatial.contains(z.geometry, spatial.point(s.lon, s.lat)) THEN 1 ELSE 0 END) = 1 AS inside,
         max(CASE WHEN spatial.dwithin(z.geometry, spatial.point(s.lon, s.lat), 100.0) THEN 1 ELSE 0 END) = 1 AS near
  FROM '$T/schools.bsup' AS s CROSS JOIN '$D/bdzi/maniwaki.jsonl' AS z
  GROUP BY s.lon, s.lat, s.level"
run -s -c "values inside ? 'inside' : near ? 'within 100 m' : 'farther' | aggregate n:=count() by this | sort this" "$T/class.bsup" >&2

# 2. the map
run -f line -o "$OUT" -c "
  fn frame(): ( cs_frame([-76.03, 46.35, -75.89, 46.405], 728.0, 16.0, 58.0) )
  fork
    ( from '$D/sda/maniwaki.jsonl' | where not grep('aquatique', name) | aggregate d:=collect(cs_d(geometry))
      | values {o:1, s:cs_path('land', '', join(d, ' '))} )
    ( from '$D/grhq/maniwaki-water.jsonl' | aggregate d:=collect(cs_d(geometry))
      | values {o:2, s:cs_path('lake', '', join(d, ' '))} )
    ( from '$D/bdzi/maniwaki.jsonl' | aggregate d:=collect(cs_d(geometry)) by zone
      | values {o:zone == '20-100 years' ? 3 : 4, s:cs_path(zone == '20-100 years' ? 'z100' : 'z20', '', join(d, ' '))} )
    ( from '$D/sda/maniwaki.jsonl' | where not grep('aquatique', name) | aggregate d:=collect(cs_d(geometry))
      | values {o:5, s:cs_path('lim', '', join(d, ' '))} )
    ( from '$T/class.bsup' | values {k:inside ? 2 : near ? 1 : 0, p:cs_px(frame(), lon, lat)} | sort k
      | aggregate d:=collect(cs_dot(k == 2 ? 'in' : k == 1 ? 'near' : 'out', p, k == 0 ? 3.0 : 4.5))
      | values {o:7, s:concat(cs_close(frame()), join(d, ''))} )
    ( from '$T/class.bsup' | aggregate n:=count(), a:=sum(inside ? 1 : 0), b:=sum(near and not inside ? 1 : 0)
      | values {o:9, s:concat(
          cs_keydot(16.0, frame().top + frame().h + 24.0, 'in', f'In a flood zone: {a}'),
          cs_keydot(176.0, frame().top + frame().h + 24.0, 'near', f'Within 100 m of one: {b}'),
          cs_keydot(356.0, frame().top + frame().h + 24.0, 'out', f'Farther: {n - a - b}'),
          cs_key(16.0, frame().top + frame().h + 46.0, 'z20', '', 'Flood zone, 0–20 years'),
          cs_key(196.0, frame().top + frame().h + 46.0, 'z100', '', 'Flood zone, 20–100 years'),
          cs_key(396.0, frame().top + frame().h + 46.0, 'lim', '', 'Municipal limits'),
          cs_scale(frame(), 620.0, frame().top + frame().h + 24.0, 1000.0, '1 km'),
          cs_foot(16.0, frame().top + frame().h + 70.0, [
            'Flood zones: BDZI, MELCCFP (Government of Québec), via Données Québec, CC BY 4.0. Accessed 2026-12-25. Modified.',
            'Not the official regulatory flood map; not endorsed by the Government of Québec.',
            'Schools: Localisation des établissements d’enseignement du réseau scolaire au Québec, MEQ and MES, CC BY 4.0. Location and type only.',
            'Boundaries: SDA, MRNF; hydrography: GRHQ, MRNF (Government of Québec), via Données Québec, CC BY 4.0. Accessed 2026-12-25.']),
          '</svg>')} )
  | aggregate s:=collect(this) | values concat(
      cs_head(760, round(frame().top + frame().h + 128.0)::int64,
              'Schools and flood zones around Maniwaki',
              'Which schools lie in a flood zone (spatial.contains), or within 100 m of one (spatial.dwithin)?',
              '.water,.lake{fill:#e1e5e8}.lake{stroke:#b9c3cb}.z20{fill:#4a90d9;fill-opacity:.55}.z100{fill:#9dc8f7;fill-opacity:.6}.in{fill:#f47230;stroke:#ffffff;stroke-width:1.2}.near{fill:#6a4ce2;stroke:#ffffff;stroke-width:1.2}.out{fill:#8c8c8c;stroke:#ffffff;stroke-width:.8}.key.lim{fill:none}',
              '.water,.lake{fill:#2b3238}.lake{stroke:#3c454d}.z20{fill:#338ced}.z100{fill:#1b64be}.in{fill:#e76624;stroke:#191919}.near{fill:#9887ef;stroke:#191919}.out{fill:#8a8a8a;stroke:#191919}'),
      cs_open(frame(), 'm1'), join([unnest s | sort o | values s], ''))"
