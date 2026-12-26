# geo_emerging_hotspots

*Operator*

Emerging hot spots: how the hot and cold spots of a value change over time, place by place

## Synopsis

```
geo_emerging_hotspots <wid>, <k>, <nsim>, <seed>, <threshold>
geo_emerging_hotspots_rules <wid>, <k>, <nsim>, <seed>, <threshold>, <rules>
```
```
input:   {id: any, t: any, v: number}     (a complete cube: every place at every time)
output:  {id, tau, p_value, classification, series: [{t, gi_star, p_sim}]}    (one row per place, in order of id)
```

Library: `geo-emerging.spq` (with `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`, `st-extra.spq`, `geo-stats.spq`,
`geo-points.spq` and `geo-perm.spq`).  Equivalent in R: `sfdep::emerging_hotspot_analysis(x, .var, k, nsim,
threshold)`, itself after ArcGIS Pro's Emerging Hot Spot Analysis.  No equivalent in PostGIS.

## At a Glance

| | |
|---|---|
| Units | `gi_star`: a z-score; `p_sim`: a permutation p-value; `tau`: Kendall's tau-b, from -1 to 1; `p_value`: two-sided |
| Edge cases | an incomplete cube, an id twice at a time, fewer than 3 times or 3 places, a time whose values are all equal, a null id or time, or a value that is not a number: an error; when n / card ≤ L (few places, many lags), Gi* is null, and so are `tau` and `p_value` |
| Limitations | `<k>` from 0 to the number of times - 1, `<nsim>` from 1 to 9,999, a seed from 1, a threshold in (0, 1); the weights `<wid>` give the neighbours only, their values are not used; the draws are with replacement, where sfdep draws without |
| How to read the result | the class sums up the series of Gi* of a place; at a low threshold with few permutations, the class of a place on the edge changes with the draws |
| Related | [geo_gi, geo_gi_star](geo_gi.md), [geo_moran_mc](geo_moran_mc.md) for the generator, [Hot Spots and Rates](../statistiques/hotspots.md) |

## Description

For each place and each time, the space-time Getis-Ord Gi* says whether the place and its neighbours, now and at
the `<k>` previous times, hold high (hot) or low (cold) values compared with the whole territory at that time.
The series of Gi* of a place then gets a trend (Mann-Kendall) and a class: `new`, `consecutive`, `intensifying`,
`persistent`, `diminishing`, `sporadic`, `oscillating` or `historical` `hotspot` or `coldspot`, or `no pattern
detected`.  geo_emerging_hotspots classes by the definitions of ArcGIS Pro; geo_emerging_hotspots_rules with
`<rules>` `"sfdep"` reproduces sfdep's rules as they are, quirks included (to compare with R), and with `"arcgis"`
is geo_emerging_hotspots.

As sfdep, with the pairs i ≠ j of the weights `<wid>` in `geo_weights` ([geo_weights_*](geo_weights.md); their
weights are not used):

- the neighbours of a place are itself and its neighbours, each weighing 1 / card (spdep's include.self, then
  style "W"); at time t, the same places at t, t - 1, …, t - k count too (fewer at the first times);
- Gi* at (i, t) = (Σ w x - L mean_t) / sqrt(s²_t (n L / card - L²) / (n - 1)), L the number of times present (1
  to k + 1), mean_t and s²_t the mean and variance (divided by n) of the n places at time t.  When n / card ≤ L
  (few places, many lags) this variance is not positive and Gi* is null (sfdep: NaN);
- `p_sim`, by `<nsim>` conditional permutations: the L card neighbours are drawn among all the other observations
  of the cube, every place and every time; p_sim = (min(#{G ≥ G_sim}, #{G ≤ G_sim}) + 1) / (nsim + 1);
- the trend: Kendall's MannKendall on the series of Gi*, `tau` (tau-b) and `p_value` (two-sided, normal with
  continuity correction, variance corrected for ties); null when a Gi* of the place is null;
- the class, below, a time being significant when p_sim ≤ `<threshold>`.

The draws come from the generator of [geo_moran_mc](geo_moran_mc.md) (seed `<seed>`): the same seed gives the same
results.  They are made with replacement among the N - 1 other observations, where sfdep draws without; at a few
dozen draws among thousands, the difference is far below the Monte Carlo error.  Times are ordered by `t` (any
type that sorts: years, dates).  An incomplete cube, an id twice at a time, fewer than 3 times or 3 places, a time
whose values are all equal, `<k>` outside 0 to the number of times - 1, `<nsim>` outside 1 to 9,999, a seed below
1, or a threshold outside (0, 1), is an error; so is a null id or time, or a value that is not a number.

**The classes (ArcGIS Pro, the default).**  H and C are the numbers of significant hot and cold times (Gi* above
or below 0 and p_sim ≤ threshold), n the number of times; the trend is significant when its p-value ≤ threshold.  A
hot spot intensifies when its Gi* rises; a cold spot intensifies when its Gi* falls.

| Condition | Hot spot (cold spot: the same, the other way) |
|---|---|
| H ≥ 90 % of n, hot at the final time | `intensifying` (significant rise), `diminishing` (significant fall), `persistent` (no significant trend; hot at the final time: our reading ¹) |
| H ≥ 90 % of n, not hot at the final time | `historical` ¹ |
| hot at the final time, H < 90 % of n, ever significantly cold | `oscillating` (before `new`: our reading ²) |
| … never cold, the final time its only hot one | `new` ² |
| … its hot times a single run of 2 or more ending at the final time | `consecutive` |
| … otherwise | `sporadic` |
| none of these | `no pattern detected` |

The order of the rows is the extension's; where two of ArcGIS's definitions overlap, its documentation does not say
which comes first, and the table gives our reading:

1. ArcGIS's `persistent` (90 % of the times hot, no trend) does not mention the final time, and its `historical` is
   a place hot 90 % of the times but not at the final one: both fit such a place.  We read `historical` for it, and
   `persistent` only when the final time is hot.
2. A place cold long ago and hot only at the final time fits `new` (never hot before) and `oscillating` (hot now,
   cold before).  We read `oscillating`, whose history is the more specific.

**sfdep's rules** (`<rules>` `"sfdep"`) are its list of 17 tests in its order, the first that holds.  They differ
from ArcGIS's where sfdep's code departs from the definitions it follows:

- `intensifying hotspot` counts the significant times hot *or cold*, so a cold spot that weakens steadily is classed
  as an intensifying hot spot.  Place 4 of the test data: over 8 times, Gi* -2.95, then -4.38, rising to -2.56,
  significantly cold at each time, the rise significant (tau 0.64, p 0.035): sfdep says `intensifying hotspot`, ArcGIS's rules `diminishing coldspot`;
- a place 90 % of the time a hot spot but not at the final time is `persistent` for sfdep, `historical` for ArcGIS;
- a place hot on and off but not at the final time is `sporadic` for sfdep, no pattern for ArcGIS (sporadic needs
  the final time);
- the trend's p-value is compared with `<` for intensifying hot spots and `<=` elsewhere; the class is spelled
  `oscilating`.

Validation: on 51 polygons over 8 times, Gi* within 1e-13 of sfdep's; with the extension's draws written again in
R, sfdep's own classify_hotspot gives the same class for every place (rules `"sfdep"`), tau within 1.2e-7 (Kendall computes in
single precision); and sfdep's own p_sim (R's generator) is within the Monte Carlo error of the extension's.
Measured on the 1,281 municipalities over 10 years (synthetic values, an emerging cluster around Montréal), k 1,
199 permutations: 4 s and 75 MB (sfdep: 1.6 min); Gi* within 1.2e-11 of sfdep's; with rules `"sfdep"`, 91.6 % of
the classes the same as sfdep's, as many as between two runs of sfdep with two seeds (91.1 %): at a threshold of 0.01 with 199
permutations, the class of a place on the edge changes with the draws.  ArcGIS's rules are checked on series built
by hand, one or more for each class.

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

The nine districts of [Spatial Statistics](../statistiques/intro.md), with their queen weights:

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

Six years of the value, rising by 1.5 a year in the three districts of the south-west corner (1, 2, 4); no time
lag (k 0: with nine districts and up to four neighbours, k 1 would leave n / card ≤ L):

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-perm.spq -I geo-emerging.spq -s -c "from quartiers | unnest t:=[2019,2020,2021,2022,2023,2024] with id, v | values {id, t, v:v + (id in [1, 2, 4] ? 1.5 * (t - 2019) : 0.0) + (id * t) % 3 * 0.2} | geo_emerging_hotspots 'reine', 0, 199, 1, 0.05 | values {id, tau:round(tau * 1000) / 1000, p_value:round(p_value * 1000) / 1000, classification}"
```
```mdtest-output
{id:1,tau:1.,p_value:0.009,classification:"oscillating hotspot"}
{id:2,tau:1.,p_value:0.009,classification:"no pattern detected"}
{id:3,tau:-1.,p_value:0.009,classification:"no pattern detected"}
{id:4,tau:1.,p_value:0.009,classification:"no pattern detected"}
{id:5,tau:null,p_value:null,classification:"no pattern detected"}
{id:6,tau:-1.,p_value:0.009,classification:"no pattern detected"}
{id:7,tau:-0.733,p_value:0.06,classification:"no pattern detected"}
{id:8,tau:-1.,p_value:0.009,classification:"no pattern detected"}
{id:9,tau:-1.,p_value:0.009,classification:"no pattern detected"}
```

The three rising districts end hot: district 1, significantly cold in 2019 and 2020 and hot in 2024, is an
oscillating hot spot; 2 and 4, significantly cold in the first years only, have no pattern by ArcGIS's rules
(sfdep, with `geo_emerging_hotspots_rules 'reine', 0, 199, 1, 0.05, 'sfdep'`: sporadic cold spots).  District 5, at the centre, has
every other district as a neighbour: card = n, so its Gi* has no variance and stays null, and it has no trend.

---

The series of district 1:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-perm.spq -I geo-emerging.spq -s -c "from quartiers | unnest t:=[2019,2020,2021,2022,2023,2024] with id, v | values {id, t, v:v + (id in [1, 2, 4] ? 1.5 * (t - 2019) : 0.0) + (id * t) % 3 * 0.2} | geo_emerging_hotspots 'reine', 0, 199, 1, 0.05 | where id == 1 | unnest series | values {t, gi_star:round(gi_star * 1000) / 1000, p_sim}"
```
```mdtest-output
{t:2019,gi_star:-1.815,p_sim:0.005}
{t:2020,gi_star:-1.424,p_sim:0.05}
{t:2021,gi_star:-0.917,p_sim:0.26}
{t:2022,gi_star:-0.344,p_sim:0.44}
{t:2023,gi_star:0.413,p_sim:0.2}
{t:2024,gi_star:0.922,p_sim:0.04}
```

From cold (-1.8, significant) to hot (0.9, significant at 0.05): tau 1, a steady rise.

## Common uses

*Speed at scale: [Spatial statistics](../../benchmarks.md#statistics) in Benchmarks.*

![Map of Montréal in hexagons of 1 km²: consecutive hot spots of motor vehicle thefts cover the centre and the north of the island, with persistent hot spots in Saint-Michel and Villeray and fading ones in Montréal-Nord; the West Island and Rivière-des-Prairies are persistent cold spots](../../images/map-emerging-vehicle-thefts.svg)

> Data: *Actes criminels*, Service de police de la Ville de Montréal (SPVM), Ville de Montréal open data, licensed
> under CC BY 4.0 (<https://creativecommons.org/licenses/by/4.0/>). Accessed 2026-12-25. Changes: events binned into
> hexagons of 1 km² and aggregated by year; emerging hot spot analysis. The source already generalizes each event to a
> street intersection. These data are not official SPVM crime statistics. This map is not endorsed by the Ville de
> Montréal or the SPVM.<br>
> Basemap: Ville de Montréal open data — *Limites administratives de l'agglomération de Montréal (arrondissements et
> villes liées)* and *Limites terrestres de l'île de Montréal (archives)*, CC BY 4.0
> (<https://creativecommons.org/licenses/by/4.0/>), accessed 2026-12-25; modified for display; not endorsed by the
> Ville de Montréal.

Motor vehicle thefts have been hot several years in a row up to 2025 (consecutive hot spots) across the centre and
the north of the island; the hot spot is old and steady in Saint-Michel and Villeray, fading in Montréal-Nord, while
the West Island and Rivière-des-Prairies stay cold.

**How the map is made.**  The thefts of motor vehicles (category *Vol de véhicule à moteur*) of 2015 to 2025 are
counted per hexagon of 1 km² and per year
([data/spvm](https://github.com/gillesclement1/superdb-spatial-extension/tree/main/data/spvm)); the cube holds every
hexagon on land at every year, 0 where nothing was reported.  The weights are the six neighbours of each hexagon,
`<k>` = 1 adds the previous year, 199 permutations, threshold 0.05.  The script
[ehs.sh](../../scripts/maps/ehs.sh) draws the map from the data.

The same steps on 20 hexagons of the north of the centre, one row per hexagon with its counts of 2015 to 2025
(`<k>` = 0: with 20 places, the previous year would leave too few places per neighbourhood, see the Description).  The
example also reads `geo-hex.spq`:

```mdtest-input thefts.json
{"id":1,"c":-375,"r":195,"n":[9,14,21,7,21,14,27,22,20,38,18]}
{"id":2,"c":-375,"r":196,"n":[0,0,0,1,0,2,5,6,3,4,3]}
{"id":3,"c":-375,"r":197,"n":[0,0,1,2,4,3,5,10,8,5,5]}
{"id":4,"c":-375,"r":198,"n":[14,2,9,6,2,7,20,12,10,11,8]}
{"id":5,"c":-374,"r":195,"n":[10,8,17,14,16,26,30,33,35,39,35]}
{"id":6,"c":-374,"r":196,"n":[11,2,6,4,13,9,12,13,12,8,9]}
{"id":7,"c":-374,"r":197,"n":[1,4,2,1,10,6,10,10,18,7,9]}
{"id":8,"c":-374,"r":198,"n":[1,3,1,1,2,4,13,17,13,7,7]}
{"id":9,"c":-373,"r":195,"n":[3,8,7,6,4,4,14,30,12,20,21]}
{"id":10,"c":-373,"r":196,"n":[11,10,11,9,14,11,10,33,44,29,23]}
{"id":11,"c":-373,"r":197,"n":[8,2,9,11,16,11,17,28,30,16,14]}
{"id":12,"c":-373,"r":198,"n":[14,8,8,11,20,24,27,37,38,27,23]}
{"id":13,"c":-372,"r":195,"n":[1,1,0,0,1,1,0,1,1,1,0]}
{"id":14,"c":-372,"r":196,"n":[7,5,3,2,4,2,8,6,12,12,7]}
{"id":15,"c":-372,"r":197,"n":[6,7,14,12,17,21,12,33,22,13,10]}
{"id":16,"c":-372,"r":198,"n":[7,9,8,4,13,13,15,24,26,14,23]}
{"id":17,"c":-371,"r":195,"n":[2,0,0,0,1,1,2,2,5,2,9]}
{"id":18,"c":-371,"r":196,"n":[0,0,1,0,0,1,0,2,2,6,0]}
{"id":19,"c":-371,"r":197,"n":[7,9,10,10,10,10,18,48,46,29,34]}
{"id":20,"c":-371,"r":198,"n":[12,9,9,11,18,22,18,43,52,38,34]}
```

```mdtest-command dir=lib
super db -attach ~/lake create -q -orderby c thefts
super db -attach ~/lake load -q -use thefts ~/thefts.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-hex.spq -o /dev/null -c "from thefts | values {id, geometry:geo_hex_polygon(c, r, 1.0)} | geo_weights_contig 'thefts', true | load geo_weights"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-perm.spq -I geo-emerging.spq -s -c "
  from thefts | values {id, n}
  | unnest i:=[0,1,2,3,4,5,6,7,8,9,10] with id, n | values {id, t:2015 + i, v:n[i]}
  | geo_emerging_hotspots 'thefts', 0, 199, 1, 0.05
  | aggregate places:=count() by classification | sort -r places, classification"
```
```mdtest-output
{classification:"no pattern detected",places:17}
{classification:"consecutive hotspot",places:3}
```

Against these 20 hexagons only, three stand out as consecutive hot spots; against the whole island (the map), most
of them do.

---

Use it with a value per place and per period (years of declared contaminated sites, of collisions, of
fires): it says whether a hot spot is new, growing, steady or fading.  Read `classification` with `tau`, the trend
of Gi* over time (Mann-Kendall), and `p_value`, its significance.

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

**Which hot spots are growing?**  Six years of rates, made up from the rate of each municipality, rising each year in the north-west corner:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-perm.spq -I geo-emerging.spq -s -c "
  from munis | unnest t:=[2019, 2020, 2021, 2022, 2023, 2024] with id, sites, pop
  | values {id, t, v:1000.0 * sites / pop * (id in [9, 10, 13, 14] ? 0.6 + 0.15 * (t - 2019) : 1.0) + (id * t) % 3 * 0.05}
  | geo_emerging_hotspots 'mq', 0, 199, 1, 0.05
  | where classification != 'no pattern detected'
  | values {id, classification, tau:round(tau * 100) / 100}"
```
```mdtest-output
{id:1,classification:"sporadic coldspot",tau:1.}
{id:2,classification:"sporadic coldspot",tau:0.73}
{id:3,classification:"diminishing coldspot",tau:1.}
{id:9,classification:"consecutive hotspot",tau:0.87}
{id:10,classification:"consecutive hotspot",tau:-0.87}
{id:13,classification:"consecutive hotspot",tau:1.}
{id:14,classification:"consecutive hotspot",tau:-0.2}
{id:15,classification:"new hotspot",tau:-1.}
```

The four municipalities of the north-west corner are consecutive hot spots: hot over the last periods in a row.
Saint-Elzéar (15), next to them, is a new hot spot, hot in the last period only.  In the south, cold spots appear
from time to time (sporadic) or fade (diminishing).  `tau` is the trend of each place's own Gi* z: a place can
stay hot while its z falls, when its neighbours rise faster than itself.
