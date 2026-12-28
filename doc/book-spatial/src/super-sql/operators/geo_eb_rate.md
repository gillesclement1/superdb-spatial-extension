# geo_eb_rate

*Operator*

Empirical Bayes rates: rates of small populations drawn toward the overall rate, or toward the rate of their
neighbourhood

## Synopsis

```
geo_eb_rate <wid>
```
```
input:   {id: any, events: number, pop: number}
output:  {id, events, pop, raw, eb, eb_local}
```

Library: `geo-stats.spq` (with `geo-types.spq`, `geo.spq` and `geo-knn.spq`).  Equivalents in R: `spdep::EBest(events, pop)`
(`family = "poisson"`) and `spdep::EBlocal(events, pop, nb)`.  No equivalent in PostGIS.

## At a Glance

| | |
|---|---|
| Units | `raw`, `eb`, `eb_local`: rates, events per person (multiply by 1,000 for rates per thousand) |
| Edge cases | `pop` not above 0 or `events` below 0: an error, left out of the computation; no event at all: NaN, as in R; an island's local rate is its own |
| Limitations | the weights of `<wid>` give the neighbourhood only, their values do not count; `EBlocal`'s option `geoda = TRUE` is not offered |
| How to read the result | the estimates are for maps and rankings, not for totals: they no longer add up to the observed events |
| Related | [geo_weights_*](geo_weights.md), [geo_gi, geo_gi_star](geo_gi.md), [Hot Spots and Rates](../statistiques/hotspots.md) |

## Description

A village of 80 people with one case has a rate of 1.25 %, a city of 100 000 with 1 000 cases 1 %: the first rate
says little: a single case more doubles it, a single case less brings it to zero.  The empirical Bayes estimate
(Marshall, 1991) keeps the rates of large populations and draws those of small ones toward a reference rate, in
proportion to how little they can be trusted.

```
raw = events / pop
global:  b = Σ events / Σ pop     s² = Σ pop (raw - b)² / Σ pop     a = max(0, s² - b / mean(pop))
         eb = b + a (raw - b) / (a + b / pop)
local:   the same with b, s² and mean(pop) taken over the unit and its neighbours in <wid> (the weights do not
         count; the unit is added): m_i = Σ events / Σ pop, C_i = Σ_j pop_j (raw_j - m_j)²,
         a_i = max(0, C_i / Σ pop - m_i / mean(pop)),  eb_local = m_i + (raw - m_i) a_i / (a_i + m_i / pop)
```

`C_i` takes each member `j` of the neighbourhood with its own `m_j`, as `EBlocal` does (its option `geoda =
TRUE`, which uses `m_i`, is not offered).  `pop` must be above 0 and `events` at least 0: other rows are errors,
left out of the computation.  When `a` and `b` are both 0 (no event at all), the estimate is 0 / 0: NaN, as in R.
An island's local rate is its own.

The estimates are rates (multiply by 1 000 for rates per thousand); they are for maps and rankings, not for
totals: they no longer add up to the observed events.

## Examples

---

```mdtest-input quartiers.json
{"id":1,"v":2.0,"events":2,"pop":400,"geometry":{"type":"Polygon","coordinates":[[[-71.25,46.8],[-71.24,46.8],[-71.24,46.81],[-71.25,46.81],[-71.25,46.8]]]}}
{"id":2,"v":3.0,"events":0,"pop":150,"geometry":{"type":"Polygon","coordinates":[[[-71.24,46.8],[-71.23,46.8],[-71.23,46.81],[-71.24,46.81],[-71.24,46.8]]]}}
{"id":3,"v":4.0,"events":5,"pop":900,"geometry":{"type":"Polygon","coordinates":[[[-71.23,46.8],[-71.22,46.8],[-71.22,46.81],[-71.23,46.81],[-71.23,46.8]]]}}
{"id":4,"v":3.0,"events":1,"pop":300,"geometry":{"type":"Polygon","coordinates":[[[-71.25,46.81],[-71.24,46.81],[-71.24,46.82],[-71.25,46.82],[-71.25,46.81]]]}}
{"id":5,"v":5.0,"events":8,"pop":1200,"geometry":{"type":"Polygon","coordinates":[[[-71.24,46.81],[-71.23,46.81],[-71.23,46.82],[-71.24,46.82],[-71.24,46.81]]]}}
{"id":6,"v":8.0,"events":3,"pop":250,"geometry":{"type":"Polygon","coordinates":[[[-71.23,46.81],[-71.22,46.81],[-71.22,46.82],[-71.23,46.82],[-71.23,46.81]]]}}
{"id":7,"v":4.0,"events":0,"pop":80,"geometry":{"type":"Polygon","coordinates":[[[-71.25,46.82],[-71.24,46.82],[-71.24,46.83],[-71.25,46.83],[-71.25,46.82]]]}}
{"id":8,"v":8.0,"events":6,"pop":700,"geometry":{"type":"Polygon","coordinates":[[[-71.24,46.82],[-71.23,46.82],[-71.23,46.83],[-71.24,46.83],[-71.24,46.82]]]}}
{"id":9,"v":12.0,"events":12,"pop":1500,"geometry":{"type":"Polygon","coordinates":[[[-71.23,46.82],[-71.22,46.82],[-71.22,46.83],[-71.23,46.83],[-71.23,46.82]]]}}
```

```mdtest-command dir=lib
super db init -q ~/lake
for t in "wid geo_weights" "id quartiers"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use quartiers ~/quartiers.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from quartiers | values {id, geometry} | geo_weights_contig 'reine', true | load geo_weights"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from geo_weights | where wid == 'reine' | geo_weights_row | values {...this, wid:'reine_w'} | load geo_weights"
super db -attach ~/lake -s -c "from geo_weights | count() by wid | sort wid"
```
```mdtest-output
{wid:"reine",count:40}
{wid:"reine_w",count:40}
```

---

The rates of the nine districts (events per thousand):

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "from quartiers | values {id, events, pop} | geo_eb_rate 'reine' | values {id, events, pop, raw:round(raw * 1e5) / 1e2, eb:round(eb * 1e5) / 1e2, eb_local:round(eb_local * 1e5) / 1e2}"
```
```mdtest-output
{id:1,events:2,pop:400,raw:5.,eb:6.75,eb_local:5.37}
{id:2,events:0,pop:150,raw:0.,eb:6.75,eb_local:5.94}
{id:3,events:5,pop:900,raw:5.56,eb:6.75,eb_local:6.4}
{id:4,events:1,pop:300,raw:3.33,eb:6.75,eb_local:6.01}
{id:5,events:8,pop:1200,raw:6.67,eb:6.75,eb_local:6.75}
{id:6,events:3,pop:250,raw:12.,eb:6.75,eb_local:7.23}
{id:7,events:0,pop:80,raw:0.,eb:6.75,eb_local:6.58}
{id:8,events:6,pop:700,raw:8.57,eb:6.75,eb_local:7.44}
{id:9,events:12,pop:1500,raw:8.,eb:6.75,eb_local:7.95}
```

District 7 (80 people, no event) has a raw rate of 0 and district 6 (250 people, 3 events) one of 12 per thousand.
Here the global estimate is the overall rate for every district (37 events for 5 480 people, 6.75 per thousand):
`a` is 0, the rates differ no more than chance alone would make them differ with such small populations.  The
local estimates keep a gradient, from 5.4 in the south-west to 8 in the north-east: each neighbourhood has its own
reference rate.

## Common uses

*Speed at scale: [Spatial statistics](../../benchmarks.md#statistics) in Benchmarks.*

![Two maps of the 117 municipalities of Estrie, contaminated sites per 1,000 people. Above, the raw rate: many small villages at 0 and a few at more than 6 per 1,000. Below, the empirical Bayes rate: the villages without a site rise toward the regional rate of 1.3, the small villages with one site fall toward it, and Lac-Mégantic keeps the highest rate](../../images/maps/eb-contaminated-sites-estrie.svg)

<small>Sites: *Répertoire des terrains contaminés (GTC)*, Ministère de l'Environnement, de la Lutte contre les changements climatiques, de la Protection de la biodiversité, de la Faune et des Parcs (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25. Changes: site locations counted per municipality; rates computed. The registry compiles cases brought to the Ministry's attention and is not an exhaustive inventory.</small><br>
<small>Population: *Répertoire des municipalités du Québec*, Ministère des Affaires municipales et de l'Habitation (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25. Changes: the population of each municipality only.</small><br>
<small>Boundaries: Découpages administratifs (SDA), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25.</small><br>
<small>Hydrography: Géobase du réseau hydrographique du Québec (GRHQ), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25. This map is not endorsed by the Government of Québec.</small>

Estrie counts 672 contaminated sites for 527 765 people, 1.3 per 1,000.  Forty of its 117 municipalities have no
site, and the highest raw rate, 22 per 1,000, is a village of 45 people with a single site: the raw map is mostly
the noise of small populations.  The empirical Bayes rate lifts the villages without a site toward the regional
rate, brings that village down to 2.4, and leaves the towns almost as they were: Lac-Mégantic (5 970 people, 72
sites) keeps the highest rate, 10.8 per 1,000, and Granby and Sherbrooke do not move.

**How the map is made.**  Only the coordinates of the registry are read, and counted per municipality
(`st_contains` on the municipalities of the SDA); with the population of the Répertoire des municipalités, the
counts are in
[data/gtc/estrie-municipalities.jsonl](https://github.com/gillesclement1/superdb-spatial-extension/tree/main/data/gtc)
(`code`, `pop`, `sites`, one row per municipality, joined to the boundaries of `data/sda/estrie.jsonl` by `code`).
The weights are the municipalities that touch ([geo_weights_contig](geo_weights.md), queen), and both panels use
the same classes.  The script [eb-sites.sh](../../scripts/maps/eb-sites.sh) draws the map from the data, in
SuperSQL only (`sh doc/book-spatial/src/scripts/maps/eb-sites.sh data map.svg` at the root of the repository);
[fetch-stats.sh](../../scripts/maps/fetch-stats.sh) downloads the sources and rebuilds the data.

The same steps on the 17 municipalities of the MRC de Memphrémagog (codes starting with 45):

```mdtest-command dir=lib
super db init -q ~/lake3
for t in "wid geo_weights" "id memph"; do super db -attach ~/lake3 create -q -orderby $t; done
super -c "from '../../../../data/gtc/estrie-municipalities.jsonl' | where code[0:2] == '45'
  | join (from '../../../../data/sda/estrie.jsonl') as {e, g} on e.code == g.code
  | values {id:e.code, name:g.name, pop:e.pop, sites:e.sites, geometry:g.geometry}" | super db -attach ~/lake3 load -q -use memph -
super db -attach ~/lake3 -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from memph | values {id, geometry} | geo_weights_contig 'memph', true | load geo_weights"
super db -attach ~/lake3 -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from memph | values {id, events:sites, pop} | geo_eb_rate 'memph'
  | join (from memph) as {r, m} on r.id == m.id
  | values {name:m.name, pop:r.pop, sites:r.events, raw:round(r.raw * 1e4) / 10, eb:round(r.eb * 1e4) / 10}
  | sort -r raw | head 3"
```
```mdtest-output
{name:"Saint-Benoît-du-Lac",pop:45,sites:1,raw:22.2,eb:1.2}
{name:"Stukely-Sud",pop:1280,sites:2,raw:1.6,eb:1.1}
{name:"Ayer's Cliff",pop:1305,sites:2,raw:1.5,eb:1.1}
```

Within the MRC (59 sites for 60 092 people, 1 per 1,000), the village of 45 people falls from 22.2 to 1.2 per
1,000: one site says almost nothing about so small a population.

---

Use the empirical Bayes rate to rank or map rates of small municipalities: a village of 600 people with one
contaminated site has a raw rate that says little.  Read `eb` as the rate drawn toward the regional rate, more so
when the population is small; `eb_local` draws it toward the rate of the neighbours instead.

Sixteen municipalities of the Beauce, drawn as squares of 0.1° in a 4 × 4 grid (numbered from the south-west), with
a made-up population and number of contaminated sites.  The rate of sites per 1,000 people is high in the north-west
corner (Sainte-Marie, Vallée-Jonction, Saint-Joseph-de-Beauce, Saint-Frédéric):

```mdtest-input munis.json
{"id":1,"name":"Saint-Georges","pop":32000,"sites":32,"geometry":{"type":"Polygon","coordinates":[[[-71.0,46.1],[-70.9,46.1],[-70.9,46.2],[-71.0,46.2],[-71.0,46.1]]]}}
{"id":2,"name":"Saint-Benoît-Labre","pop":1800,"sites":1,"geometry":{"type":"Polygon","coordinates":[[[-70.9,46.1],[-70.8,46.1],[-70.8,46.2],[-70.9,46.2],[-70.9,46.1]]]}}
{"id":3,"name":"Saint-Théophile","pop":700,"sites":1,"geometry":{"type":"Polygon","coordinates":[[[-70.8,46.1],[-70.7,46.1],[-70.7,46.2],[-70.8,46.2],[-70.8,46.1]]]}}
{"id":4,"name":"Saint-Gédéon-de-Beauce","pop":2300,"sites":2,"geometry":{"type":"Polygon","coordinates":[[[-70.7,46.1],[-70.6,46.1],[-70.6,46.2],[-70.7,46.2],[-70.7,46.1]]]}}
{"id":5,"name":"Beauceville","pop":10000,"sites":11,"geometry":{"type":"Polygon","coordinates":[[[-71.0,46.2],[-70.9,46.2],[-70.9,46.3],[-71.0,46.3],[-71.0,46.2]]]}}
{"id":6,"name":"Saint-Odilon-de-Cranbourne","pop":1500,"sites":2,"geometry":{"type":"Polygon","coordinates":[[[-70.9,46.2],[-70.8,46.2],[-70.8,46.3],[-70.9,46.3],[-70.9,46.2]]]}}
{"id":7,"name":"Saint-Côme–Linière","pop":3200,"sites":3,"geometry":{"type":"Polygon","coordinates":[[[-70.8,46.2],[-70.7,46.2],[-70.7,46.3],[-70.8,46.3],[-70.8,46.2]]]}}
{"id":8,"name":"Saint-Martin","pop":2500,"sites":2,"geometry":{"type":"Polygon","coordinates":[[[-70.7,46.2],[-70.6,46.2],[-70.6,46.3],[-70.7,46.3],[-70.7,46.2]]]}}
{"id":9,"name":"Saint-Joseph-de-Beauce","pop":4800,"sites":15,"geometry":{"type":"Polygon","coordinates":[[[-71.0,46.3],[-70.9,46.3],[-70.9,46.4],[-71.0,46.4],[-71.0,46.3]]]}}
{"id":10,"name":"Saint-Frédéric","pop":1000,"sites":3,"geometry":{"type":"Polygon","coordinates":[[[-70.9,46.3],[-70.8,46.3],[-70.8,46.4],[-70.9,46.4],[-70.9,46.3]]]}}
{"id":11,"name":"Tring-Jonction","pop":1400,"sites":2,"geometry":{"type":"Polygon","coordinates":[[[-70.8,46.3],[-70.7,46.3],[-70.7,46.4],[-70.8,46.4],[-70.8,46.3]]]}}
{"id":12,"name":"Saint-Évariste-de-Forsyth","pop":1900,"sites":2,"geometry":{"type":"Polygon","coordinates":[[[-70.7,46.3],[-70.6,46.3],[-70.6,46.4],[-70.7,46.4],[-70.7,46.3]]]}}
{"id":13,"name":"Sainte-Marie","pop":13000,"sites":49,"geometry":{"type":"Polygon","coordinates":[[[-71.0,46.4],[-70.9,46.4],[-70.9,46.5],[-71.0,46.5],[-71.0,46.4]]]}}
{"id":14,"name":"Vallée-Jonction","pop":1900,"sites":6,"geometry":{"type":"Polygon","coordinates":[[[-70.9,46.4],[-70.8,46.4],[-70.8,46.5],[-70.9,46.5],[-70.9,46.4]]]}}
{"id":15,"name":"Saint-Elzéar","pop":2400,"sites":4,"geometry":{"type":"Polygon","coordinates":[[[-70.8,46.4],[-70.7,46.4],[-70.7,46.5],[-70.8,46.5],[-70.8,46.4]]]}}
{"id":16,"name":"Lac-Poulin","pop":600,"sites":1,"geometry":{"type":"Polygon","coordinates":[[[-70.7,46.4],[-70.6,46.4],[-70.6,46.5],[-70.7,46.5],[-70.7,46.4]]]}}
```

```mdtest-command dir=lib
super db -attach ~/lake create -q -orderby id munis
super db -attach ~/lake load -q -use munis ~/munis.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from munis | values {id, geometry} | geo_weights_contig 'mq', true | load geo_weights"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from geo_weights | where wid == 'mq' | geo_weights_row | values {...this, wid:'mq_w'} | load geo_weights"
super db -attach ~/lake -s -c "from geo_weights | where wid == 'mq_w' | count()"
```
```mdtest-output
84
```

`mq` holds the neighbours by queen contiguity (weights 1), `mq_w` the same standardised by row.

---

**Rank the rates of contaminated sites without the noise of small populations.**  Raw and smoothed rates, per 1,000 people:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from munis | values {id, events:sites, pop} | geo_eb_rate 'mq'
  | join (from munis) as {r, m} on r.id == m.id
  | values {name:m.name, pop:r.pop, raw:round(r.raw * 1e5) / 100, eb:round(r.eb * 1e5) / 100}
  | sort -r eb | head 5"
```
```mdtest-output
{name:"Sainte-Marie",pop:13000,raw:3.77,eb:3.51}
{name:"Saint-Joseph-de-Beauce",pop:4800,raw:3.13,eb:2.72}
{name:"Vallée-Jonction",pop:1900,raw:3.16,eb:2.42}
{name:"Saint-Frédéric",pop:1000,raw:3.,eb:2.14}
{name:"Lac-Poulin",pop:600,raw:1.67,eb:1.68}
```

Sainte-Marie (13,000 people) keeps most of its rate; Saint-Frédéric (1,000 people) loses almost a third of its
rate, drawn toward the regional rate.  Lac-Poulin (600 people) gets almost the regional rate, 1.70 per 1,000.

---

**Smooth toward the neighbours.**  Two small municipalities, their regional (`eb`) and local (`eb_local`)
estimates:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from munis | values {id, events:sites, pop} | geo_eb_rate 'mq'
  | where id in [3, 16] | values {id, pop, raw:round(raw * 1e5) / 100, eb:round(eb * 1e5) / 100, eb_local:round(eb_local * 1e5) / 100}"
```
```mdtest-output
{id:3,pop:700,raw:1.43,eb:1.61,eb_local:0.92}
{id:16,pop:600,raw:1.67,eb:1.68,eb_local:1.43}
```

Both are surrounded by low rates: the local estimate draws them lower than the regional one.
