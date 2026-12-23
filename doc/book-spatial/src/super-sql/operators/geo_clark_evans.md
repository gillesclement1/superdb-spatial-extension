# geo_clark_evans

*Operator*

Clark and Evans' nearest-neighbour index: are the points closer to each other than chance would put them?

## Synopsis

```
geo_clark_evans <area>, <perimeter>
```
```
input:   {d: float64}     (for each point, the distance in metres to its nearest neighbour)
output:  {n, d_obs, d_exp, r, z, p, r_donnelly, z_donnelly, p_donnelly}     (one row)
```

Library: `geo-points.spq` (with `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`, `st-extra.spq` and
`geo-stats.spq`).  Equivalent in R: `spatstat.explore::clarkevans.test(X, correction = "none" | "Donnelly",
alternative = "two.sided")` (asymptotic test).  No equivalent in PostGIS.

## Description

`d_obs` is the mean distance from each point to its nearest neighbour; `d_exp = 1 / (2 sqrt(n / A))` is its
expectation for n points placed at random (a Poisson process) in a region of area `<area>` m².  Their ratio `r` is
below 1 for clustered points, near 1 for random ones, above 1 for regular ones (up to 2.15 for a hexagonal
lattice).  The test: `z = (r - 1) / se`, with `se = sqrt((4 - π) A / (4π)) / n / d_exp`, `p` two-sided.

Points near the edge of the region have their neighbours cut off, which lengthens their distances.  Donnelly's
correction (1978) adds `(0.0514 + 0.0412 / sqrt(n)) P / n` to `d_exp`, `P` the perimeter `<perimeter>` in
metres; `r_donnelly`, `z_donnelly` and `p_donnelly` are null when `<perimeter>` is null.  spatstat offers it for
rectangles only; the formula was fitted on squares and rectangles: for a long or ragged region, it is an
approximation.

The distances come from [geo_knn_others](geo_knn.md) `<layer>, 1` (geodesic), or from any other source.  spatstat
measures them in the plane of a projection: on the 3,617 schools of Québec in Québec Lambert, the planar distances
differ from the geodesic ones by -0.7 % to +0.8 % (0.2 % on average), the scale of the projection.  Duplicate
points give distances of 0, which pull `r` down: they are clusters of one place.  The study area matters as much
as the points: the same points in a larger region look more clustered.  Fewer than 2 distances, or an area that is
not above 0, give an error; a distance that is null, negative or not a number, an error row, left out; a perimeter
must be null or a number of at least 0.

## Examples

---

```mdtest-input lieux.json
{"tid":1,"nom":"Château Frontenac","lon":-71.2056,"lat":46.8118,"w":3}
{"tid":2,"nom":"Parlement","lon":-71.2141,"lat":46.8087,"w":2}
{"tid":3,"nom":"Gare du Palais","lon":-71.2140,"lat":46.8173,"w":2}
{"tid":4,"nom":"Musée des beaux-arts","lon":-71.2245,"lat":46.8008,"w":1}
{"tid":5,"nom":"Université Laval","lon":-71.2757,"lat":46.7818,"w":5}
{"tid":6,"nom":"Aéroport","lon":-71.3933,"lat":46.7911,"w":1}
{"tid":7,"nom":"Limoilou","lon":-71.2280,"lat":46.8300,"w":2}
{"tid":8,"nom":"Sainte-Foy","lon":-71.2900,"lat":46.7700,"w":2}
{"tid":9,"nom":"Charlesbourg","lon":-71.2700,"lat":46.8600,"w":2}
{"tid":10,"nom":"Beauport","lon":-71.1900,"lat":46.8600,"w":2}
{"tid":11,"nom":"Lévis","lon":-71.1800,"lat":46.8000,"w":3}
{"tid":12,"nom":"Saint-Augustin","lon":-71.4500,"lat":46.7400,"w":1}
```

The twelve places of Québec City, in the 485 km² of the city:

```mdtest-command dir=lib
super db init -q ~/lake
for t in "key geo_knn_points" "key geo_knn_counts" "tid lieux"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use lieux ~/lieux.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from lieux | values {layer:'lieux', tid, lon, lat} | geo_prepare_knn"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "from lieux | values {pid:tid, lon, lat} | geo_knn_others 'lieux', 1 | values {d} | geo_clark_evans 485.0e6, null | values {n, d_obs:round(d_obs), d_exp:round(d_exp), r:round(r * 1000) / 1000, z:round(z * 100) / 100, p:round(p * 1e4) / 1e4}"
```
```mdtest-output
{n:12,d_obs:2867.,d_exp:3179.,r:0.902,z:-0.65,p:0.5161}
```

The places are a little closer to each other than random places would be (r 0.90), but with twelve points the
difference is well within chance (p 0.52): the test cannot tell this pattern from a random one.
