#!/bin/sh
# usage: sh eb-sites.sh DATA OUTPUT.svg
# The map of spatial.eb_rate: contaminated sites per 1,000 people in the municipalities of Estrie, the raw rate above,
# the empirical Bayes rate below, in the same classes.
#   DATA  the repository's data/ (gtc/estrie-municipalities.jsonl, sda/estrie.jsonl, grhq/estrie-water.jsonl)
# The weights are the municipalities that touch (spatial.weights_contig, queen); spatial.eb_rate gives both estimates, the
# map shows eb (drawn toward the rate of the region).  The water bodies are drawn once and used again in the second
# panel (<use>).  The summary goes to stderr.
set -eu
[ $# -eq 2 ] || { echo "usage: eb-sites.sh DATA OUTPUT.svg" >&2; exit 2; }
GEO_LIB=${GEO_LIB:-$(cd "$(dirname "$0")/../../lib" && pwd)}
. "$(dirname "$0")/map-lib.sh"
geo_work
geo_libs geo-stats st-extra
I="$I -I $H/card.spq"
D=$1 OUT=$2

# 1. the municipalities with a population (the two aquatic TNO have none), their weights, the two rates
run -o "$T/munis.bsup" -c "
  from '$D/sda/estrie.jsonl'
  | join (from '$D/gtc/estrie-municipalities.jsonl') as {g, e} on g.code == e.code
  | values {id:g.code, pop:e.pop, sites:e.sites, geometry:g.geometry}"
map_lake
"$S" db -attach "$L" create -q -orderby wid geo_weights
"$S" db -attach "$L" create -q -orderby id munis
"$S" db -attach "$L" load -q -use munis "$T/munis.bsup"
rundb -o /dev/null -c "from munis | values {id, geometry} | spatial.weights_contig 'mq', true | load geo_weights"
rundb -o "$T/eb.bsup" -c "from munis | values {id, events:sites, pop} | spatial.eb_rate 'mq'
  | values {id, pop, sites:events, raw:1000.0 * raw, eb:1000.0 * eb, eb_local:1000.0 * eb_local}"
run -s -c "aggregate municipalities:=count(), people:=sum(pop), sites:=sum(sites), without:=count() filter (sites == 0),
                     raw_max:=max(raw), eb_min:=min(eb), eb_max:=max(eb)
           | values {...this, region:1000.0 * sites / people}" "$T/eb.bsup" >&2

# 2. the map: two panels of the same frame, one above the other
run -f line -o "$OUT" -c "
  fn fa(): ( cs_frame([-73.16, 44.99, -70.37, 45.97], 728.0, 16.0, 58.0) )
  fn fb(): ( cs_frame([-73.16, 44.99, -70.37, 45.97], 728.0, 16.0, fa().top + fa().h + 30.0) )
  const COL = ['#fbe9dc', '#f6c9a6', '#ee9f6c', '#dc7038', '#b84c1a', '#843210']
  const LAB = ['0', 'under 0.75', '0.75–1.5', '1.5–3', '3–6', '6 or more']
  fn cls(v): ( v == 0.0 ? 0 : v < 0.75 ? 1 : v < 1.5 ? 2 : v < 3.0 ? 3 : v < 6.0 ? 4 : 5 )
  fn panel(f, lab): ( cs_text(f.left + 8.0, f.top + 18.0, 'lab halo b', lab) )
  fn th(n): ( n < 1000 ? f'{n}' : concat(f'{n / 1000}', ' ', f'{1000 + n % 1000}'[1:]) )
  fork
    ( from '$D/sda/estrie.jsonl' | aggregate d:=collect(cs_d(geometry))
      | values {o:1, s:concat(cs_open(fa(), 'ma'), cs_path('land', '', join(d, ' ')))} )
    ( from '$T/eb.bsup' | join (from '$T/munis.bsup') as {e, m} on e.id == m.id
      | values {k:cls(e.raw), d:cs_d(m.geometry)} | aggregate d:=collect(d) by k
      | values {o:2 + k, s:cs_path('mun', COL[k], join(d, ' '))} )
    ( from '$D/grhq/estrie-water.jsonl' | aggregate d:=collect(cs_d(geometry))
      | values {o:10, s:concat('<path id=\"lakes\" class=\"lake\" d=\"', join(d, ' '), '\"/>', cs_close(fa()),
                               panel(fa(), 'Raw rate'))} )
    ( from '$D/sda/estrie.jsonl' | aggregate d:=collect(cs_d(geometry))
      | values {o:11, s:concat(cs_open(fb(), 'mb'), cs_path('land', '', join(d, ' ')))} )
    ( from '$T/eb.bsup' | join (from '$T/munis.bsup') as {e, m} on e.id == m.id
      | values {k:cls(e.eb), d:cs_d(m.geometry)} | aggregate d:=collect(d) by k
      | values {o:12 + k, s:cs_path('mun', COL[k], join(d, ' '))} )
    ( values {o:20, s:concat('<use href=\"#lakes\"/>', cs_close(fb()),
                             panel(fb(), 'Empirical Bayes rate, drawn toward the rate of the region'),
                             cs_scale(fb(), 640.0, fb().top + fb().h - 12.0, 20000.0, '20 km'))} )
    ( from '$T/eb.bsup' | aggregate n:=count(), p:=sum(pop), s:=sum(sites)
      | values {o:21, s:concat(
          cs_text(16.0, fb().top + fb().h + 24.0, '', 'Sites per 1,000 people:'),
          join([unnest [0, 1, 2, 3, 4, 5] | values cs_key(160.0 + 84.0 * this, fb().top + fb().h + 24.0, '', COL[this], LAB[this])], ''),
          cs_text(16.0, fb().top + fb().h + 46.0, '',
            f'{n} municipalities, {th(p)} people, {s} sites: {round(10000.0 * s / p) / 10.0} per 1,000 in the region.'),
          cs_foot(16.0, fb().top + fb().h + 68.0, [
            'Sites: Répertoire des terrains contaminés (GTC), MELCCFP; population: Répertoire des municipalités, MAMH;',
            'boundaries: SDA, MRNF; hydrography: GRHQ, MRNF (Government of Québec), via Données Québec, CC BY 4.0. Accessed 2026-12-25.']),
          '</svg>')} )
  | aggregate s:=collect(this) | values concat(
      cs_head(760, round(fb().top + fb().h + 98.0)::int64,
              'Contaminated sites per 1,000 people, municipalities of Estrie',
              'Raw rate and empirical Bayes rate (spatial.eb_rate), queen contiguity',
              '.water{fill:#e6e6e1}.lake{fill:#dce8f2}.mun{stroke:#ffffff;stroke-width:.5;vector-effect:non-scaling-stroke}.b{font-weight:600}',
              '.water{fill:#202020}.lake{fill:#1f3140}.mun{stroke:#191919}'),
      join([unnest s | sort o | values s], ''))"
