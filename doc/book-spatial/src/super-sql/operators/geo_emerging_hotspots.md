# geo_emerging_hotspots

*Operator*

Emerging hot spots: how the hot and cold spots of a value change over time, place by place

## Synopsis

```
geo_emerging_hotspots <wid>, <k>, <nsim>, <seed>, <threshold>
```
```
input:   {id: any, t: any, v: number}     (a complete cube: every place at every time)
output:  {id, tau, p_value, classification, series: [{t, gi_star, p_sim}]}    (one row per place, in order of id)
```

Library: `geo-emerging.spq` (with `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`, `st-extra.spq`, `geo-stats.spq`,
`geo-points.spq` and `geo-perm.spq`).  Equivalent in R: `sfdep::emerging_hotspot_analysis(x, .var, k, nsim,
threshold)`, itself after ArcGIS Pro's Emerging Hot Spot Analysis.  No equivalent in PostGIS.

## Description

For each place and each time, the space-time Getis-Ord Gi* says whether the place and its neighbours, now and at
the `<k>` previous times, hold high (hot) or low (cold) values compared with the whole territory at that time.
The series of Gi* of a place then gets a trend (Mann-Kendall) and a class, from sfdep's rules: `new`,
`consecutive`, `intensifying`, `persistent`, `diminishing`, `sporadic`, `oscilating` (sfdep's spelling) or
`historical` `hotspot` or `coldspot`, or `no pattern detected`.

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
- the class: the first of sfdep's rules that holds, a time being significant when p_sim ≤ `<threshold>`.

The draws come from the generator of [geo_moran_mc](geo_moran_mc.md) (seed `<seed>`): the same seed gives the same
results.  They are made with replacement among the N - 1 other observations, where sfdep draws without; at a few
dozen draws among thousands, the difference is far below the Monte Carlo error.  Times are ordered by `t` (any
type that sorts: years, dates).  An incomplete cube, an id twice at a time, fewer than 3 times or 3 places, a time
whose values are all equal, `<k>` outside 0 to the number of times - 1, `<nsim>` outside 1 to 9,999, a seed below
1, or a threshold outside (0, 1), is an error; so is a null id or time, or a value that is not a number.

sfdep's rules are reproduced as they are, with two of their quirks: `intensifying hotspot` counts the significant
times hot or cold, so a cold spot that weakens steadily can be classed as an intensifying hot spot (place 4 of the
test data: Gi* from -4.4 to -2.6, significant at every time); and `intensifying coldspot` compares the trend's
p-value with `<=` where `intensifying hotspot` uses `<`.  Read the class with the series.

Validation: on 51 polygons over 8 times, Gi* within 1e-13 of sfdep's; with the extension's draws written again in
R, sfdep's own classify_hotspot gives the same class for every place, tau within 1.2e-7 (Kendall computes in
single precision); and sfdep's own p_sim (R's generator) is within the Monte Carlo error of the extension's.
Measured on the 1,281 municipalities over 10 years (synthetic values, an emerging cluster around Montréal), k 1,
199 permutations: 23 s and 75 MB (sfdep: 1.6 min); Gi* within 1.2e-11 of sfdep's; 91.6 % of the classes the same as
sfdep's, as many as between two runs of sfdep with two seeds (91.1 %): at a threshold of 0.01 with 199
permutations, the class of a place on the edge changes with the draws.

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
super db -attach ~/lake -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from quartiers | values {id, geometry} | geo_weights_contig 'reine', true | load geo_weights"
super db -attach ~/lake -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from geo_weights | where wid == 'reine' | geo_weights_row | values {...this, wid:'reine_w'} | load geo_weights"
super db -attach ~/lake -s -c "from geo_weights | count() by wid | sort wid"
```
```mdtest-output
{wid:"reine",count:40}
{wid:"reine_w",count:40}
```

Six years of the value, rising by 1.5 a year in the three districts of the south-west corner (1, 2, 4); no time
lag (k 0: with nine districts and up to four neighbours, k 1 would leave n / card ≤ L):

```mdtest-command dir=lib
super db -attach ~/lake -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-perm.spq -I geo-emerging.spq -s -c "from quartiers | unnest t:=[2019,2020,2021,2022,2023,2024] with id, v | values {id, t, v:v + (id in [1, 2, 4] ? 1.5 * (t - 2019) : 0.0) + (id * t) % 3 * 0.2} | geo_emerging_hotspots 'reine', 0, 199, 1, 0.05 | values {id, tau:round(tau * 1000) / 1000, p_value:round(p_value * 1000) / 1000, classification}"
```
```mdtest-output
{id:1,tau:1.,p_value:0.009,classification:"oscilating hotspot"}
{id:2,tau:1.,p_value:0.009,classification:"sporadic coldspot"}
{id:3,tau:-1.,p_value:0.009,classification:"no pattern detected"}
{id:4,tau:1.,p_value:0.009,classification:"sporadic coldspot"}
{id:5,tau:null,p_value:null,classification:"no pattern detected"}
{id:6,tau:-1.,p_value:0.009,classification:"no pattern detected"}
{id:7,tau:-0.733,p_value:0.06,classification:"no pattern detected"}
{id:8,tau:-1.,p_value:0.009,classification:"no pattern detected"}
{id:9,tau:-1.,p_value:0.009,classification:"no pattern detected"}
```

The three rising districts end hot: district 1, significantly cold in 2019 and 2020 and hot in 2024, is an
oscillating hot spot; 2 and 4, significant only while cold, are sporadic cold spots.  District 5, at the centre, has
every other district as a neighbour: card = n, so its Gi* has no variance and stays null, and it has no trend.

---

The series of district 1:

```mdtest-command dir=lib
super db -attach ~/lake -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-perm.spq -I geo-emerging.spq -s -c "from quartiers | unnest t:=[2019,2020,2021,2022,2023,2024] with id, v | values {id, t, v:v + (id in [1, 2, 4] ? 1.5 * (t - 2019) : 0.0) + (id * t) % 3 * 0.2} | geo_emerging_hotspots 'reine', 0, 199, 1, 0.05 | where id == 1 | unnest series | values {t, gi_star:round(gi_star * 1000) / 1000, p_sim}"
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
