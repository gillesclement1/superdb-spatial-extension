#!/bin/sh
# usage: sh lisa-turnout.sh DATA OUTPUT.svg
# The map of spatial.lisa: clusters of turnout by polling section, election day of the general election of Québec of
# 3 October 2022, six ridings of Québec City.
#   DATA  the repository's data/ (dgeq/quebec-sections.jsonl, sda/quebec-city.jsonl, grhq/quebec-cma-water.jsonl)
# Turnout: ballots cast on election day (valid and rejected) over the electors on the list.  The sections without
# a ballot that day (their electors vote elsewhere, at a mobile station) are left out.  The weights are the 6
# nearest sections (centroids, spatial.weights_knn), standardised by row: the section boundaries are generalised, and
# contiguity would miss neighbours.  The summary goes to stderr.
set -eu
[ $# -eq 2 ] || { echo "usage: lisa-turnout.sh DATA OUTPUT.svg" >&2; exit 2; }
GEO_LIB=${GEO_LIB:-$(cd "$(dirname "$0")/../../lib" && pwd)}
. "$(dirname "$0")/map-lib.sh"
geo_work
geo_libs geo-stats st-extra
I="$I -I $H/card.spq"
D=$1 OUT=$2

# 1. the sections with ballots, their centroids; the 6 nearest, by row; Moran's I and the local Moran
run -o "$T/sv.bsup" -c "from '$D/dgeq/quebec-sections.jsonl' | where votes > 0
  | values {id:f'{riding}-{section}', v:1.0 * votes / electors, c:spatial.centroid(geometry).coordinates}"
map_lake
for t in "key geo_knn_points" "key geo_knn_counts" "wid geo_weights" "id sv"; do "$S" db -attach "$L" create -q -orderby $t; done
"$S" db -attach "$L" load -q -use sv "$T/sv.bsup"
rundb -o /dev/null -c "from sv | values {layer:'sv', tid:id, lon:c[0], lat:c[1]} | spatial.prepare_knn"
rundb -o /dev/null -c "from sv | values {pid:id, lon:c[0], lat:c[1]} | spatial.weights_knn 'k6', 'sv', 6 | spatial.weights_row | load geo_weights"
rundb -s -c "from sv | values {id, v} | spatial.moran 'k6' | values {n, I, z_rand, p_rand}" >&2
rundb -o "$T/lisa.bsup" -c "from sv | values {id, v} | spatial.lisa 'k6'
  | values {id, v, quadrant, p, k:p >= 0.05 ? 0 : quadrant == 'HH' ? 1 : quadrant == 'LL' ? 2 : quadrant == 'HL' ? 3 : 4}"
rundb -f line -o "$T/moran.txt" -c "from sv | values {id, v} | spatial.moran 'k6' | values f'{round(I * 100.0) / 100.0}'"
run -s -c "aggregate n:=count(), hh:=count() filter (k == 1), ll:=count() filter (k == 2), hl:=count() filter (k == 3),
                     lh:=count() filter (k == 4), vmin:=min(v), vmax:=max(v), mean:=avg(v)" "$T/lisa.bsup" >&2
MI=$(cat "$T/moran.txt")

# 2. the map
run -f line -o "$OUT" -c "
  fn frame(): ( cs_frame([-71.40, 46.735, -71.165, 46.905], 560.0, 16.0, 58.0) )
  const COL = ['#d6d6d6', '#c0392b', '#2f6db3', '#f1a99b', '#9ec3e6']
  const LAB = ['Not significant', 'High among high', 'Low among low', 'High among low', 'Low among high']
  fork
    ( from '$D/sda/quebec-city.jsonl' | aggregate d:=collect(cs_d(geometry))
      | values {o:1, s:cs_path('land', '', join(d, ' '))} )
    ( from '$T/lisa.bsup' | join (from '$D/dgeq/quebec-sections.jsonl' | values {id:f'{riding}-{section}', geometry}) as {l, g}
        on l.id == g.id
      | values {k:l.k, d:cs_d(g.geometry)} | aggregate d:=collect(d) by k
      | values {o:2 + k, s:cs_path('sec', COL[k], join(d, ' '))} )
    ( from '$D/grhq/quebec-cma-water.jsonl' | aggregate d:=collect(cs_d(geometry))
      | values {o:8, s:cs_path('lake', '', join(d, ' '))} )
    ( from '$D/sda/quebec-city.jsonl' | aggregate d:=collect(cs_d(geometry))
      | values {o:9, s:concat(cs_path('lim', '', join(d, ' ')), cs_close(frame()),
                              cs_scale(frame(), 26.0, frame().top + frame().h - 12.0, 2000.0, '2 km'))} )
    ( from '$T/lisa.bsup' | aggregate n:=count()
      | values {o:10, s:concat(
          cs_text(592.0, 76.0, 'b', 'Turnout of the section'),
          cs_text(592.0, 92.0, 'f', 'and of its 6 nearest sections'),
          join([unnest [1, 2, 3, 4, 0] | values cs_key(592.0, 120.0 + 22.0 * (this == 0 ? 4 : this - 1), '', COL[this], LAB[this])], ''),
          cs_key(592.0, 242.0, 'land', '', 'No ballot that day'),
          cs_text(592.0, 278.0, 'f', 'Significant: p < 0.05,'),
          cs_text(592.0, 292.0, 'f', 'not corrected for'),
          cs_text(592.0, 306.0, 'f', 'the number of tests.'),
          cs_text(16.0, frame().top + frame().h + 24.0, '',
            f'{n} sections; turnout on election day; 6 nearest sections, by row; p < 0.05; Moran\'s I = $MI.'),
          cs_foot(16.0, frame().top + frame().h + 46.0, [
            'Contains open data granted under the Chief Electoral Officer\'s Open Data User Licence available at http://dgeq.org/en/.',
            'The fact of granting the licence in no way implies that the Chief Electoral Officer approves the use made of the open data.',
            'Boundaries: SDA, MRNF; hydrography: GRHQ, MRNF (Government of Québec), via Données Québec, CC BY 4.0. Accessed 2026-12-25.']),
          '</svg>')} )
  | aggregate s:=collect(this) | values concat(
      cs_head(760, round(frame().top + frame().h + 88.0)::int64,
              'Clusters of turnout by polling section, Québec City, 2022',
              'Local Moran (spatial.lisa), general election of 3 October 2022, election day, six ridings',
              '.b{font-weight:600}.water{fill:#e6e6e1}.lake{fill:#dce8f2;stroke:none}.sec{stroke:#ffffff;stroke-width:.3;vector-effect:non-scaling-stroke}',
              '.water{fill:#202020}.lake{fill:#1f3140}.sec{stroke:#191919}'),
      cs_open(frame(), 'ml'), join([unnest s | sort o | values s], ''))"
