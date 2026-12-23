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
  Σx'y')` (θ in degrees, 0 to 180), then `sigma_x = √2 sqrt((Σx'² cos²θ - 2 Σx'y' sin θ cos θ + Σy'² sin²θ) / (Σw
  - 2))` and `sigma_y` likewise; `theta` is aspace's angle (clockwise, in degrees), `major` the longer axis,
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
