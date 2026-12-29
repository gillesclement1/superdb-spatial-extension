# spatial.transform

*Function*

coordinates from one EPSG code to another: the systems of Québec, and UTM

Library: `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq` (include all five).  The examples run in the
`lib/` directory.

**What it is for.**  A position can be written in several systems: as longitude and latitude in degrees (EPSG:4326),
or as x and y in metres on a flat map, a *projection* (see
[Coordinates and Reference Systems](../../geospatial/coordinates.md)).  `spatial.transform` rewrites the same positions
from one system to another; the place on the ground does not change.  Use it to measure or compute in metres in a
plane (the statistics operators ask for a projection), to match a layer delivered in a projection, or to draw a map.
For all of Québec, Québec Lambert (EPSG:32198); for local work, an MTM zone (3° wide) or a UTM zone (6° wide), where
the distortion of the flat map is smallest.

**Accuracy.**  `spatial.transform` converts the positions of a geometry between longitude/latitude and the projected systems used in
Québec, or the zones of the Universal Transverse Mercator (UTM), in SuperSQL only (no PROJ); no other projection.  For
the systems of Québec, it agrees with PROJ within a few nanometres on 15 000 points across Québec (south, Gaspésie,
Îles-de-la-Madeleine, Nunavik): the transverse Mercator uses Krüger's series to the sixth order (Karney 2011), the
Lambert conic and the Mercator their closed forms.  This is the numerical precision of the computation, not the
accuracy of the positions, which depends on the datum (below).

UTM against PROJ, on 222 points in 60 zones, north and south, up to 3° from the central meridian: within 0.12 mm
(the series use the GRS 80 ellipsoid, whose flattening differs from WGS 84's by 1e-11) and a few nanometres for NAD83
and NAD83(CSRS), from their own longitude and latitude.  As in PROJ, a point is projected in the zone asked for, even
outside it (accuracy drops far from the central meridian).

Datum: none is shifted.  NAD83 and NAD83(CSRS) positions are taken as WGS 84 positions, as everywhere in this
library; the projections themselves use the GRS 80 ellipsoid, as PROJ does.  From EPSG:4326, PROJ applies a datum
shift; compared with PROJ on the points tested across Québec, the difference is about 1.5 m at most (0.05 to 0.54 m
to Québec Lambert, about 1 m to the MTM zones of NAD83(CSRS), depending on the transformation PROJ selects).
`spatial.transform` gives PROJ's result from EPSG:4269 or 4617.  For work at the metre level, transform the datum with
another tool first.

`spatial.transform` changes the numbers, not the place: the geometry is the same on the ground, written in another
system.  A value carries no SRID: both codes are arguments, and the first is trusted.  Given the wrong one, the
result is a plausible place elsewhere, without an error (see
[Which System Is a Geometry In?](../../geospatial/coordinates.md#which-system-is-a-geometry-in)).  The measures and
the point-in-polygon tests also take projected coordinates, in the plane; the other `st_` functions expect longitude
and latitude: bring a projected geometry back with `spatial.transform(g, code, 4326)` first.

| Function | Returns |
|---|---|
| [`spatial.transform`](#spatialtransform) | geometry |

## Supported Projections

The codes below are the ones `spatial.transform` knows today; any other code gives the error "spatial.transform: unsupported
EPSG code".  EPSG:900913, the old code of Web Mercator, is read as 3857.

More projections will be added progressively in the coming weeks, in order of priority.  To ask for one, open an
issue on the repository: <https://github.com/gillesclement1/superdb-spatial-extension/issues>.

| EPSG | System | Projection |
|---|---|---|
| 4326, 4269, 4617 | WGS 84, NAD83, NAD83(CSRS) | longitude, latitude |
| 3857 | WGS 84 / Pseudo-Mercator | Mercator on the sphere of radius 6378137 |
| 32198, 6622 | NAD83 / Québec Lambert, NAD83(CSRS)v2 / Québec Lambert | Lambert conic, parallels 60°N and 46°N, origin 44°N 68.5°W |
| 32183–32190 | NAD83 / MTM zones 3–10 | transverse Mercator, k = 0.9999, false easting 304 800 m, central meridians 58.5°W to 79.5°W |
| 2945–2952 | NAD83(CSRS) / MTM zones 3–10 | the same |
| 32601–32660, 32701–32760 | WGS 84 / UTM zones 1N–60N, 1S–60S | transverse Mercator, k = 0.9996, false easting 500 000 m, false northing 10 000 000 m in the south, central meridian 6 × zone − 183° |
| 26901–26923 | NAD83 / UTM zones 1N–23N | the same |
| 3154–3157, 2955–2957, 3158–3160, 2958–2962, 3761 | NAD83(CSRS) / UTM zones 7N–10N, 11N–13N, 14N–16N, 17N–21N, 22N | the same |

## spatial.transform

```
spatial.transform(g geometry, from int64, to int64) -> geometry
```

PostGIS: `ST_Transform(geom, from_proj, to_srid)`.

Every position of `g`, from the system `from` to the system `to`; an altitude is kept.  An unknown code is an error.

To Québec Lambert and back:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.transform(spatial.point(-71.2, 46.8), 4326, 32198), spatial.transform(spatial.transform(spatial.point(-71.2, 46.8), 4326, 32198), 32198, 4326)"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Point"={coordinates:"spatial.Position",bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[-205749.44240987583,315495.6098290887]}::spatial.Point
{coordinates:[-71.2,46.79999999999998]}::spatial.Point
```

The round trip returns 46.79999999999998: 2e-14 degree, a few nanometres, the rounding of float64 arithmetic, far
below the 1e-7 degree grid of the predicates.  It shows the two directions agree, not that the position is right
to the metre: no datum is shifted.

To UTM zone 19N (Québec City) and 19S (Santiago, Chile):

```mdtest-command dir=lib
super -s -c "import spatial values spatial.transform(spatial.point(-71.2, 46.8), 4326, 32619), spatial.transform(spatial.point(-70.5, -33.4), 4326, 32719)"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Point"={coordinates:"spatial.Position",bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[332123.17033558304,5.185289256364311e+06]}::spatial.Point
{coordinates:[360505.6198961836,6.303362288226267e+06]}::spatial.Point
```

Both points lie west of the central meridian of zone 19 (69°W), so their eastings are below 500 000 m.  The
northing of Santiago includes the false northing of the southern zones: 10 000 000 − 6 303 362 = 3 696 638 m south
of the equator.

To MTM zone 7 (NAD83(CSRS)) and Web Mercator:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.transform(spatial.point(-71.2, 46.8), 4326, 2949), spatial.transform(spatial.point(-71.2, 46.8), 4326, 3857)"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Point"={coordinates:"spatial.Position",bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[251367.88759310008,5.184732669197864e+06]}::spatial.Point
{coordinates:[-7.925947744481078e+06,5.909489863677088e+06]}::spatial.Point
```

Web Mercator metres are not ground metres: at 46.8°N they stretch distances about 1.46 times (0.1° of longitude
is 11 132 m there, 7 634 m on the ground).

The width of the square of the examples along its southern edge, in Québec Lambert (m):

```mdtest-command dir=lib
super -s -c "import spatial values spatial.transform({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, 4326, 32198) | values round(this.coordinates[0][1][0] - this.coordinates[0][0][0])"
```
```mdtest-output
7617.
```

This is the difference of eastings only.  At 71.2°W, 2.7° from the central meridian of the Lambert projection, the
parallel is tilted on the grid (the northing changes by 293 m along the edge), and the scale factor between the
standard parallels is below 1: the edge is 7 622 m on the grid and 7 634 m on the ground (`spatial.length` of the edge in
longitude and latitude).  For lengths on the ground, measure in longitude and latitude.

An unknown code:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.transform(spatial.point(-71.2, 46.8), 4326, 2154)"
```
```mdtest-output
error({message:"spatial.transform: unsupported EPSG code (4326, 4269, 4617, 3857, 32198, 6622, MTM 32183-32190 and 2945-2952, UTM 32601-32660, 32701-32760, 26901-26923, 2955-2962, 3154-3160, 3761)",on:2154})
```

## Common uses

*Speed at scale: [Measures](../../benchmarks.md#measures) in Benchmarks.*

*The map of this example, and how to read it, are in [Coordinates and Reference Systems](../../geospatial/coordinates.md).*

**The area of a region on the ellipsoid and on two maps.**  Nord-du-Québec, measured in longitude and latitude, in
Québec Lambert and in Web Mercator, on the extract of `data/` (stored in Québec Lambert):

```mdtest-command dir=lib
super -s -c "import spatial
  from '../../../../data/sda/regions.jsonl'
  | values {g:spatial.transform(geometry, 32198, 4326), lam:geometry}
  | where spatial.contains(g, spatial.point(-75.0, 52.0))
  | values {ellipsoid_km2:round(spatial.area(g) / 1e6), lambert_km2:round(spatial.area(lam) / 1e6), mercator_km2:round(spatial.area(spatial.transform(g, 4326, 3857)) / 1e6)}"
```
```mdtest-output
{ellipsoid_km2:860017.,lambert_km2:852080.,mercator_km2:2776958.}
```

On projected coordinates (a coordinate beyond 360), `spatial.area` is planar, in the units of the coordinates, as
PostGIS on `geometry`: the same function measures the ellipsoid in longitude and latitude and the map in a
projection.  The circles are the rings of 72 points at 200 km from their centre (`spatial.project`).

The map is drawn by [`scripts/maps/projections-regions.sh`](../../scripts/maps/projections-regions.sh) (`sh
doc/book-spatial/src/scripts/maps/projections-regions.sh data map.svg` at the root of the repository), from the
extract that [`scripts/maps/fetch.sh`](../../scripts/maps/fetch.sh) writes to `data/`.
