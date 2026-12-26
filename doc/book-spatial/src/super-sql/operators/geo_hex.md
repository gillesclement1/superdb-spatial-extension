# geo_hex_bin

*Operator and functions*

Hexagon tessellation: the hexagons of a fixed grid in Québec Lambert, and the points each one holds

## Synopsis

```
geo_hex_bin <s>
```
```
input:  {lon: float64, lat: float64, ...}                       (WGS 84 points)
output: {s: float64, id: string, c: int64, r: int64, n: int64,
         lon: float64, lat: float64, geometry: Polygon}         (one row per hexagon that holds points)
```

| Function | Returns |
|---|---|
| `geo_hex_cell(lon, lat, s)` | `{s, id, c, r}`: the hexagon of a point |
| `geo_hex_center(c, r, s)` | `[lon, lat]`: the centre of a hexagon |
| `geo_hex_polygon(c, r, s)` | the outline of a hexagon, a Polygon (typed) in longitude and latitude |

Library: `geo-hex.spq` (with `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` and `st-extra.spq`).  Equivalents in PostGIS:
`ST_HexagonGrid` and `ST_Hexagon`, joined to the points and counted; H3's `latLngToCell` for a global grid.

## Description

The hexagons are pointy-top, of area `<s>` km², on a grid drawn in Québec Lambert (EPSG:32198, see
[Projections](../functions/st_transform.md); other projections will be added progressively to `st_transform`, see
[Supported Projections](../functions/st_transform.md#supported-projections)).  Lambert is conformal, not equal-area, so the area on the ground of
a hexagon varies with latitude: exactly `<s>` km² at 46° N and 60° N (the standard parallels), 0.4 % less at 45° N,
up to 1.5 % more near 53° N, 1.1 % less at 62° N (PROJ's areal scale of EPSG:32198).  The grid's origin is
Lambert's (0, 0), so a hexagon keeps its `id` from one run to the next, and
every layer binned at the same size shares the same hexagons.

With side a = √(2 s / 3√3), columns are a√3 apart and rows 1.5 a apart, odd rows shifted by half a column.  The
hexagon of column `c` and row `r` has its centre at (c a√3 + (r odd ? a√3/2 : 0), 1.5 a r) in Lambert metres; `id` is
`"c_r"`.  A point goes to the hexagon whose centre is nearest: the hexagon it lies in.

`geo_hex_bin` counts the points of each hexagon.  To count by category, or to sum a value, use `geo_hex_cell` and
aggregate:

```
values {h:geo_hex_cell(lon, lat, 1), categorie} | aggregate n:=count() by c:=h.c, r:=h.r, categorie
```

Hexagons are one tessellation among others: [geo_scan](geo_scan.md) gives the cells of a square or hexagonal grid
that lie in polygons (rasterization), and [geo_voronoi](geo_voronoi.md) the Voronoi cells and Delaunay triangles of points.

## Examples

---

```mdtest-input pts.json
{"nom":"Château Frontenac","lon":-71.2056,"lat":46.8118}
{"nom":"Parlement","lon":-71.2141,"lat":46.8087}
{"nom":"Gare du Palais","lon":-71.2140,"lat":46.8173}
{"nom":"Université Laval","lon":-71.2757,"lat":46.7818}
{"nom":"Aéroport","lon":-71.3933,"lat":46.7911}
```

The hexagon of a point, in hexagons of 1 km²:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-hex.spq -s -c "values geo_hex_cell(-71.2056, 46.8118, 1)"
```
```mdtest-output
{s:1.,id:"-192_340",c:-192,r:340}
```

---

Five places of Québec City in hexagons of 1 km², then 25 km²:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-hex.spq -s -c "
  geo_hex_bin 1 | values {id, n} | sort -r n, id" ~/pts.json
```
```mdtest-output
{id:"-192_340",n:2}
{id:"-206_339",n:1}
{id:"-197_337",n:1}
{id:"-193_341",n:1}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-hex.spq -s -c "
  geo_hex_bin 25 | values {id, n} | sort -r n, id" ~/pts.json
```
```mdtest-output
{id:"-38_68",n:3}
{id:"-41_68",n:1}
{id:"-40_67",n:1}
```

At 1 km², the Château Frontenac and the Parlement, 730 m apart, share `-192_340`, while the Gare du Palais, 880 m
from the Château, falls in another hexagon; at 25 km², the three share `-38_68`.  The grids do not nest: a hexagon
of 25 km² is not made of hexagons of 1 km², so counts at one size cannot be added up into the other.

---

The centre of a hexagon, and the area of its outline on the ellipsoid, in km²:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-hex.spq -s -c "
  values geo_hex_center(-192, 340, 1) | values [round(this[0] * 10000) / 10000, round(this[1] * 10000) / 10000]"
```
```mdtest-output
[-71.2079,46.808]
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-hex.spq -s -c "
  values round(st_area(geo_hex_polygon(-192, 340, 1)) / 1000) / 1000"
```
```mdtest-output
1.003
```

1.003, not 1: at 46.8° N, between the standard parallels, the Lambert scale is 0.9985, so a hexagon covers 0.3 %
more ground.

## Common uses

![Map of the island of Montréal: the shops of OpenStreetMap counted in hexagons of 0.25 km², darkest downtown, along the Plateau and Rosemont, and at the shopping centres of the West Island](../../images/maps/shops-hex-montreal.svg)

<small>Map data from OpenStreetMap, © OpenStreetMap contributors, available under the Open Database License (ODbL) 1.0 — https://www.openstreetmap.org/copyright. Extracted 2026-12-25. The derived dataset in `data/osm/` is licensed under the ODbL 1.0 (https://opendatacommons.org/licenses/odbl/1-0/).</small><br>
<small>Boundaries: Découpages administratifs (SDA), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25.</small><br>
<small>Hydrography: Géobase du réseau hydrographique du Québec (GRHQ), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25.</small>

The 7 670 shops of OpenStreetMap in the region of Montréal fall in 803 hexagons of 0.25 km²; the 80 hexagons with
25 shops or more hold half of them.  The busiest is downtown, around Sainte-Catherine Street (190 shops), then
Jean-Talon and the Plaza Saint-Hubert (137), and a shopping centre of Pointe-Claire (129).  The counts of `data/osm/`
were made by `geo_hex_bin 0.25` on the shops inside a municipality of the region (`st_contains`); only the counts
are kept, never a shop.  A kernel density of the same shops ranks Plaza Saint-Hubert ahead of downtown: the two
answer at different scales (see [Counts in Hexagons or a Kernel Density?](geo_kde.md#counts-in-hexagons-or-a-kernel-density)).
The three busiest hexagons, and their centres:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-hex.spq -s -c "
  sort -r n, c, r | head 3
  | values {c, r, n, centre:[unnest geo_hex_center(c, r, 0.25) | values round(this * 1000) / 1000]}" ../../../../data/osm/montreal-shops-hex.jsonl
```
```mdtest-output
{c:-738,r:390,n:190,centre:[-73.572,45.502]}
{c:-743,r:399,n:137,centre:[-73.607,45.538]}
{c:-776,r:384,n:129,centre:[-73.83,45.464]}
```

The counts are made again by [`scripts/maps/fetch-geometry.sh`](../../scripts/maps/fetch-geometry.sh), with the
Overpass query of `data/osm/montreal-shops.overpassql`; the map is drawn by
[`scripts/maps/hex-shops.sh`](../../scripts/maps/hex-shops.sh) (`sh doc/book-spatial/src/scripts/maps/hex-shops.sh data
map.svg` at the root of the repository), each hexagon by `geo_hex_polygon`.
