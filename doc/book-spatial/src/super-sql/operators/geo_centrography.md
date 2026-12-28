# geo_mean_center, geo_std_distance, geo_std_ellipse

*Operators*

The centre of a set of points, its spread (standard distance) and its direction (standard deviational ellipse)

## Synopsis

```
geo_mean_center <srid>
geo_std_distance <srid>
geo_std_ellipse <srid>
```
```
input:             {g: any, lon: float64, lat: float64, w: float64}     (g a group, w a weight >= 0)
geo_mean_center:   {g, n, w_sum, x, y, lon, lat}
geo_std_distance:  {g, n, x, y, lon, lat, sdd, area}
geo_std_ellipse:   {g, n, x, y, lon, lat, sigma_x, sigma_y, theta, major: "x" | "y", area, eccentricity,
                    geometry: Polygon}
```

Library: `geo-points.spq` (with `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`, `st-extra.spq` and
`geo-stats.spq`).  Equivalents in R: `aspace::calc_mnc`, `calc_sdd` and `calc_sde` (with `weighted = TRUE`
and the weights), on projected coordinates.  PostGIS has `ST_Centroid` of a collection (no weights), nothing for
the spread.

## At a Glance

| | |
|---|---|
| Units | `x`, `y`, `sdd`, `sigma_x`, `sigma_y`: the units of `<srid>` (metres in a projection such as 32198); `area`: their square; `theta`: degrees, clockwise; `lon`, `lat`: degrees |
| Coordinate assumption | points in longitude and latitude, computed in the plane of `<srid>`, an EPSG code of [st_transform](../functions/st_transform.md) (4326 for degrees as they are); WGS 84 and NAD83 are taken as one datum |
| Edge cases | fewer than 3 points, or weights summing to 2 or less: an error for the group; a missing, null, negative or non-numeric weight, or a null, NaN or non-numeric coordinate: an error for the row; `Σx'y'` 0 with `Σx'² < Σy'²`: `theta` 90 |
| Limitations | over a whole province the projection's scale changes by up to 1 %: the spread is the spread on the map; the denominators `Σw - 2` and the √2 of the ellipse are aspace's and CrimeStat's, not ArcGIS's |
| Related | [geo_kde](geo_kde.md), [st_geometricmedian](../functions/st_points.md), [Point Patterns](../statistiques/points.md) |

## Description

The three operators give one row per group `g` (give every row the same `g` for one result), each point counting
with its weight `w` (1.0 for none).  They work in the plane of the projected CRS `<srid>`, an EPSG code of
[st_transform](../functions/st_transform.md) (32198 for Québec Lambert, a UTM or MTM zone; 4326 for degrees as
they are); `x` and `y` are in that CRS, `lon` and `lat` the same point in degrees.  The projection takes WGS 84
and NAD83 as one datum, as st_transform does: PROJ, which shifts WGS 84 to NAD83 by about 25 cm in Québec, gives
the same coordinates from NAD83 (EPSG:4269).  Over a whole province the projection's scale changes by up to 1 %:
the spread is the spread on the map.

- **`geo_mean_center`**: the weighted mean of the coordinates.
- **`geo_std_distance`**: the radius `sdd = sqrt(Σ w d² / (Σ w - 2))` around the weighted centre (`d` the
  distance to it), and the area of that circle, π sdd².
- **`geo_std_ellipse`**: the axes of the dispersion, after aspace (Yuill's ellipse, as CrimeStat computes it): with
  `x'` and `y'` the deviations from the centre, `tan θ = (Σx'² - Σy'² + sqrt((Σx'² - Σy'²)² + 4 (Σx'y')²)) / (2
  Σx'y')` (θ in degrees, 0 to 180), then
  `sigma_x = √2 sqrt((Σx'² cos²θ - 2 Σx'y' sin θ cos θ + Σy'² sin²θ) / (Σw - 2))` and `sigma_y` likewise; `theta` is aspace's angle (clockwise, in degrees), `major` the longer axis,
  `area` π sigma_x sigma_y.  `geometry` is aspace's outline (360 positions, turned by 90 - θ degrees), back in
  longitude and latitude, the last position made equal to the first.

The denominators `Σw - 2` (n - 2 without weights) and the √2 of the ellipse are aspace's and CrimeStat's choices;
ArcGIS divides by n and has no √2: multiply by `sqrt((n - 2) / n)` and divide sigma by √2 to compare.  Fewer than 3
points, or weights summing to 2 or less, give an error for the group; a missing, null, negative or non-numeric
weight, a null, NaN or non-numeric coordinate (a longitude as text), an error for the row.  When `Σx'y'` is 0 and `Σx'² < Σy'²`, tan θ is 0 / 0: aspace fails, here θ is 90.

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

Twelve places of Québec City and their weights (visitors, say): the centre, unweighted then weighted, in Québec
Lambert:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "values {g:'unweighted', lon, lat, w:1.0}, {g:'weighted', lon, lat, w:w * 1.0} | geo_mean_center 32198 | values {g, n, w_sum, x:round(x), y:round(y), lon:round(lon * 1e5) / 1e5, lat:round(lat * 1e5) / 1e5}" ~/lieux.json
```
```mdtest-output
{g:"unweighted",n:12,w_sum:12.,x:-210393.,y:316338.,lon:-71.2613,lat:46.80599}
{g:"weighted",n:12,w_sum:26.,x:-209284.,y:316351.,lon:-71.24676,lat:46.80649}
```

---

The standard distance and the ellipse:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "values {g:0, lon, lat, w:1.0} | geo_std_distance 32198 | values {sdd:round(sdd), km2:round(area / 1e4) / 100}" ~/lieux.json
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "values {g:0, lon, lat, w:1.0} | geo_std_ellipse 32198 | values {sigma_x:round(sigma_x), sigma_y:round(sigma_y), theta:round(theta * 10) / 10, major, km2:round(area / 1e4) / 100, vertices:len(geometry.coordinates[0])}" ~/lieux.json
```
```mdtest-output
{sdd:7761.,km2:189.21}
{sigma_x:3995.,sigma_y:10223.,theta:66.8,major:"y",km2:128.29,vertices:360}
```

R gives the same numbers with `calc_sdd(points = xy)` and `calc_sde(points = xy)`, `xy` the coordinates projected
by `sf::st_transform(…, 32198)` from NAD83 (sdd 7 760.73 m; sigma 3 994.66 and 10 222.56 m, θ 66.83°).  The long axis
(`sigma_y`, turned 66.8° clockwise from north) follows the river, from Saint-Augustin to Beauport: the places spread
two and a half times more along it than across it.

## Common uses

*Speed at scale: [Spatial statistics](../../benchmarks.md#statistics) in Benchmarks.*

![Map of the Capitale-Nationale: the public French-language schools of its five school service centres, with the mean centre and the standard deviational ellipse of each; Charlevoix's ellipse stretches 62 km along the river, those of Québec City are small and overlap, shown in an inset](../../images/maps/schools-ellipses-capitale-nationale.svg)

<small>Data: Localisation des établissements d'enseignement du réseau scolaire au Québec, Ministère de l'Éducation and Ministère de l'Enseignement supérieur (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25. Modified: location and level of teaching only; the territories of the centres de services scolaires from the same service.</small>

The schools of each school service centre of the Capitale-Nationale (public, French-language, preschool to
secondary): the three centres of Québec City have small ellipses that overlap, the city's grid of neighbourhoods;
those of Portneuf and Charlevoix stretch tens of kilometres, and Charlevoix's lies along the river (θ 44°, 62 km by
20 km), where its villages are.  A school belongs to the centre whose territory contains it (`st_contains`); the
ellipse is drawn twice sigma wide, its `geometry` as is.  The query of the map, on the extracts of `data/`:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "
  from '../../../../data/meq/capitale-nationale.jsonl' | values {...this, side:'s'}
  | join (from '../../../../data/meq/css-capitale-nationale.jsonl') as {s, c} on true
  | where st_contains(c.geometry, st_point(s.lon, s.lat))
  | values {g:c.name, lon:s.lon, lat:s.lat, w:1.0} | geo_std_ellipse 32198
  | values {css:g, n, sx_km:round(sigma_x / 100) / 10, sy_km:round(sigma_y / 100) / 10, theta:round(theta)} | sort css"
```
```mdtest-output
{css:"CSS de Charlevoix",n:15,sx_km:9.8,sy_km:31.2,theta:44.}
{css:"CSS de Portneuf",n:29,sx_km:15.,sy_km:19.,theta:109.}
{css:"CSS de la Capitale",n:73,sx_km:3.1,sy_km:11.2,theta:104.}
{css:"CSS des Découvreurs",n:38,sx_km:3.3,sy_km:5.5,theta:82.}
{css:"CSS des Premières-Seigneuries",n:75,sx_km:7.,sy_km:15.7,theta:61.}
```

The map is drawn by [`scripts/maps/ellipse-schools.sh`](../../scripts/maps/ellipse-schools.sh) (`sh
doc/book-spatial/src/scripts/maps/ellipse-schools.sh data map.svg` at the root of the repository), from the extracts
that [`scripts/maps/fetch-patterns.sh`](../../scripts/maps/fetch-patterns.sh) writes to `data/`.

Use these operators to summarise where a set of points is and how spread out: the centre of the charging
stations of a city, and whether it moves from year to year.  The mean centre is a point; the standard distance a
radius (about two thirds of the points within it when they follow a roughly normal distribution around the
centre); the ellipse also gives the
direction of the spread.

```mdtest-input bornes.json
{"id":1,"year":2020,"lon":-71.29,"lat":46.81}
{"id":2,"year":2020,"lon":-71.23,"lat":46.82}
{"id":3,"year":2020,"lon":-71.21,"lat":46.84}
{"id":4,"year":2020,"lon":-71.33,"lat":46.78}
{"id":5,"year":2020,"lon":-71.25,"lat":46.86}
{"id":6,"year":2024,"lon":-71.18,"lat":46.80}
{"id":7,"year":2024,"lon":-71.17,"lat":46.76}
{"id":8,"year":2024,"lon":-71.24,"lat":46.74}
{"id":9,"year":2024,"lon":-71.14,"lat":46.79}
{"id":10,"year":2024,"lon":-71.29,"lat":46.81}
```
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

---

**Where is the centre of the charging stations, year by year?**  One group per year (made-up stations in Québec City and Lévis):

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "from '$HOME/bornes.json' | values {g:year, lon, lat, w:1.0} | geo_mean_center 32198 | values {year:g, n, lon:round(lon * 1000) / 1000, lat:round(lat * 1000) / 1000} | sort year"
```
```mdtest-output
{year:2020,n:5,lon:-71.262,lat:46.822}
{year:2024,n:5,lon:-71.204,lat:46.78}
```

The centre moves south-east: the stations of 2024 are on the south shore.

---

**The centre of population of the Beauce**, each municipality at the centre of its square, weighted by its population:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "from '$HOME/munis.json' | values {g:'Beauce', lon:geometry.coordinates[0][0][0] + 0.05, lat:geometry.coordinates[0][0][1] + 0.05, w:pop * 1.0} | geo_mean_center 32198 | values {n, lon:round(lon * 1000) / 1000, lat:round(lat * 1000) / 1000}"
```
```mdtest-output
{n:16,lon:-70.896,lat:46.26}
```

Saint-Georges (32,000 people, in the south-west corner) weighs most: the centre falls south-west of the middle of
the grid (-70.8, 46.3).

---

**How spread out, and in which direction?**  Standard distance and ellipse of all the stations:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "from '$HOME/bornes.json' | values {g:0, lon, lat, w:1.0} | geo_std_distance 32198 | values {sdd_km:round(sdd / 100) / 10}"
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "from '$HOME/bornes.json' | values {g:0, lon, lat, w:1.0} | geo_std_ellipse 32198 | values {major, theta:round(theta), sx_km:round(sigma_x / 100) / 10, sy_km:round(sigma_y / 100) / 10}"
```
```mdtest-output
{sdd_km:6.4}
{major:"y",theta:112.,sx_km:5.8,sy_km:7.}
```

About two thirds of the stations are within 6.4 km of their centre.  The ellipse is longer on its `y` axis (7.0 km
against 5.8 km), turned by `theta`; its `geometry` can be drawn on the map as is.
