#!/bin/sh
# usage: sh gwr-housing.sh DATA OUTPUT.svg
# The map of spatial.gwr: how the monthly shelter cost of owners follows the household income, dissemination area by
# dissemination area, in the census metropolitan area of Québec (2021 census).
#   DATA  the repository's data/ (statcan/quebec-da.jsonl, grhq/quebec-cma-water.jsonl)
# y: the median monthly shelter cost of owned dwellings ($), x1: the median total income of households ($1,000).
# The areas are those with both values and at least 25 others within 4 km (the urban areas: a fixed bisquare kernel
# needs enough neighbours everywhere); distances between centroids in Québec Lambert, bandwidth 4 km (the smallest
# cv and AICc of spatial.gwr_bw among 2.5 to 8 km).  The summary goes to stderr.
set -eu
[ $# -eq 2 ] || { echo "usage: gwr-housing.sh DATA OUTPUT.svg" >&2; exit 2; }
GEO_LIB=${GEO_LIB:-$(cd "$(dirname "$0")/../../lib" && pwd)}
. "$(dirname "$0")/../geo-lib.sh"
geo_work
geo_libs geo-gw st-extra
I="$I -I $H/card.spq"
D=$1 OUT=$2

# 1. the areas with both values, their centroids in metres; the pairs within 8 km; the urban areas
run -o "$T/pts.bsup" -c "from '$D/statcan/quebec-da.jsonl' | where income is not null and owner_cost is not null
  | values {id:dauid, xy:spatial.transform(spatial.centroid(geometry), 4326, 32198).coordinates, y:owner_cost, x1:income / 1000.0}"
run -o "$T/pairs.bsup" -c "from '$T/pts.bsup' | join (from '$T/pts.bsup') as {a, b} on true
  | values {cid:a.id, tid:b.id, d:sqrt((a.xy[0] - b.xy[0]) * (a.xy[0] - b.xy[0]) + (a.xy[1] - b.xy[1]) * (a.xy[1] - b.xy[1])),
            y:b.y, x1:b.x1}
  | where d <= 8000.0"
run -o "$T/keep.bsup" -c "from '$T/pairs.bsup' | where d <= 4000.0 | count() by cid | where count >= 25 | values {id:cid}"
run -o "$T/urban.bsup" -c "from '$T/pairs.bsup' | join (from '$T/keep.bsup') as {p, k} on p.cid == k.id | values p
  | join (from '$T/keep.bsup') as {p, k} on p.tid == k.id | values p"
# 2. the bandwidths, then the local regressions
run -s -c "spatial.gwr_bw 'bisquare', [2500.0, 3000.0, 4000.0, 5000.0, 6000.0, 8000.0] | values {bw, cv, aicc}" "$T/urban.bsup" >&2
run -o "$T/gwr.bsup" -c "spatial.gwr 'bisquare', 4000.0
  | values {id:cid, b:beta[1], t:t[1], r2:local_r2,
            k:t[1] <= -1.96 ? 0 : t[1] < 1.96 ? 1 : beta[1] < 3.0 ? 2 : beta[1] < 6.0 ? 3 : 4}" "$T/urban.bsup"
run -s -c "aggregate areas:=count(), b_min:=min(b), b_max:=max(b), negative:=count() filter (k == 0),
                     not_significant:=count() filter (k == 1), positive:=count() filter (k >= 2)" "$T/gwr.bsup" >&2
run -s -c "from '$T/pts.bsup' | join (from '$T/keep.bsup') as {p, k} on p.id == k.id | values p
  | aggregate mx:=avg(x1), my:=avg(y), sxy:=avg(x1 * y), sxx:=avg(x1 * x1)
  | values {global_slope:(sxy - mx * my) / (sxx - mx * mx)}" >&2

# 3. the map
run -f line -o "$OUT" -c "
  fn frame(): ( cs_frame([-71.48, 46.655, -71.09, 46.945], 560.0, 16.0, 58.0) )
  const COL = ['#3f7fb8', '#d2d2d2', '#f6c9a6', '#e58a4e', '#b8461b']
  fn th(n): ( n < 1000 ? f'{n}' : concat(f'{n / 1000}', ' ', f'{1000 + n % 1000}'[1:]) )
  const LAB = ['Negative', 'Not significant', 'Under 3 $', '3 to 6 $', '6 $ or more']
  fork
    ( from '$D/statcan/quebec-da.jsonl' | aggregate d:=collect(cs_d(geometry))
      | values {o:1, s:cs_path('land', '', join(d, ' '))} )
    ( from '$T/gwr.bsup' | join (from '$D/statcan/quebec-da.jsonl') as {g, a} on g.id == a.dauid
      | values {k:g.k, d:cs_d(a.geometry)} | aggregate d:=collect(d) by k
      | values {o:2 + k, s:cs_path('da', COL[k], join(d, ' '))} )
    ( from '$D/grhq/quebec-cma-water.jsonl' | aggregate d:=collect(cs_d(geometry))
      | values {o:8, s:cs_path('lake', '', join(d, ' '))} )
    ( values {o:9, s:concat(cs_close(frame()), cs_scale(frame(), 470.0, frame().top + frame().h - 12.0, 5000.0, '5 km'))} )
    ( from '$T/gwr.bsup' | aggregate n:=count()
      | values {o:10, s:concat(
          cs_text(592.0, 76.0, 'b', 'Local slope'),
          cs_text(592.0, 92.0, 'f', 'monthly cost per 1,000 \$'),
          cs_text(592.0, 104.0, 'f', 'of household income'),
          join([unnest [4, 3, 2, 1, 0] | values cs_key(592.0, 132.0 + 22.0 * (4 - this), '', COL[this], LAB[this])], ''),
          cs_key(592.0, 254.0, 'land', '', 'Not analysed'),
          cs_text(592.0, 290.0, 'f', 'Significant: |t| ≥ 1.96.'),
          cs_text(592.0, 304.0, 'f', 'One slope for all: 1.9 \$.'),
          cs_text(16.0, frame().top + frame().h + 24.0, '',
            f'{th(n)} dissemination areas; bisquare kernel of 4 km on their centroids; y: median monthly shelter cost of owners.'),
          cs_foot(16.0, frame().top + frame().h + 46.0, [
            'Adapted from Statistics Canada, Census Profile, 2021 Census of Population (98-401-X2021006) and 2021 Census Boundary Files',
            '(92-160-X), reference date 2021. This does not constitute an endorsement by Statistics Canada of this product. Contains',
            'information licensed under the Open Government Licence – Canada. Hydrography: GRHQ, MRNF (Government of Québec), via',
            'Données Québec, CC BY 4.0. Accessed 2026-12-25.']),
          '</svg>')} )
  | aggregate s:=collect(this) | values concat(
      cs_head(760, round(frame().top + frame().h + 102.0)::int64,
              'Household income and the cost of owning a home, Québec',
              'Geographically weighted regression (spatial.gwr) by dissemination area, 2021 census',
              '.water{fill:#e6e6e1}.lake{fill:#dce8f2;stroke:none}.da{stroke:#ffffff;stroke-width:.3;vector-effect:non-scaling-stroke}.b{font-weight:600}',
              '.water{fill:#202020}.lake{fill:#1f3140}.da{stroke:#191919}'),
      cs_open(frame(), 'mg'), join([unnest s | sort o | values s], ''))"
