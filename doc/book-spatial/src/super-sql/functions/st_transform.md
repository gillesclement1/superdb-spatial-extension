# st_transform

*Functions*

coordinates from one EPSG code to another, for Québec

Library: `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq` (include all four, in this order).  The examples run in the
`lib/` directory.

`st_transform` converts the positions of a geometry between longitude/latitude and the projected systems used in
Québec, in SuperSQL only (no PROJ).  It is exact to a few nanometres against PROJ on 15 000 points across Québec
(south, Gaspésie, Îles-de-la-Madeleine, Nunavik): the transverse Mercator uses Krüger's series to the sixth order
(Karney 2011), the Lambert conic and the Mercator their closed forms.

| EPSG | System | Projection |
|---|---|---|
| 4326, 4269, 4617 | WGS 84, NAD83, NAD83(CSRS) | longitude, latitude |
| 3857 | WGS 84 / Pseudo-Mercator | Mercator on the sphere of radius 6378137 |
| 32198, 6622 | NAD83 / Québec Lambert, NAD83(CSRS)v2 / Québec Lambert | Lambert conic, parallels 60°N and 46°N, origin 44°N 68.5°W |
| 32183–32190 | NAD83 / MTM zones 3–10 | transverse Mercator, k = 0.9999, false easting 304 800 m, central meridians 58.5°W to 79.5°W |
| 2945–2952 | NAD83(CSRS) / MTM zones 3–10 | the same |

Datum: none is shifted.  NAD83 and NAD83(CSRS) positions are taken as WGS 84 positions, as everywhere in this
library; the projections themselves use the GRS 80 ellipsoid, as PROJ does.  From EPSG:4326, PROJ applies a datum
shift of up to 4.9 m to EPSG:32198 and 1.2 m to the MTM zones of NAD83(CSRS): `st_transform` gives PROJ's result
from EPSG:4269 or 4617.

A value carries no SRID: both codes are arguments.  The other `st_` functions expect longitude and latitude: bring a
projected geometry back with `st_transform(g, code, 4326)` first.

| Function | Returns |
|---|---|
| [`st_transform`](#st_transform) | geometry |

## st_transform

```
st_transform(g geometry, from int64, to int64) -> geometry
```

PostGIS: `ST_Transform(geom, from_proj, to_srid)`.

Every position of `g`, from the system `from` to the system `to`; an altitude is kept.  An unknown code is an error.

To Québec Lambert and back:

```mdtest-command dir=lib
super -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_transform(st_point(-71.2, 46.8), 4326, 32198), st_transform(st_transform(st_point(-71.2, 46.8), 4326, 32198), 32198, 4326)"
```
```mdtest-output
{type:"Point",coordinates:[-205749.44240987583,315495.6098290887]}
{type:"Point",coordinates:[-71.2,46.79999999999998]}
```

To MTM zone 7 (NAD83(CSRS)) and Web Mercator:

```mdtest-command dir=lib
super -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_transform(st_point(-71.2, 46.8), 4326, 2949), st_transform(st_point(-71.2, 46.8), 4326, 3857)"
```
```mdtest-output
{type:"Point",coordinates:[251367.88759310008,5.184732669197864e+06]}
{type:"Point",coordinates:[-7.925947744481078e+06,5.909489863677088e+06]}
```

The width of the square of the examples along its southern edge, in Québec Lambert (m):

```mdtest-command dir=lib
super -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_transform({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, 4326, 32198) | values round(this.coordinates[0][1][0] - this.coordinates[0][0][0])"
```
```mdtest-output
7617.
```

An unknown code:

```mdtest-command dir=lib
super -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_transform(st_point(-71.2, 46.8), 4326, 2154)"
```
```mdtest-output
error({message:"st_transform: unsupported EPSG code (4326, 4269, 4617, 3857, 32198, 6622, 32183-32190, 2945-2952)",on:2154})
```
