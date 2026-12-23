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

## Description

A village of 80 people with one case has a rate of 1.25 %, a city of 100 000 with 1 000 cases 1 %: the first rate
says little, a single case more or less changes it by half.  The empirical Bayes estimate (Marshall, 1991) keeps
the rates of large populations and draws those of small ones toward a reference rate, in proportion to how little
they can be trusted.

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
