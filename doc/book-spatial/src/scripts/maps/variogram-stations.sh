#!/bin/sh
# usage: sh variogram-stations.sh DATA OUTPUT.svg
# The figure of spatial.variogram: the empirical semivariogram of the mean temperature of July 2026 at the stations of
# ECCC in southern Québec, its bins as dots, and the exponential model fitted to them, with its nugget, its sill and
# its range drawn where the fit puts them.
#   DATA  the repository's data/ (eccc/stations-2026-07.jsonl)
# The stations and the bins are those of krige.sh: south of 50° N, at least 20 days of valid means, one value per
# place; bins of 40 km up to 400 km in Québec Lambert (spatial.variogram 32198), model 'Exp' (spatial.variogram_fit).  The
# summary goes to stderr: the bins, then the model.
set -eu
[ $# -eq 2 ] || { echo "usage: variogram-stations.sh DATA OUTPUT.svg" >&2; exit 2; }
GEO_LIB=${GEO_LIB:-$(cd "$(dirname "$0")/../../lib" && pwd)}
. "$(dirname "$0")/../geo-lib.sh"
geo_work
geo_libs st-extra geo-interp
I="$I -I $H/card.spq"
D=$1 OUT=$2
ST="where days >= 20 and lat < 50.0 | aggregate v:=avg(t), tid:=min(sid) by lon, lat | values {tid, lon, lat, v}"

# 1. the bins and the model
run -o "$T/bins.bsup" -c "$ST | spatial.variogram 32198, 400000.0, 40000.0" "$D/eccc/stations-2026-07.jsonl"
run -o "$T/fit.bsup" -c "spatial.variogram_fit 'Exp'" "$T/bins.bsup"
run -s -c "values {bin, np, km:round(dist / 100.0) / 10.0, gamma:round(gamma * 100.0) / 100.0}" "$T/bins.bsup" >&2
run -s -c "values {model, nugget:round(nugget * 100.0) / 100.0, psill:round(psill * 100.0) / 100.0, range_km:round(range / 100.0) / 10.0}" "$T/fit.bsup" >&2

# 2. the chart: 0 to 400 km across 560 pixels, 0 to 6 °C² up 260 pixels
run -f line -o "$OUT" -c "
  fn px(km): ( 80.0 + km * 560.0 / 400.0 )
  fn py(g): ( 330.0 - g * 260.0 / 6.0 )
  fn n(v): ( f'{round(v * 10.0) / 10.0}' )
  fn pt(k, nu, ps, ra): ( f'L {n(px(k * 10.0))} {n(py(nu + ps * (1.0 - exp(-k * 10000.0 / ra))))}' )
  fork
    ( values {o:1, s:concat(
        '<path class=\"ax\" d=\"M 80 70 V 330 H 640\"/>',
        join([unnest [0, 100, 200, 300, 400] | values concat('<path class=\"tk\" d=\"M ', n(px(this * 1.0)), ' 330 v 4\"/>',
              cs_text(px(this * 1.0) - 8.0, 348.0, 'f', f'{this}'))], ''),
        join([unnest [0, 2, 4, 6] | values concat('<path class=\"gr\" d=\"M 80 ', n(py(this * 1.0)), ' H 640\"/>',
              cs_text(64.0, py(this * 1.0) + 4.0, 'f', f'{this}'))], ''),
        cs_text(300.0, 368.0, '', 'distance between two stations (km)'),
        '<text class=\"f\" transform=\"translate(30 260) rotate(-90)\">semivariance (°C²)</text>')} )
    ( from '$T/fit.bsup'
      | values {o:2, s:concat(
          '<path class=\"sill\" d=\"M 80 ', n(py(nugget + psill)), ' H 640\"/>',
          cs_text(470.0, py(nugget + psill) - 6.0, 'lab', f'sill: {round((nugget + psill) * 100.0) / 100.0} °C²'),
          '<path class=\"curve\" d=\"M 80 ', n(py(nugget)), ' ',
          join(map([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40], &pt, nugget, psill, range), ' '), '\"/>',
          '<circle class=\"nug\" cx=\"80\" cy=\"', n(py(nugget)), '\" r=\"4.5\"/>',
          cs_text(90.0, py(nugget) + 16.0, 'lab', f'nugget: {round(nugget * 100.0) / 100.0} °C²'),
          '<path class=\"rng\" d=\"M ', n(px(range / 1000.0)), ' 330 V ', n(py(nugget + psill * (1.0 - exp(-1.0)))), '\"/>',
          cs_text(px(range / 1000.0) + 6.0, 322.0, 'lab', f'range parameter: {round(range / 1000.0)} km'))} )
    ( from '$T/bins.bsup' | aggregate d:=collect(concat('<circle class=\"bin\" cx=\"', n(px(dist / 1000.0)), '\" cy=\"', n(py(gamma)),
          '\" r=\"', n(2.0 + np / 60.0), '\"/>'))
      | values {o:3, s:join(d, '')} )
    ( values {o:4, s:concat(
        cs_text(80.0, 396.0, '', 'Dots: the bins of 40 km (the larger, the more pairs).  Line: the exponential model.'),
        cs_text(80.0, 412.0, '', 'Close stations differ little; the difference grows with distance and levels off at the sill.'),
        cs_foot(16.0, 436.0, [
          'Data Source: Environment and Climate Change Canada (MSC GeoMet API, climate-monthly), under the Environment and Climate Change Canada',
          'Data Servers End-use Licence. Accessed 2026-12-25. Not endorsed by Environment and Climate Change Canada.']),
        '</svg>')} )
  | aggregate s:=collect(this) | values concat(
      cs_head(760, 474, 'The semivariogram of July temperatures',
              'How different two stations are, by their distance: bins (spatial.variogram) and fitted model (spatial.variogram_fit)',
              '.ax{fill:none;stroke:#57606a;stroke-width:1}.tk{stroke:#57606a}.gr{stroke:#e5e7ea;stroke-width:1}.bin{fill:#4a90d9;fill-opacity:.8;stroke:#ffffff;stroke-width:1}.curve{fill:none;stroke:#f47230;stroke-width:2.2}.sill{stroke:#8c959f;stroke-dasharray:5 4}.rng{stroke:#6a4ce2;stroke-dasharray:3 3}.nug{fill:#6a4ce2;stroke:#ffffff;stroke-width:1.2}.lab{font-size:11.5px}',
              '.ax,.tk{stroke:#9aa1a9}.gr{stroke:#30363d}.bin{fill:#338ced;stroke:#191919}.curve{stroke:#e76624}.rng{stroke:#9887ef}.nug{fill:#9887ef;stroke:#191919}'),
      join([unnest s | sort o | values s], ''))"
