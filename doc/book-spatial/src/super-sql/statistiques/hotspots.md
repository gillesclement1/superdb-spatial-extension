# Hot Spots and Rates

Where values concentrate, how that changes over time, and which rates only look extreme because the population is small.

**Two different questions.**  A *hot spot* is an area whose neighbourhood, taken together, has high values: not one
high value, but a cluster of them (Getis-Ord Gi\*, which reads [Spatial Weights](weights.md)).  A *rate* (cases per
1 000 people) is unstable where the population is small: a village of 200 with one case has the rate of a city of
200 000 with 1 000 cases, and the most extreme rates of a map are often those of the smallest places.  Empirical
Bayes smoothing ([spatial.eb_rate](../operators/geo_eb_rate.md)) pulls each rate towards a mean, more strongly the
smaller its population.  Neither says why values are high.

| Entry | Kind | What it answers | R |
|---|---|---|---|
| [spatial.gi, spatial.gi_star](../operators/geo_gi.md) | operators | hot spots and cold spots | `spdep::localG` |
| [spatial.emerging_hotspots](../operators/geo_emerging_hotspots.md) | operator | hot and cold spots over time, and their trend | `sfdep::emerging_hotspot_analysis` |
| [spatial.eb_rate](../operators/geo_eb_rate.md) | operator | rates of small populations, smoothed | `spdep::EBest`, `EBlocal` |
