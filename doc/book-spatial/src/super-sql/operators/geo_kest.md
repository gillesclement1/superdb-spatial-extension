# geo_kest

*Operator*

Ripley's K and L functions: are points clustered or regular at each distance r, with or without edge correction

## Synopsis

```
geo_kest <epsg>, <window>, <rmax>, <nr>
```
```
input:   {lon: number, lat: number}
output:  {r, n, area, theo, un, border, trans, iso, l_theo, l_un, l_border, l_trans, l_iso}   (one row per r)
```

Library: `geo-pattern.spq` (with `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`, `st-extra.spq`, `geo-stats.spq`
and `geo-points.spq`).  Equivalents in R: `spatstat::Kest(X, r, correction = c("none", "border", "translate",
"isotropic"))` and `Lest`.  No equivalent in PostGIS.

## At a Glance

| | |
|---|---|
| Units | `r`, `l_*`: metres; `area`, `theo` and the K columns: m² |
| Coordinate assumption | points in longitude and latitude, projected to `<epsg>`, a projection in metres (32198, MTM, UTM); degrees (4326, 4269, 4617) and Web Mercator (3857) are refused.  The window: a rectangle in projected coordinates, or a Polygon or MultiPolygon in longitude and latitude |
| Edge cases | points outside the window: errors, left out; `border` null when no point is at least r from the edge; `trans` and `iso` null for a polygon window and for r at or beyond half the diagonal of the rectangle |
| Limitations | `<rmax>` above 0, `<nr>` from 1 to 1,000; more than 20,000,000 pairs to examine is refused: lower `<rmax>` |
| How to read the result | K above `theo` (L above r): clustered at that distance; below: regular.  The window gives the density and hides the neighbours beyond its edge: the answer depends on it |
| Related | [geo_quadrat_test](geo_quadrat_test.md), [geo_clark_evans](geo_clark_evans.md), [Point Patterns](../statistiques/points.md) |

## Description

`K(r)` is the expected number of other points within `r` of a typical point, divided by the density of points.
For points placed at random (a Poisson process) `K(r) = π r²`, the column `theo`; above it, the points are
clustered at that distance; below it, they are regular.  `L(r) = sqrt(K(r) / π)`, Besag's transformation, is easier
to read: `L(r) = r` at random (`l_theo`), and its variance hardly depends on r.

As spatstat, the computation is planar: the points are projected to `<epsg>` (a projection in metres: Quebec
Lambert 32198, MTM, UTM, see [st_transform](../functions/st_transform.md); degrees, 4326, 4269 or 4617, are refused, with one error, and so is Web Mercator, 3857, whose areas are 2.1 times too large in Quebec), and `r` and `area` are in metres and
m².  The window, the region where points could have been, is either a rectangle in the projected coordinates,
`{xmin, ymin, xmax, ymax}`, or a `Polygon` or `MultiPolygon` in lon/lat, GeoJSON or typed (such as `st_makeenvelope`'s), projected
vertex by vertex (holes are holes).  The window matters: the area gives the density, and its edge hides the neighbours that lie beyond it.
Points outside the window are given back as errors and left out, as `ppp()` leaves them out.

The distances are `r = k × rmax / nr` for `k = 0 .. nr`.  For each r (n points, area A):

| Column | Estimate | spatstat |
|---|---|---|
| `un` | `A / (n (n - 1)) × Σ_{i≠j} 1(d_ij ≤ r)`, no correction: too low near the edge | `"none"` |
| `border` | only the points at least r from the edge count as centres: `A / n × Σ_i 1(b_i ≥ r) Σ_j 1(d_ij ≤ r) / Σ_i 1(b_i ≥ r)`; null when no point is that far (R NaN) | `"border"` |
| `trans` | each pair weighted by `A / ((a - |dx|)(b - |dy|))`, the inverse of the share of the a × b rectangle where the pair could be moved, at most 100; rectangle only | `"translate"` |
| `iso` | each pair weighted by 2π over the angle of the circle about i through j that lies inside the rectangle, at most 100; rectangle only | `"isotropic"` (Ripley) |

`trans` and `iso` are null for a polygon window (spatstat computes them there too; the extension does not yet), and
for r at or beyond half the diagonal of the rectangle, as spatstat.  The `l_*` columns are `sqrt(K / π)` of each.
The border correction is the one for any window, and spatstat's default for many points.

**The same numbers as spatstat.**  `validation/geostat/validate2.sh` compares every number on a rectangle, a polygon
with a hole and a small rectangle where r passes half the diagonal: within a relative 1e-11.  spatstat itself has
two ways of computing: for a rectangle with evenly spaced r, or for the corrections none and border alone, it calls
its C code (`Krect.engine`, `Kborder.engine`); for a polygon with translate or isotropic, an R path that puts
distances in bins.  The two disagree on two points, and the extension follows the C code: points at the same place
count at r = 0 (the R path gives 0), and the border correction uses the exact distance to the edge (the R path, its
bin, here up to 2 % apart).

**Limits.**  `rmax` is a number above 0, `nr` an integer from 1 to 1,000.  The pairs within `rmax` are found on a
grid of cells of side `rmax`; more than 20,000,000 pairs to examine is refused at once: lower `rmax`.  The 3,617
public schools of Québec in a rectangle, `rmax` 20 km, `nr` 100: 0.4 s; the 484 schools of Montréal in its
polygon (371 vertices), `rmax` 3 km: 0.15 s.

## Examples

---

```mdtest-input points.json
{"lon":-71.2094274,"lat":46.8003827}
{"lon":-71.1885423,"lat":46.8020984}
{"lon":-71.2021957,"lat":46.8013916}
{"lon":-71.2118421,"lat":46.7988534}
{"lon":-71.1879688,"lat":46.7971174}
{"lon":-71.2019008,"lat":46.7958264}
{"lon":-71.1986056,"lat":46.8015077}
{"lon":-71.2025315,"lat":46.799964}
{"lon":-71.2065758,"lat":46.8040785}
{"lon":-71.2093654,"lat":46.8023444}
{"lon":-71.2112455,"lat":46.8033874}
{"lon":-71.2086939,"lat":46.7985301}
{"lon":-71.194778,"lat":46.7981811}
{"lon":-71.1920175,"lat":46.7978341}
{"lon":-71.2027649,"lat":46.7987676}
{"lon":-71.2108325,"lat":46.8020537}
{"lon":-71.1978796,"lat":46.7960177}
{"lon":-71.2111656,"lat":46.7961622}
{"lon":-71.1949046,"lat":46.7967481}
{"lon":-71.1956864,"lat":46.7975965}
{"lon":-71.2033165,"lat":46.7955737}
{"lon":-71.2129193,"lat":46.8027707}
{"lon":-71.1876786,"lat":46.796878}
{"lon":-71.1928368,"lat":46.7965707}
{"lon":-71.204078,"lat":46.798352}
{"lon":-71.1995504,"lat":46.7974598}
{"lon":-71.1976468,"lat":46.7971829}
{"lon":-71.1921214,"lat":46.7972193}
{"lon":-71.1998359,"lat":46.8022636}
{"lon":-71.1921978,"lat":46.8044889}
{"lon":-71.1999013,"lat":46.8020772}
{"lon":-71.1941554,"lat":46.797695}
{"lon":-71.2099792,"lat":46.8039367}
{"lon":-71.2087664,"lat":46.8038971}
{"lon":-71.2125416,"lat":46.8015063}
{"lon":-71.1978241,"lat":46.8042468}
{"lon":-71.1917835,"lat":46.7972696}
{"lon":-71.2127344,"lat":46.7962372}
{"lon":-71.2092124,"lat":46.8022864}
{"lon":-71.1951965,"lat":46.7977334}
```

Forty points in a rectangle of 2 km × 1 km in Quebec Lambert (EPSG:32198), near Québec City:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -s -c "values {lon, lat} | geo_kest 32198, {xmin:-206749.0, ymin:314995.0, xmax:-204749.0, ymax:315995.0}, 1500.0, 15 | where r in [300.0, 500.0, 1000.0, 1200.0] | values {r, theo:round(theo), un:round(un), border:round(border), trans:round(trans), iso:round(iso)}" ~/points.json
```
```mdtest-output
{r:300.,theo:282743.,un:269231.,border:158333.,trans:323672.,iso:351339.}
{r:500.,theo:785398.,un:479487.,border:null,trans:650163.,iso:719427.}
{r:1000.,theo:3141593.,un:1312821.,border:null,trans:3103622.,iso:2985280.}
{r:1200.,theo:4523893.,un:1528205.,border:null,trans:null,iso:null}
```

spatstat gives the same: `Kest(X, r = (0:15) * 1500 / 15)` at r = 300 m, `un` 269 231, `border` 158 333, `trans`
323 672, `iso` 351 339.  The points are random, uniform in the rectangle: the corrected estimates stay near `theo`,
while `un`, without correction, falls further below it as r grows (at 1,000 m, 1.3 million against 3.1), because
the edge hides more and more neighbours.  At 1,200 m, past half the diagonal (1,118 m), the corrected estimates are
null; from 500 m, no point is that far from the edge, so `border` is null too.

---

L, the same in metres: `l_iso` near `r` means no clustering at that distance.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -f line -c "values {lon, lat} | geo_kest 32198, {xmin:-206749.0, ymin:314995.0, xmax:-204749.0, ymax:315995.0}, 1000.0, 4 | values f'r {r}: L iso {round(l_iso)}, L un {round(l_un)}'" ~/points.json
```
```mdtest-output
r 0: L iso 0, L un 0
r 250: L iso 276, L un 251
r 500: L iso 479, L un 391
r 750: L iso 730, L un 541
r 1000: L iso 975, L un 646
```

---

The window may be a polygon in lon/lat; the points outside it are left out, each given back as an error:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -s -c "values {lon, lat} | geo_kest 32198, {type:'Polygon',coordinates:[[[-71.215,46.796],[-71.2,46.796],[-71.2,46.805],[-71.215,46.805],[-71.215,46.796]]]}, 200.0, 1 | where not is_error(this) | values {r, n, area:round(area), un:round(un), border:round(border), iso}" ~/points.json
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -s -c "values {lon, lat} | geo_kest 32198, {type:'Polygon',coordinates:[[[-71.215,46.796],[-71.2,46.796],[-71.2,46.805],[-71.215,46.805],[-71.215,46.796]]]}, 200.0, 1 | where is_error(this) | count()" ~/points.json
```
```mdtest-output
{r:0.,n:18,area:1142121.,un:0.,border:0.,iso:null}
{r:200.,n:18,area:1142121.,un:164227.,border:142765.,iso:null}
22
```

## Common uses

*Speed at scale: [Spatial statistics](../../benchmarks.md#statistics) in Benchmarks.*

**A worked map.**  The public trees of a square kilometre of the Plateau-Mont-Royal, with their L(r) − r up to 150
m beside them, are on the page of [geo_clark_evans](geo_clark_evans.md#common-uses): the trees are a little closer
than random ones below 6 m, and more and more clustered above.

Use Ripley's K (or its L form) to see at which distances points cluster: Clark-Evans looks at the nearest
neighbour only, K at every distance up to `rmax`.  Read `l_border` against `l_theo` (= r): above, more neighbours
within r than at random (clustering at that scale); below, fewer (regular spacing).

```mdtest-input sites.json
{"tid":1,"kind":"site","lon":-71.2271,"lat":46.8122}
{"tid":2,"kind":"site","lon":-71.2232,"lat":46.8116}
{"tid":3,"kind":"site","lon":-71.2246,"lat":46.8139}
{"tid":4,"kind":"site","lon":-71.2303,"lat":46.8151}
{"tid":5,"kind":"site","lon":-71.2306,"lat":46.8145}
{"tid":6,"kind":"site","lon":-71.2302,"lat":46.8117}
{"tid":7,"kind":"site","lon":-71.2259,"lat":46.8176}
{"tid":8,"kind":"site","lon":-71.2295,"lat":46.8128}
{"tid":9,"kind":"site","lon":-71.2235,"lat":46.8186}
{"tid":10,"kind":"site","lon":-71.2241,"lat":46.8142}
{"tid":11,"kind":"site","lon":-71.2193,"lat":46.8114}
{"tid":12,"kind":"site","lon":-71.2207,"lat":46.8133}
{"tid":13,"kind":"site","lon":-71.2784,"lat":46.7718}
{"tid":14,"kind":"site","lon":-71.2537,"lat":46.8416}
{"tid":15,"kind":"site","lon":-71.2729,"lat":46.8182}
{"tid":16,"kind":"site","lon":-71.2042,"lat":46.7972}
{"tid":17,"kind":"site","lon":-71.2178,"lat":46.7663}
{"tid":18,"kind":"site","lon":-71.2911,"lat":46.7806}
{"tid":19,"kind":"site","lon":-71.1979,"lat":46.8028}
{"tid":20,"kind":"site","lon":-71.2529,"lat":46.8186}
{"tid":21,"kind":"building","lon":-71.232,"lat":46.79}
{"tid":22,"kind":"building","lon":-71.1808,"lat":46.8299}
{"tid":23,"kind":"building","lon":-71.2634,"lat":46.8174}
{"tid":24,"kind":"building","lon":-71.2212,"lat":46.8475}
{"tid":25,"kind":"building","lon":-71.1906,"lat":46.7888}
{"tid":26,"kind":"building","lon":-71.153,"lat":46.7718}
{"tid":27,"kind":"building","lon":-71.2373,"lat":46.8357}
{"tid":28,"kind":"building","lon":-71.2772,"lat":46.8089}
{"tid":29,"kind":"building","lon":-71.2941,"lat":46.8268}
{"tid":30,"kind":"building","lon":-71.1853,"lat":46.8173}
{"tid":31,"kind":"building","lon":-71.1687,"lat":46.7914}
{"tid":32,"kind":"building","lon":-71.1957,"lat":46.8194}
{"tid":33,"kind":"building","lon":-71.213,"lat":46.8056}
{"tid":34,"kind":"building","lon":-71.174,"lat":46.8545}
{"tid":35,"kind":"building","lon":-71.2289,"lat":46.8264}
{"tid":36,"kind":"building","lon":-71.2909,"lat":46.8301}
{"tid":37,"kind":"building","lon":-71.2029,"lat":46.8593}
{"tid":38,"kind":"building","lon":-71.1767,"lat":46.7885}
{"tid":39,"kind":"building","lon":-71.2421,"lat":46.8269}
{"tid":40,"kind":"building","lon":-71.2966,"lat":46.8062}
```

---

**At which distances do contaminated sites cluster?**  L every 500 m up to 2 km, with the border correction:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -s -c "where kind == 'site' | values {lon, lat} | geo_kest 32198, {type:'Polygon',coordinates:[[[-71.30,46.76],[-71.15,46.76],[-71.15,46.86],[-71.30,46.86],[-71.30,46.76]]]}, 2000.0, 4 | where r > 0.0 | values {r, l_theo, l_border:round(l_border)}" ~/sites.json
```
```mdtest-output
{r:500.,l_theo:500.,l_border:2733.}
{r:1000.,l_theo:1000.,l_border:3877.}
{r:1500.,l_theo:1500.,l_border:3990.}
{r:2000.,l_theo:2000.,l_border:4193.}
```

L is well above r at every distance: the sites have about three times as many neighbours within 1 km as random sites would.  For a polygon window, `trans` and `iso` are null; a rectangle in projected coordinates gives all four corrections.
