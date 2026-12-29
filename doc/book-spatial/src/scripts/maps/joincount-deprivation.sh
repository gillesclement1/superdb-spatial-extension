#!/bin/sh
# usage: sh joincount-deprivation.sh DATA OUTPUT.svg
# The map of spatial.joincount: do the most materially deprived dissemination areas of the census metropolitan area of
# Québec touch each other more than chance would have them?
#   DATA  the repository's data/ (inspq/quebec-cma.jsonl)
# The areas are coloured by their national quintile of material deprivation (INSPQ, 2021); the join counts compare
# the areas of quintile 5 with the others, on queen contiguity (spatial.weights_contig, binary weights), over the whole
# area; the areas without data (quintile 0) are left out of the test.  The summary goes to stderr: the join counts
# of the material and of the social dimension.
set -eu
[ $# -eq 2 ] || { echo "usage: joincount-deprivation.sh DATA OUTPUT.svg" >&2; exit 2; }
GEO_LIB=${GEO_LIB:-$(cd "$(dirname "$0")/../../lib" && pwd)}
. "$(dirname "$0")/../geo-lib.sh"
geo_work
geo_libs st-extra geo-autocorr
I="$I -I $H/card.spq"
D=$1 OUT=$2

# 1. the areas as table da, their queen weights, then the join counts of quintile 5
run -o "$T/da.bsup" -c "values {id:fid, da, mat, soc, geometry}" "$D/inspq/quebec-cma.jsonl"
"$S" db init -q "$T/lake"
for t in "wid geo_weights" "id da"; do "$S" db -attach "$T/lake" create -q -orderby $t; done
"$S" db -attach "$T/lake" load -q -use da "$T/da.bsup"
# shellcheck disable=SC2086
"$S" db -attach "$T/lake" $I -o /dev/null -c "from da | values {id, geometry} | spatial.weights_contig 'q', true | load geo_weights"
for k in mat soc; do
  # shellcheck disable=SC2086
  "$S" db -attach "$T/lake" $I -o "$T/jc-$k.bsup" -c "from da | where $k > 0 | values {id, v:$k == 5 ? 'Q5' : 'other'}
    | spatial.joincount 'q' | values {dim:'$k', ...this}"
done
run -s -c "values {dim, v, n_v, jc, E:round(E * 10) / 10, z:round(z * 100) / 100, p_greater}" "$T/jc-mat.bsup" "$T/jc-soc.bsup" >&2

# 2. the map: the quintiles of material deprivation, the core of the city
run -f line -o "$OUT" -c "
  fn frame(): ( cs_frame([-71.55, 46.68, -71.05, 46.95], 728.0, 16.0, 58.0) )
  const LAB = ['No data', '1 (least deprived)', '2', '3', '4', '5 (most deprived)']
  fork
    ( from '$T/da.bsup' | values {mat, d:cs_d(geometry)} | aggregate d:=collect(d) by mat
      | values {o:1 + mat, s:cs_path(f'da q{mat}', '', join(d, ' '))} )
    ( values {o:8, s:cs_close(frame())} )
    ( from '$T/jc-mat.bsup' | where v == 'Q5'
      | values {o:9, s:concat(
          cs_key(16.0, frame().top + frame().h + 24.0, 'q1', '', LAB[1]),
          cs_key(156.0, frame().top + frame().h + 24.0, 'q2', '', LAB[2]),
          cs_key(206.0, frame().top + frame().h + 24.0, 'q3', '', LAB[3]),
          cs_key(256.0, frame().top + frame().h + 24.0, 'q4', '', LAB[4]),
          cs_key(306.0, frame().top + frame().h + 24.0, 'q5', '', LAB[5]),
          cs_key(446.0, frame().top + frame().h + 24.0, 'q0', '', LAB[0]),
          cs_scale(frame(), 600.0, frame().top + frame().h + 24.0, 5000.0, '5 km'),
          cs_text(16.0, frame().top + frame().h + 48.0, '',
                  f'Quintile 5: {n_v} areas share {jc} borders; chance would give {round(E * 10) / 10} (z = {round(z * 10) / 10}, one-sided p < 0.0001).'),
          cs_foot(16.0, frame().top + frame().h + 70.0, [
            'Dissemination areas of the census metropolitan area of Québec, by national quintile of material deprivation; join counts on queen contiguity.',
            'Institut national de santé publique du Québec (INSPQ). Material and social deprivation index compiled by the Bureau d’information et',
            'd’études en santé des populations (BIESP) from 2021 Canadian Census data. Retrieved from Données Québec, CC BY 4.0. Derived from',
            'Statistics Canada data; not endorsed by INSPQ or Statistics Canada. Adapted from Statistics Canada, 2021 Census Boundary Files (92-160-X),',
            'reference date 2021. This does not constitute an endorsement by Statistics Canada of this product. Contains information licensed under',
            'the Open Government Licence – Canada. Accessed 2026-12-25.']),
          '</svg>')} )
  | aggregate s:=collect(this) | values concat(
      cs_head(760, round(frame().top + frame().h + 155.0)::int64,
              'Do the most deprived neighbourhoods of Québec touch each other?',
              'Material deprivation by dissemination area, 2021, and the join count of the most deprived quintile (spatial.joincount)',
              '.water{fill:#dce8f2}.da{stroke:#ffffff;stroke-width:.35;stroke-linejoin:round;vector-effect:non-scaling-stroke}.q0{fill:#cfcfcf}.q1{fill:#f7f3ea}.q2{fill:#efe6d2}.q3{fill:#e6d4b3}.q4{fill:#eda57c}.q5{fill:#b30000}',
              '.water{fill:#1f3140}.da{stroke:#191919}.q0{fill:#454545}.q1{fill:#2e2c28}.q2{fill:#3a362f}.q3{fill:#4b4337}.q4{fill:#a35a36}.q5{fill:#f03e3e}'),
      cs_open(frame(), 'm10'), join([unnest s | sort o | values s], ''))"
