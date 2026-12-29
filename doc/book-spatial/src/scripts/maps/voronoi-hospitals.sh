#!/bin/sh
# usage: sh voronoi-hospitals.sh DATA OUTPUT.svg
# The map of spatial.voronoi: the zone nearest to each public general hospital of Bas-Saint-Laurent, cut by the limit
# of the region.
#   DATA  the repository's data/ (msss/bas-saint-laurent.jsonl, sda/bas-saint-laurent.jsonl,
#         sda/bas-saint-laurent-region.jsonl)
# The Voronoi cells (spatial.voronoi, distances in Québec Lambert, as the crow flies, not by road) are cut by the land
# of the region: the region minus its part of the estuary (its TNO aquatique), with scripts/geo-overlay.sh difference,
# then intersection.  The summary goes to stderr: the area of each zone.
set -eu
[ $# -eq 2 ] || { echo "usage: voronoi-hospitals.sh DATA OUTPUT.svg" >&2; exit 2; }
GEO_LIB=${GEO_LIB:-$(cd "$(dirname "$0")/../../lib" && pwd)}
. "$(dirname "$0")/../geo-lib.sh"
geo_work
geo_libs st-extra geo-voronoi
I="$I -I $H/card.spq"
D=$1 OUT=$2

# 1. the hospitals as layer hosp, then their cells in a box around the region
run -o "$T/hosp.bsup" -c "sort name | values {name, lon, lat} | aggregate a:=collect(this)
    | unnest i:=spatial._st_range(len(a)) with a | values {tid:i + 1, name:a[i].name, lon:a[i].lon, lat:a[i].lat}" "$D/msss/bas-saint-laurent.jsonl"
"$S" db init -q "$T/lake"
for t in "key geo_knn_points" "key geo_knn_counts" "tid hosp"; do "$S" db -attach "$T/lake" create -q -orderby $t; done
"$S" db -attach "$T/lake" load -q -use hosp "$T/hosp.bsup"
# shellcheck disable=SC2086
"$S" db -attach "$T/lake" $I -o /dev/null -c "from hosp | values {layer:'hosp', tid, lon, lat} | spatial.prepare_knn"
# shellcheck disable=SC2086
"$S" db -attach "$T/lake" $I -o "$T/cells.bsup" -c "from hosp | values {pid:tid, lon, lat}
  | spatial.voronoi 'hosp', [-71.0, 46.5, -65.0, 49.8], 0 | values {fid:pid, geometry}"
# 2. the cells cut by the region
run -o "$T/reg.bsup" -c "values {fid:1, geometry}" "$D/sda/bas-saint-laurent-region.jsonl"
run -o "$T/estuary.bsup" -c "where region == '01' and water | values {fid, geometry}" "$D/sda/bas-saint-laurent.jsonl"
SUPER="$S" GEO_LIB="$P" sh "$H/../geo-overlay.sh" difference "$T/reg.bsup" "$T/estuary.bsup" "$T/land.bsup" 2> /dev/null
run -o "$T/region.bsup" -c "values {fid:1, geometry}" "$T/land.bsup"
SUPER="$S" GEO_LIB="$P" sh "$H/../geo-overlay.sh" intersection "$T/cells.bsup" "$T/region.bsup" "$T/zones.bsup" 2> /dev/null
run -o "$T/zh.bsup" -c "
  from '$T/zones.bsup' | values {...this, side:'z'}
  | join (from '$T/hosp.bsup') as {z, h} on z.a == h.tid
  | values {tid:h.tid, name:h.name, lon:h.lon, lat:h.lat, km2:spatial.area(z.geometry) / 1e6, geometry:z.geometry}"
run -s -c "sort -r km2 | values {name, km2:round(km2)}" "$T/zh.bsup" >&2

# 3. the map: each zone shaded by its area, its hospital labelled
run -f line -o "$OUT" -c "
  fn frame(): ( cs_frame([-70.35, 46.98, -65.75, 49.30], 728.0, 16.0, 58.0) )
  const COL = ['#b6d5f8', '#6aabf1', '#257de0', '#0f4a96']
  fn cls(a): ( a < 2000.0 ? 0 : a < 3500.0 ? 1 : a < 5000.0 ? 2 : 3 )
  fn short(n): ( replace(replace(replace(replace(replace(replace(n, 'CENTRE MULTISERVICES DE SANTÉ ET DE SERVICES SOCIAUX DE ', ''),
                 'CENTRE DE SANTÉ ET DE SERVICES SOCIAUX DE LA ', ''), 'CENTRE HOSPITALIER RÉGIONAL DU ', ''),
                 'HÔPITAL RÉGIONAL DE ', ''), 'HÔPITAL DE ', ''), 'HÔPITAL ', '') )
  fork
    ( from '$D/sda/bas-saint-laurent.jsonl' | aggregate d:=collect(cs_d(geometry)) by water
      | values {o:water ? 2 : 1, s:cs_path(water ? 'lake' : 'land', '', join(d, ' '))} )
    ( from '$T/zh.bsup' | values {k:cls(km2), d:cs_d(geometry)} | aggregate d:=collect(d) by k
      | values {o:3 + k, s:cs_path('zone', COL[k], join(d, ' '))} )
    ( from '$T/zh.bsup' | values {p:cs_px(frame(), lon, lat), name, km2} | sort name
      | aggregate t:=collect(concat(cs_dot('h', p, 4.0),
                                    cs_text(p[0] + 6.0, p[1] + 12.0, 'lab halo', f'{short(name)} · {round(km2)} km²')))
      | values {o:8, s:concat(cs_close(frame()), join(t, ''))} )
    ( values {o:9, s:concat(
          cs_key(16.0, frame().top + frame().h + 24.0, '', COL[0], 'under 2,000 km²'),
          cs_key(146.0, frame().top + frame().h + 24.0, '', COL[1], '2,000–3,500'),
          cs_key(256.0, frame().top + frame().h + 24.0, '', COL[2], '3,500–5,000'),
          cs_key(366.0, frame().top + frame().h + 24.0, '', COL[3], '5,000 and more'),
          cs_keydot(490.0, frame().top + frame().h + 24.0, 'h', 'Hospital'),
          cs_scale(frame(), 600.0, frame().top + frame().h + 24.0, 50000.0, '50 km'),
          cs_foot(16.0, frame().top + frame().h + 48.0, [
            'Hospitals: Fichiers cartographiques M02 des installations et établissements, MSSS (Government of Québec), via Données Québec, CC BY 4.0.',
            'Accessed 2026-12-25. Modified: names shown for public-establishment facilities only. Distances as the crow flies, not by road.',
            'Boundaries: Découpages administratifs (SDA), MRNF (Government of Québec), via Données Québec, CC BY 4.0. Accessed 2026-12-25.']),
          '</svg>')} )
  | aggregate s:=collect(this) | values concat(
      cs_head(760, round(frame().top + frame().h + 94.0)::int64,
              'The nearest public hospital, Bas-Saint-Laurent',
              'Voronoi cells of the general hospitals (spatial.voronoi), cut by the limit of the region (geo_overlay)',
              '.water{fill:#e6e6e1}.land{stroke:#f4f3ee;stroke-width:1;vector-effect:non-scaling-stroke}.lake{fill:#dce8f2;stroke:none}.zone{stroke:#ffffff;stroke-width:1.2;vector-effect:non-scaling-stroke}.h{fill:#f47230;stroke:#ffffff;stroke-width:1.2}',
              '.water{fill:#202020}.land{stroke:#2a2a28}.lake{fill:#1f3140}.zone{stroke:#191919}.h{fill:#e76624;stroke:#191919}'),
      cs_open(frame(), 'm4'), join([unnest s | sort o | values s], ''))"
