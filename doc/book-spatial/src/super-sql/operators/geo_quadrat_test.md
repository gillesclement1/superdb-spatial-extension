# geo_quadrat_test

*Operator*

The quadrat test: cut the window in a grid, count the points of each cell, compare with an even spread

## Synopsis

```
geo_quadrat_test <epsg>, <window>, <nx>, <ny>
```
```
input:   {lon: number, lat: number}
output:  {n, nx, ny, tiles, X2, df, p, p_clustered, p_regular,
          quadrats: [{i, j, observed, expected, area, residual}]}                 (one row)
```

Library: `geo-pattern.spq` (with `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`, `st-extra.spq`, `geo-stats.spq`
and `geo-points.spq`).  Equivalent in R: `spatstat::quadrat.test(X, nx, ny)` (method `"Chisq"`).  No equivalent
in PostGIS.

## Description

The box of the window (spatstat's `Frame(W)`) is cut in `nx` columns and `ny` rows of equal size; each quadrat is
clipped to the window, and those that do not meet it are left out.  If the points were spread at random, evenly
(complete spatial randomness), a quadrat would hold on average `expected = n × area / A`, A the area of the window.
Pearson's statistic `X2 = Σ (observed - expected)² / expected` follows a chi-squared distribution with `df =
quadrats - 1` degrees of freedom ([geo_chisq_sf](../functions/geo_norm.md#the-chi-squared-distribution)): `p` is
two-sided (twice the smaller tail, R's default), `p_clustered` the upper tail (more variation between quadrats than
chance: clusters), `p_regular` the lower one (too even).  `residual` is Pearson's `(observed - expected) /
sqrt(expected)`.  `i` counts the columns from the west and `j` the rows from the south (spatstat numbers its rows
from the north).

The projection, the window and the points outside it are as for [geo_kest](geo_kest.md): an EPSG in degrees
(4326, 4269, 4617) is refused, once (accepted silently before lot 2, see [Changes](../../changes.md)).  The approximation by
the chi-squared distribution needs expected counts of about 5 or more (spatstat warns below); choose fewer
quadrats otherwise.

**The same numbers as spatstat.**  On a rectangle, every number within a relative 1e-11.  On a polygon, spatstat
clips the quadrats with polyclip, which rounds the coordinates to integers of its own scale: its areas are off by
up to 5e-9, and so is its X2.  The extension clips exactly (Sutherland and Hodgman): its areas agree with GEOS's
within 1e-13, its X2 with the test computed in R from those areas within 1e-12, and with spatstat's own within 2e-7.

**Limits.**  `nx` and `ny` are integers from 1, at most 10,000 quadrats; fewer than 2 quadrats meeting the window
is an error.  The 484 schools of Montréal in its polygon (371 vertices), 10 × 10: 0.2 s; the 3,617 schools of
Québec in a rectangle, 50 × 50: 0.1 s.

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

The forty random points of [geo_kest](geo_kest.md), in their rectangle of 2 km × 1 km, cut in 4 × 2 quadrats:

```mdtest-command dir=lib
super -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -s -c "values {lon, lat} | geo_quadrat_test 32198, {xmin:-206749.0, ymin:314995.0, xmax:-204749.0, ymax:315995.0}, 4, 2 | values {n, tiles, X2, df, p:round(p * 1e4) / 1e4, counts:[unnest quadrats | values observed]}" ~/points.json
```
```mdtest-output
{n:40,tiles:8,X2:8.4,df:7,p:0.5973,counts:[4,9,4,3,8,4,6,2]}
```

Five points expected in each quadrat; the counts vary as chance makes them vary, and p is far from 0.

---

The same points in a polygon of lon/lat, whose box is cut in 2 × 2; the points outside are left out:

```mdtest-command dir=lib
super -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -s -c "values {lon, lat} | geo_quadrat_test 32198, {type:'Polygon',coordinates:[[[-71.215,46.796],[-71.19,46.796],[-71.19,46.805],[-71.215,46.805],[-71.215,46.796]]]}, 2, 2 | where not is_error(this) | unnest quadrats | values {i, j, observed, expected:round(expected * 100) / 100, area:round(area)}" ~/points.json
```
```mdtest-output
{i:0,j:0,observed:7,expected:8.52,area:463423.}
{i:0,j:1,observed:10,expected:8.98,area:488258.}
{i:1,j:0,observed:12,expected:8.98,area:488382.}
{i:1,j:1,observed:6,expected:8.52,area:463473.}
```
