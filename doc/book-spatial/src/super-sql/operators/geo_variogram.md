# geo_variogram, geo_variogram_fit

*Operators*

The empirical semivariogram of a value measured at points, and its fit by a spherical, exponential or Gaussian
model

## Synopsis

```
geo_variogram <epsg>, <cutoff>, <width>
geo_variogram_fit <model>
```
```
geo_variogram      input: {lon: number, lat: number, v: number}   output: {bin, np, dist, gamma}   (one row per bin)
geo_variogram_fit  input: {np, dist, gamma}                        output: {model, nugget, psill, range, sse, at_limit}
```

Library: `geo-interp.spq` (with `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`, `st-extra.spq`, `geo-stats.spq`,
`geo-points.spq` and `geo-pattern.spq`).  Equivalents in R: `gstat::variogram(v ~ 1, points, cutoff, width)` and
`gstat::fit.variogram(v, vgm(psill, model, range, nugget))`.  No equivalent in PostGIS.

## At a Glance

| | |
|---|---|
| Units | `<cutoff>`, `<width>`, `dist`, `range`: metres; `gamma`, `nugget`, `psill`: the square of the units of `v`; `np`: a count of pairs |
| Coordinate assumption | points in longitude and latitude, projected to `<epsg>` in metres; degrees and Web Mercator are refused |
| Edge cases | empty bins are left out; a null, NaN or non-numeric coordinate or value: left out, given back as an error; for the fit, fewer than 3 bins, or a bin with `np` 0, `dist` 0 or a negative `gamma`: an error |
| Limitations | more than 20,000,000 pairs to examine, or more than 10,000 bins, is an error; `at_limit` true: the best range is at an end of the search, the model does not suit these bins |
| How to read the result | the range is the distance up to which a measure says something about its surroundings; the nugget is the difference between very close points, measure error included |
| Related | [geo_krige_points](geo_krige.md), [geo_idw](geo_idw.md), [Interpolation](../statistiques/interpolation.md) |

## Description

First the picture.  The 81 weather stations of southern Québec in July 2026: for every pair, how far apart they are
and how different their mean temperatures are; the pairs are grouped by distance, 40 km at a time, and each group
gives one dot.

![A chart of the semivariogram of the July 2026 mean temperatures of 81 stations: ten dots, one per bin of 40 km, rising from 1.26 °C² at 22 km to about 4.5 °C² at 381 km; the exponential model fitted to them starts at a nugget of 0.78 °C², rises, and levels off towards a sill of 4.66 °C²; its range parameter, 163 km, is marked](../../images/maps/variogram-july-stations.svg)

<small>Data Source: Environment and Climate Change Canada (MSC GeoMet API, climate-monthly). Contains information licenced under the Data Server End-use Licence of Environment and Climate Change Canada (<https://github.com/ECCC-MSC/open-data/blob/master/docs/licence/readme_en.md>). Accessed 2026-12-25. Not endorsed by Environment and Climate Change Canada.</small>

What to look at: stations close together have similar temperatures (the low dots on the left); the difference grows
with distance, then levels off.  The fitted curve gives three numbers: the **nugget** (0.78 °C², where the curve
meets distance 0: what even very close stations differ by, measure error included), the **sill** (4.66 °C², the
level it tends to: stations far apart are no more alike than any two), and the **range** (for the exponential
model, the parameter 163 km, where the curve has covered 63 % of the way from the nugget to the sill; it is close
to the sill at about three times that).  The script
[variogram-stations.sh](../../scripts/maps/variogram-stations.sh) draws the chart from the data.

The semivariogram says how different two measures are, on average, as a function of the distance between them:
`gamma(h) = Σ (v_i - v_j)² / (2 np)` over the `np` pairs at about distance h.  It rises from the nugget (the
difference between very close points, measure error included) to a sill, reached at the range: beyond it, the
measures are no longer related.  It is the input of kriging, and a reading in itself: the distance up to which a
measure says something about its surroundings.

**geo_variogram** projects the points to `<epsg>` (a projection in metres, such as Quebec Lambert 32198: degrees and Web
Mercator are refused, as by the other planar operators), takes every pair within `<cutoff>` metres, and puts them in bins of `<width>`, as gstat: bin 0 holds the
distances from 0 to `<width>` (both included), bin k those above k × width up to (k + 1) × width.  `dist` is the
mean distance of the pairs of the bin; empty bins are left out.  The pairs are found by a grid of cells of
`<cutoff>`; more than 20,000,000 pairs to examine, or more than 10,000 bins, is an error.  A null, NaN or
non-numeric coordinate or value is left out and given back as an error.

**geo_variogram_fit** fits `gamma(h) = nugget + psill × f(h / range)` to the bins, with gstat's models (`vgm`):
`"Sph"`, f(t) = 1.5 t - 0.5 t³ up to t = 1, then 1; `"Exp"`, f(t) = 1 - exp(-t); `"Gau"`, f(t) = 1 - exp(-t²).  The
fit is gstat's default, weighted least squares with weights `np / dist²` (`fit.method = 7`), nugget and psill
at least 0; `sse` is the weighted sum of squares left (gstat's `attr(fit, "SSErr")`).  For a given range, nugget
and psill are a linear least squares; the range is searched on a grid of 241 values from 1/1000 to 100 times the
largest distance, then refined by golden section.  gstat iterates from the starting values given to vgm() and can
stop short (it warns "No convergence"); the search here reaches the minimum, so its `sse` is at most gstat's.
`at_limit` is true when the best range is at an end of the grid: the model does not suit these bins (no sill
within the distances, or no structure at all).  Fewer than 3 bins, or a bin with `np` 0, `dist` 0 or a negative
`gamma`, is an error.  The input can be the output of geo_variogram, or bins chosen otherwise (the first ones only,
for instance).

Measured on the 1,281 municipalities (log of the density, at a point inside each), cutoff 300 km, width 20 km:
0.14 s and 130 MB for the variogram (gstat: 0.015 s), the same 15 bins within 1e-14; the spherical fit, 0.07 s,
with an sse at most gstat's best of six starts.  On the 400 test points, the spherical fit has gstat's parameters
within 1e-6, and the Gaussian a smaller sse than gstat's (which had stopped short).

## Examples

---

```mdtest-input stations.json
{"sid": 1, "lon": -71.18855, "lat": 46.88545, "z": 51.3}
{"sid": 2, "lon": -71.13005, "lat": 46.93058, "z": 17.6}
{"sid": 3, "lon": -71.4855, "lat": 46.81641, "z": 54.5}
{"sid": 4, "lon": -71.04955, "lat": 46.7283, "z": 38.6}
{"sid": 5, "lon": -71.26547, "lat": 46.76164, "z": 44.0}
{"sid": 6, "lon": -71.49344, "lat": 46.75418, "z": 44.2}
{"sid": 7, "lon": -71.36026, "lat": 46.92909, "z": 68.8}
{"sid": 8, "lon": -71.10143, "lat": 46.73469, "z": 46.4}
{"sid": 9, "lon": -71.19127, "lat": 46.73167, "z": 56.2}
{"sid": 10, "lon": -71.39527, "lat": 46.75387, "z": 64.4}
{"sid": 11, "lon": -71.00879, "lat": 46.9181, "z": 31.1}
{"sid": 12, "lon": -71.23039, "lat": 46.86946, "z": 34.1}
{"sid": 13, "lon": -71.39761, "lat": 46.93524, "z": 70.7}
{"sid": 14, "lon": -71.05313, "lat": 46.7747, "z": 64.8}
{"sid": 15, "lon": -71.31941, "lat": 46.74149, "z": 48.7}
{"sid": 16, "lon": -71.34932, "lat": 46.85078, "z": 43.8}
{"sid": 17, "lon": -71.49831, "lat": 46.86948, "z": 50.0}
{"sid": 18, "lon": -71.09074, "lat": 46.82019, "z": 51.2}
{"sid": 19, "lon": -71.3421, "lat": 46.8203, "z": 49.7}
{"sid": 20, "lon": -71.01245, "lat": 46.70572, "z": 66.4}
{"sid": 21, "lon": -71.1251, "lat": 46.91122, "z": 46.0}
{"sid": 22, "lon": -71.31691, "lat": 46.84463, "z": 73.5}
{"sid": 23, "lon": -71.49546, "lat": 46.71168, "z": 59.0}
{"sid": 24, "lon": -71.40174, "lat": 46.88893, "z": 52.8}
{"sid": 25, "lon": -71.03517, "lat": 46.93551, "z": 55.5}
{"sid": 26, "lon": -71.23765, "lat": 46.8939, "z": 50.5}
{"sid": 27, "lon": -71.44597, "lat": 46.8871, "z": 61.3}
{"sid": 28, "lon": -71.48168, "lat": 46.93645, "z": 22.4}
{"sid": 29, "lon": -71.45441, "lat": 46.78519, "z": 15.1}
{"sid": 30, "lon": -71.33002, "lat": 46.93105, "z": 29.7}
{"sid": 31, "lon": -71.22743, "lat": 46.77811, "z": 78.8}
{"sid": 32, "lon": -71.4609, "lat": 46.73722, "z": 54.7}
{"sid": 33, "lon": -71.15541, "lat": 46.94918, "z": 26.6}
{"sid": 34, "lon": -71.00665, "lat": 46.83338, "z": 64.6}
{"sid": 35, "lon": -71.29706, "lat": 46.75933, "z": 23.0}
{"sid": 36, "lon": -71.27217, "lat": 46.80544, "z": 41.5}
{"sid": 37, "lon": -71.47215, "lat": 46.92902, "z": 28.6}
{"sid": 38, "lon": -71.08079, "lat": 46.73264, "z": 44.1}
{"sid": 39, "lon": -71.13417, "lat": 46.93745, "z": 18.9}
{"sid": 40, "lon": -71.44668, "lat": 46.80864, "z": 35.7}
```

The variogram of the forty stations, up to 20 km in bins of 2 km:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -s -c "values {lon, lat, v:z} | geo_variogram 32198, 20000.0, 2000.0 | values {bin, np, dist:round(dist), gamma:round(gamma * 1e4) / 1e4}" ~/stations.json
```
```mdtest-output
{bin:0,np:3,dist:1171.,gamma:7.57}
{bin:1,np:23,dist:2976.,gamma:216.3528}
{bin:2,np:30,dist:5237.,gamma:347.7792}
{bin:3,np:31,dist:7155.,gamma:305.9752}
{bin:4,np:50,dist:8981.,gamma:271.1925}
{bin:5,np:51,dist:10921.,gamma:198.5979}
{bin:6,np:54,dist:12953.,gamma:197.7287}
{bin:7,np:51,dist:15015.,gamma:244.5063}
{bin:8,np:67,dist:16971.,gamma:373.4798}
{bin:9,np:61,dist:18990.,gamma:288.4022}
```

The same as gstat's `variogram(z ~ 1, s, cutoff = 20000, width = 2000)`: `np` 3, 23, 30 …, `gamma` 7.57, 216.3528,
347.7792 …

---

A spherical model on the first five bins (up to 10 km), and a Gaussian one:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -s -c "values {lon, lat, v:z} | geo_variogram 32198, 20000.0, 2000.0 | where bin < 5 | fork (geo_variogram_fit 'Sph') (geo_variogram_fit 'Gau') | values {model, nugget:round(nugget * 1e3) / 1e3, psill:round(psill * 1e3) / 1e3, range:round(range), sse:round(sse * 1e7) / 1e7, at_limit} | sort model" ~/stations.json
```
```mdtest-output
{model:"Gau",nugget:0.,psill:321.423,range:2904.,sse:0.0071014,at_limit:false}
{model:"Sph",nugget:0.,psill:314.159,range:6475.,sse:0.0173586,at_limit:false}
```

gstat, from the best of six starting values: spherical, psill 314.0254, range 6,468 m, sse 0.0173587 (the same
minimum, to its tolerance); Gaussian, psill 335.6951, range 3,180 m, sse 0.0080980, which the extension improves
to 0.0071014.  Both put the nugget at 0: the stations close to each other measure nearly the same value.

## Common uses

*Speed at scale: [Spatial statistics](../../benchmarks.md#statistics) in Benchmarks.*

Use the variogram to see how fast a measure changes with distance, before kriging.  `gamma` is half the mean
squared difference of pairs about `dist` apart: low at short distances means nearby stations agree.  A fitted
model gives the `nugget` (the difference at distance 0: measurement noise), the `psill` and the `range` (the
distance beyond which stations no longer resemble each other).

Fifteen weather stations around Québec City, at the places of the municipalities they are named after, with a
made-up mean annual temperature `t` (°C) that falls toward the north, and three places to estimate:

```mdtest-input meteo.json
{"sid":1,"place":"L'Ancienne-Lorette","lon":-71.39,"lat":46.79,"t":3.8}
{"sid":2,"place":"Lévis","lon":-71.18,"lat":46.8,"t":3.9}
{"sid":3,"place":"Stoneham","lon":-71.37,"lat":47.0,"t":3.0}
{"sid":4,"place":"Lac-Beauport","lon":-71.29,"lat":46.96,"t":3.2}
{"sid":5,"place":"Château-Richer","lon":-71.03,"lat":46.97,"t":3.1}
{"sid":6,"place":"Saint-Augustin-de-Desmaures","lon":-71.46,"lat":46.74,"t":4.0}
{"sid":7,"place":"Sainte-Catherine-de-la-Jacques-Cartier","lon":-71.62,"lat":46.85,"t":3.6}
{"sid":8,"place":"Shannon","lon":-71.51,"lat":46.88,"t":3.8}
{"sid":9,"place":"Sainte-Brigitte-de-Laval","lon":-71.2,"lat":47.0,"t":2.8}
{"sid":10,"place":"L'Ange-Gardien","lon":-71.1,"lat":46.92,"t":3.1}
{"sid":11,"place":"Boischatel","lon":-71.15,"lat":46.9,"t":3.6}
{"sid":12,"place":"Saint-Lambert-de-Lauzon","lon":-71.21,"lat":46.59,"t":4.8}
{"sid":13,"place":"Pont-Rouge","lon":-71.7,"lat":46.76,"t":4.4}
{"sid":14,"place":"Lac-Delage","lon":-71.4,"lat":46.96,"t":3.2}
{"sid":15,"place":"Saint-Gabriel-de-Valcartier","lon":-71.47,"lat":46.94,"t":3.4}
```
```mdtest-input cibles.json
{"cid":"Québec, Parliament Hill","lon":-71.214,"lat":46.809}
{"cid":"Wendake","lon":-71.36,"lat":46.87}
{"cid":"Saint-Ferréol-les-Neiges","lon":-70.85,"lat":47.12}
```

---

**How does the temperature difference grow with distance?**  Bins of 5 km up to 30 km:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -s -c "values {lon, lat, v:t} | geo_variogram 32198, 30000.0, 5000.0 | values {bin, np, dist:round(dist), gamma:round(gamma * 1000) / 1000}" ~/meteo.json
```
```mdtest-output
{bin:0,np:2,dist:4696.,gamma:0.073}
{bin:1,np:8,dist:7689.,gamma:0.03}
{bin:2,np:13,dist:12428.,gamma:0.123}
{bin:3,np:15,dist:17618.,gamma:0.1}
{bin:4,np:18,dist:22438.,gamma:0.185}
{bin:5,np:18,dist:27161.,gamma:0.241}
```

Gamma keeps rising: stations further apart differ more, the mark of a trend (north colder than south) rather than of a fixed range.

---

**Fit a model.**  A spherical model runs to the limit of its range (`at_limit`); a Gaussian one fits:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -s -c "values {lon, lat, v:t} | geo_variogram 32198, 30000.0, 5000.0 | fork (geo_variogram_fit 'Sph') (geo_variogram_fit 'Gau') | values {model, nugget:round(nugget * 1000) / 1000, psill:round(psill * 1000) / 1000, range:round(range), at_limit} | sort model" ~/meteo.json
```
```mdtest-output
{model:"Gau",nugget:0.044,psill:4.097,range:122694.,at_limit:false}
{model:"Sph",nugget:0.002,psill:14.05,range:2716122.,at_limit:true}
```

The Gaussian model, with its range of 123 km, is the one passed to [geo_krige_points](geo_krige.md#common-uses).
