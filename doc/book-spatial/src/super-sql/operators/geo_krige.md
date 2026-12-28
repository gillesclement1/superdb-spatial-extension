# geo_krige_points, geo_krige_cv, geo_idw_cv

*Operators*

Ordinary kriging of a value measured at points, with its variance, and the leave-one-out cross-validation of
kriging and of inverse distance weighting

## Synopsis

```
geo_krige_points <epsg>, <model>, <nmax>, <maxdist>
geo_krige_cv <epsg>, <model>, <nmax>, <maxdist>
geo_idw_cv <epsg>, <p>, <nmax>, <maxdist>
```
```
geo_krige_points  input: {tid: any, lon: number, lat: number, v: number}   (a point)
                         {cid: any, lon: number, lat: number}              (a target)
                  output: {cid, n, pred, var}                              (one row per target, in order of cid)
geo_krige_cv      input: {tid, lon, lat, v}   output: {tid, n, observed, pred, var, residual, zscore}
geo_idw_cv        input: {tid, lon, lat, v}   output: {tid, n, observed, pred, residual}
<model>: {model: "Sph" | "Exp" | "Gau", nugget: number, psill: number, range: number}   (geo_variogram_fit's output)
```

Library: `geo-krige.spq` (with `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`, `st-extra.spq`, `geo-stats.spq`,
`geo-points.spq`, `geo-pattern.spq` and `geo-interp.spq`).  Equivalents in R: `gstat::krige(v ~ 1, points,
targets, model, nmax, maxdist)` and `gstat::krige.cv(v ~ 1, points, model, nmax, maxdist)` (without a model and
with `set = list(idp = p)` for IDW).  No equivalent in PostGIS.

## At a Glance

| | |
|---|---|
| Units | `pred`, `residual`: the units of `v`; `var`: their square; `zscore`: no unit; `<maxdist>`: metres |
| Coordinate assumption | points and targets in longitude and latitude, projected to `<epsg>` in metres; degrees and Web Mercator are refused |
| Edge cases | a target with no point: `n` 0, `pred` and `var` null; two points at the same place, or a Gaussian model without nugget on very close points: the system is singular, an error for that target; a target at a data point: its value, `var` 0 |
| Limitations | `<nmax>` an integer from 1 to 300, or null; at most 300 points in the system of a target (give `<nmax>` or a smaller `<maxdist>`); a cost budget over all the targets, and more than 20,000,000 pairs to examine, are refused with one error |
| How to read the result | `var` says how sure the estimate is: small near the points, up to about twice the sill far from them.  In cross-validation, the mean of `zscore` should be near 0 and the mean of `zscore²` near 1 |
| Related | [geo_variogram_fit](geo_variogram.md) for the model, [geo_idw](geo_idw.md), [Interpolation](../statistiques/interpolation.md) |

## Description

**Kriging** estimates the value at a place from the points around it, as [geo_idw](geo_idw.md) does, but with
weights taken from the variogram: the covariance of two measures at distance h is `nugget + psill - gamma(h)`
(`nugget + psill` at h = 0), and the weights are those that make the estimate unbiased with the smallest variance.
Close points that repeat each other share their weight; a point beyond the range weighs little.  The kriging
variance `var` says how sure the estimate is: small near the points, up to about twice the sill far from them.
The model is a variogram, usually the output of [geo_variogram_fit](geo_variogram.md) (its extra fields are
ignored): `"Sph"`, `"Exp"` or `"Gau"`, nugget and psill at least 0 and not both 0, range above 0.

The mean is estimated with the weights (ordinary kriging, gstat's `v ~ 1`).  `<nmax>` is an integer from 1 to 300,
or null; another value is an error.  Only the `<nmax>` nearest points
count (null: all), and only those within `<maxdist>` metres (null: no limit; a point at exactly `<maxdist>`
counts); ties at the `<nmax>`-th distance go to the smaller `tid`.  `n` is the number of points used; a target
with none gets `n` 0, `pred` and `var` null (gstat: NA).  The points and targets are projected to `<epsg>`, in
metres (as [geo_kest](geo_kest.md): degrees and Web Mercator are refused), and, with `<maxdist>`, a target is
paired only with the points of the 9 cells around it on a grid of `<maxdist>`, as
[geo_idw_points](geo_idw.md).

The system of a target is solved by a Cholesky elimination of its covariances, with gstat's formulas.  Two points
at the same place make it singular (their covariance is the full sill, as in gstat, nugget or not), and so does a
Gaussian model without nugget on points very close to each other: that target is an error, the others are
computed (gstat: NA and a warning).  A target at a data point gets its value, with `var` 0 (a variance below
1e-12 of the sill is rounding, set to 0).

**geo_krige_cv** predicts each point from the others (`krige.cv` with its default `nfold`, the number of points):
`residual = observed - pred`, `zscore = residual / sqrt(var)`.  Over all the points, the mean of `residual²` is
the error of the method, the mean of `zscore` should be near 0 and the mean of `zscore²` near 1 when the variances
are right.  A point that has a twin at the same place has `var` 0 and no `zscore`: an error for that point.
**geo_idw_cv** does the same with geo_idw's prediction (its `pred` is the one of geo_idw on the same pairs, and a
twin at distance 0 gives its value); `p`, `nmax` and `maxdist` as geo_idw's.

**The same numbers as gstat.**  `validation/geostat/validate3.sh` compares the predictions and variances of
krige and krige.cv on two layers, 400 points in Quebec Lambert and the 155 soil samples of sp's meuse (log of the
zinc, in UTM 31N), with three models, global and local by `nmax` and `maxdist`: every number within a relative
4e-11 (2e-13 on the first layer; on meuse, the difference comes from the projection, the extension's UTM being
within 0.12 mm of PROJ's: with the same coordinates, 5e-15).  The residuals and zscores, small differences of two
values, are compared relative to the observed value: within 6e-10.

**Size.**  The system of a target holds at most 300 points (more is refused, with one error and no prediction:
give `nmax`, or a smaller `maxdist`); it is solved alone, in blocks, in about 160 MB and 1 s at 300 points, 0.04 s
at 64, whatever the number of targets.  The time grows as n³: it is the arithmetic of the elimination, one
number at a time (0.03 s at 75 points, 0.14 s at 150, 0.5 to 0.9 s at 300; the review measured 0.66 s a target
at 300), not the cost of the subqueries.  A target also costs a fixed part, which dominates for small n (1.25 ms
a target at 30 points, 10.8 ms at 75, 68 ms at 150, 0.54 s at 300).  So the work is bounded by a cost of n³ +
120,000 a target (a target with no point costs nothing): the sum over the targets at most 20,000,000,000, above
which the operator gives one error and no prediction (at once without `maxdist`, before the neighbourhoods are
built).  The worst cases allowed, measured: 136,054 targets of 30 points, 158 s and 1.2 GB; 737 targets of 300
points, 381 s and 250 MB (52,335 of 64 points are allowed).  More than 20,000,000 pairs of a target and a point to examine is refused, as by
geo_idw_points; near that limit the memory reaches 4.4 GB (measured: 4,470 points and 4,470 targets, `nmax` 1).
The model is divided by its sill before the systems are built, and the variance multiplied back: the same
prediction, and no underflow or overflow whatever the sill (from 1e-310 to 1e150).  Measured on the 1,334 municipal centroids of Quebec (a synthetic field), an exponential model:

| Operation | Time | Memory | gstat |
|---|---|---|---|
| geo_krige_points, 1,600 targets, `nmax` 16, `maxdist` 100 km | 0.3 s | 63 MB | 0.12 s |
| geo_krige_points, 1,600 targets, `nmax` 64, `maxdist` 200 km | 2.4 s | 102 MB | 0.05 s |
| geo_krige_points, 100 targets, `nmax` 300 | 51 s | 233 MB | 0.15 s |
| geo_krige_cv, `nmax` 16, `maxdist` 100 km | 0.9 s | 131 MB | 20 s |
| geo_krige_cv, `nmax` 64, `maxdist` 200 km | 9.0 s | 212 MB | 20 s |
| geo_idw_cv, `nmax` 12, `maxdist` 50 km | 0.17 s | 86 MB | 20 s |
| geo_idw_cv, all the points | 1.3 s | 481 MB | 19 s |

## Examples

---

```mdtest-input krige-stations.json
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

```mdtest-input krige-targets.json
{"cid":1,"lon":-71.3,"lat":46.8}
{"cid":2,"lon":-71.1,"lat":46.9}
```

The forty stations of [geo_idw](geo_idw.md), and two places.  First the variogram and its spherical model:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -s -c "values {lon, lat, v:z} | geo_variogram 32198, 30000.0, 3000.0 | geo_variogram_fit 'Sph' | values {model, nugget:round(nugget * 10) / 10, psill:round(psill * 10) / 10, range:round(range)}" ~/krige-stations.json
```
```mdtest-output
{model:"Sph",nugget:27.8,psill:249.3,range:4443.}
```

This fit is not unique: a single bin (2,317 m) lies under the range, so every spherical model that meets that bin
and the sill of the farther ones has the same weighted error (0.0054342759134106), and the last bits of the bins
choose among them.  Lot 2 found nugget 44.8, psill 232.2 and range 4613 (the bins summed in another order); the
examples below keep that model, which gstat checks.

---

Kriging with the model of lot 2, from all the stations, then from the 8 nearest within 5 km:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -I geo-krige.spq -s -c "values has(this, 'sid') ? {tid:sid, lon, lat, v:z} : {cid, lon, lat} | fork (geo_krige_points 32198, {model:'Sph', nugget:44.8, psill:232.2, range:4613.0}, null, null | values {nmax:null, cid, n, pred:round(pred * 1e4) / 1e4, var:round(var * 1e4) / 1e4}) (geo_krige_points 32198, {model:'Sph', nugget:44.8, psill:232.2, range:4613.0}, 8, 5000.0 | values {nmax:8, cid, n, pred:round(pred * 1e4) / 1e4, var:round(var * 1e4) / 1e4}) | sort nmax, cid" ~/krige-stations.json ~/krige-targets.json
```
```mdtest-output
{nmax:8,cid:1,n:3,pred:39.3436,var:298.5406}
{nmax:8,cid:2,n:3,pred:35.8606,var:347.7851}
{nmax:null,cid:1,n:40,pred:46.6408,var:258.6428}
{nmax:null,cid:2,n:40,pred:49.8395,var:260.9534}
```

gstat gives the same: `krige(z ~ 1, s, t, vgm(232.2, "Sph", 4613, 44.8))`, 46.6408 and 49.8395, variances
258.6428 and 260.9534; with `nmax = 8, maxdist = 5000`, 39.3436 and 35.8606 (three stations within 5 km).

---

Each station predicted from the others, the first three:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -I geo-krige.spq -s -c "values {tid:sid, lon, lat, v:z} | geo_krige_cv 32198, {model:'Sph', nugget:44.8, psill:232.2, range:4613.0}, null, null | head 3 | values {tid, n, observed, pred:round(pred * 1e4) / 1e4, var:round(var * 1e4) / 1e4, residual:round(residual * 1e4) / 1e4, zscore:round(zscore * 1e4) / 1e4}" ~/krige-stations.json
```
```mdtest-output
{tid:1,n:39,observed:51.3,pred:47.9801,var:283.5129,residual:3.3199,zscore:0.1972}
{tid:2,n:39,observed:17.6,pred:30.9247,var:160.498,residual:-13.3247,zscore:-1.0518}
{tid:3,n:39,observed:54.5,pred:47.3837,var:279.4964,residual:7.1163,zscore:0.4257}
```

---

Kriging against IDW (p = 2) on these stations: the root of the mean squared residual, and the mean of the zscores
and of their squares:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -I geo-krige.spq -s -c "values {tid:sid, lon, lat, v:z} | fork (geo_krige_cv 32198, {model:'Sph', nugget:44.8, psill:232.2, range:4613.0}, null, null | values {m:'krige', residual, zscore}) (geo_idw_cv 32198, 2.0, null, null | values {m:'idw', residual, zscore:null}) | sort this | aggregate _r:=collect(residual * residual), _z:=collect(zscore), _z2:=collect(zscore * zscore), n:=count() by m | values {m, n, rmse:round(sqrt(_gs_sum(_r) / n) * 1e4) / 1e4, mean_z:_z[0] is null ? null : round(_gs_sum(_z) / n * 1e4) / 1e4, mean_z2:_z[0] is null ? null : round(_gs_sum(_z2) / n * 1e4) / 1e4} | sort m" ~/krige-stations.json
```
```mdtest-output
{m:"idw",n:40,rmse:15.459,mean_z:null,mean_z2:null}
{m:"krige",n:40,rmse:14.162,mean_z:0.0253,mean_z2:0.762}
```

Kriging errs less than IDW here (14.2 against 15.5), and its variances are a little too large (mean of zscore²
0.76).  gstat: `krige.cv(z ~ 1, s, m)` and `krige.cv(z ~ 1, s, set = list(idp = 2))`, the same numbers.

## Common uses

*Speed at scale: [Spatial statistics](../../benchmarks.md#statistics) in Benchmarks.*

![Map of southern Québec in hexagons of 100 km²: the mean temperature of July 2026 is above 21 °C in the plain of Montréal and up the St. Lawrence valley, 19 to 21 °C on most of the south, and below 17 °C on the estuary and in the highlands north of Québec City; areas far from every station are left blank](../../images/map-krige-july-temperature.svg)

> Data Source: Environment and Climate Change Canada (MSC GeoMet API, climate-monthly). Contains information licensed
> under the Environment and Climate Change Canada Data Servers End-use Licence
> (<https://github.com/ECCC-MSC/open-data/blob/master/docs/licence/readme_en.md>). Accessed 2026-12-25. Changes:
> monthly mean temperatures of July 2026, stations at the same place averaged; surface interpolated by ordinary
> kriging and binned into hexagons of 100 km². Not endorsed by Environment and Climate Change Canada.<br>
> Boundaries: Découpages administratifs (SDA), Ministère des Ressources naturelles et des Forêts (Government of
> Québec), via Données Québec, CC BY 4.0 (<https://creativecommons.org/licenses/by/4.0/>). Accessed 2026-12-25.

July 2026 was warmest, above 21 °C on average, in the plain of Montréal and up the St. Lawrence valley, and coolest,
below 17 °C, on the islands and shores of the estuary and in the highlands north of Québec City.  The interpolated surface is a model, not an
observation: hexagons whose standard error exceeds 1.5 °C are left blank.

**How the map is made.**  The monthly means of the stations of ECCC south of 50° N with at least 20 valid days
([data/eccc](https://github.com/gillesclement1/superdb-spatial-extension/tree/main/data/eccc): station, coordinates,
mean); an exponential variogram fitted on bins of 40 km up to 400 km with [geo_variogram](geo_variogram.md); the 30
nearest stations for each centre of the hexagons of 100 km² of the regions of Québec.  [geo_idw](geo_idw.md) and
[geo_tps](geo_tps.md) give other surfaces from the same points.  The script [krige.sh](../../scripts/maps/krige.sh)
draws the map from the data.

The 25 stations within 160 km of Montréal, the variogram of the map, the temperature at three places, then the
cross-validation of kriging and IDW on these stations:

```mdtest-input july.json
{"sid":"7014160","lon":-73.4347,"lat":45.8094,"t":21.49}
{"sid":"7018001","lon":-72.7333,"lat":46.5633,"t":20.91}
{"sid":"7018561","lon":-72.6806,"lat":46.3517,"t":20.85}
{"sid":"7018562","lon":-72.5161,"lat":46.3536,"t":22.15}
{"sid":"7018563","lon":-72.6833,"lat":46.3667,"t":20.73}
{"sid":"701LP0N","lon":-72.9167,"lat":46.1833,"t":22.36}
{"sid":"701Q009","lon":-72.0608,"lat":46.3036,"t":20}
{"sid":"7022579","lon":-72.85,"lat":45.0333,"t":21.08}
{"sid":"7022802","lon":-72.7739,"lat":45.3728,"t":21.32}
{"sid":"7024280","lon":-71.8236,"lat":45.3689,"t":20.17}
{"sid":"7024745","lon":-73.5792,"lat":45.5047,"t":22.99}
{"sid":"7025251","lon":-73.7408,"lat":45.4706,"t":22.86}
{"sid":"7025442","lon":-72.6572,"lat":46.2258,"t":21.38}
{"sid":"7027039","lon":-73.6789,"lat":45.1672,"t":21.17}
{"sid":"7027329","lon":-73.4169,"lat":45.5181,"t":22.26}
{"sid":"7027470","lon":-72.537,"lat":45.8254,"t":20.26}
{"sid":"7028123","lon":-71.6914,"lat":45.4386,"t":19.45}
{"sid":"702CFGG","lon":-72.1667,"lat":45.2667,"t":20.92}
{"sid":"702FHL8","lon":-73.9292,"lat":45.4272,"t":21.92}
{"sid":"702FQLF","lon":-74.2894,"lat":45.1208,"t":21.55}
{"sid":"702LED4","lon":-73.3494,"lat":45.2939,"t":21.8}
{"sid":"702S006","lon":-73.7417,"lat":45.4678,"t":22.75}
{"sid":"7032685","lon":-75.5636,"lat":45.5217,"t":21.12}
{"sid":"7034900","lon":-74.0386,"lat":45.6806,"t":21.07}
{"sid":"7077571","lon":-74.0939,"lat":46.8156,"t":18.33}
```

```mdtest-input places.json
{"cid":"Montréal, Place des Arts","lon":-73.567,"lat":45.508}
{"cid":"Saint-Jérôme","lon":-74.004,"lat":45.78}
{"cid":"Granby","lon":-72.732,"lat":45.4}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -I geo-krige.spq -s -c "
  values has(this, 'sid') ? {tid:sid, lon, lat, v:t} : {cid, lon, lat}
  | geo_krige_points 32198, {model:'Exp', nugget:0.78, psill:3.87, range:162878.0}, 30, null
  | values {cid, n, t:round(pred * 10) / 10, sd:round(sqrt(var) * 100) / 100} | sort cid" ~/july.json ~/places.json
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -I geo-krige.spq -s -c "
  values {tid:sid, lon, lat, v:t}
  | fork (geo_krige_cv 32198, {model:'Exp', nugget:0.78, psill:3.87, range:162878.0}, 30, null | values {m:'kriging', r:residual})
         (geo_idw_cv 32198, 2.0, 30, null | values {m:'idw', r:residual})
  | aggregate s:=avg(r * r) by m | values {method:m, rmse:round(sqrt(s) * 100) / 100} | sort method" ~/july.json
```
```mdtest-output
{cid:"Granby",n:25,t:21.2,sd:1.15}
{cid:"Montréal, Place des Arts",n:25,t:22.5,sd:1.05}
{cid:"Saint-Jérôme",n:25,t:21.3,sd:1.24}
{method:"idw",rmse:0.89}
{method:"kriging",rmse:0.84}
```

Kriging fits these stations a little better than IDW (0.84 °C against 0.89 °C).  With a nugget of 0.78, its standard
error stays near 1 °C even close to the stations: local effects (a shore, a hill) that no station nearby repeats.

---

Use kriging to estimate a measure between stations with a standard error: `pred` is the estimate, `sqrt(var)`
its standard error, larger far from the stations.  Use the cross-validations to compare methods: each station is
left out in turn and estimated from the others; the smaller the residuals, the better.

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

The model is the Gaussian fit of [geo_variogram](geo_variogram.md#common-uses) on these stations.

---

**The temperature at three places, with its standard error:**

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -I geo-krige.spq -s -c "values has(this, 'sid') ? {tid:sid, lon, lat, v:t} : {cid, lon, lat} | geo_krige_points 32198, {model:'Gau', nugget:0.044, psill:4.097, range:122694.0}, null, null | values {cid, n, t:round(pred * 10) / 10, sd:round(sqrt(var) * 100) / 100}" ~/meteo.json ~/cibles.json
```
```mdtest-output
{cid:"Québec, Parliament Hill",n:15,t:3.8,sd:0.23}
{cid:"Saint-Ferréol-les-Neiges",n:15,t:2.5,sd:0.42}
{cid:"Wendake",n:15,t:3.6,sd:0.22}
```

Saint-Ferréol-les-Neiges, beyond the stations, is estimated colder (2.5 °C) and with twice the error of the places among them.

---

**Kriging or IDW?**  The root mean square of the cross-validation residuals of each:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -I geo-krige.spq -s -c "values {tid:sid, lon, lat, v:t} | fork (geo_krige_cv 32198, {model:'Gau', nugget:0.044, psill:4.097, range:122694.0}, null, null | values {m:'kriging', r:residual}) (geo_idw_cv 32198, 2.0, null, null | values {m:'idw', r:residual}) | aggregate s:=avg(r * r) by m | values {method:m, rmse:round(sqrt(s) * 100) / 100} | sort method" ~/meteo.json
```
```mdtest-output
{method:"idw",rmse:0.44}
{method:"kriging",rmse:0.2}
```

The root-mean-square error of kriging is 0.2 °C, that of IDW twice as large: with a trend, kriging is the better choice here.
