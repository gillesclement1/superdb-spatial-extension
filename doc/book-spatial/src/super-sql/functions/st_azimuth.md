# spatial.azimuth, spatial.project

*Functions*

directions and destinations on the WGS 84 ellipsoid

| At a glance | |
|---|---|
| Input | two Points (`spatial.azimuth`); a Point, a distance and an azimuth (`spatial.project`) |
| Output | `spatial.azimuth`: float64; `spatial.project`: a Point |
| Units | angles in radians, clockwise from north, in [0, 2π); distances in metres on the ellipsoid; projected coordinates: the units of the projection, angles clockwise from the y axis |
| Edge cases | `spatial.azimuth` of a point and itself: null |
| Limitations | nearly antipodal points (about 20,000 km apart) are less accurate (3e-4 degree) |
| Related | [spatial.rotate](st_affine.md), whose angles turn counter-clockwise; [Understanding Distances, Areas and Units](../../geospatial/units.md) |

Library: `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` (include all four).  The examples run in the
`lib/` directory.  Geometries are GeoJSON values or typed ones, either form as an argument
(see [Types](../types.md) and [Queries on Typed Geometries](../typed-geometries.md)); the names are in
lower case only (`spatial.area`, not `ST_Area`): user functions of SuperSQL are case sensitive.

Both functions solve a geodesic problem on the ellipsoid, with Vincenty's formulas in ten unrolled steps, as
PostGIS does on the `geography` type.  Against GeographicLib (PROJ's `geod`), the azimuths agree within 1e-9
degree at mid-latitudes and the projected points within 1e-6 m at 250 km.  Nearly antipodal points (about 20,000 km apart)
are less accurate (3e-4 degree), a known limit of Vincenty's method.

On projected coordinates (a coordinate of a point beyond 360 in absolute value, see
[st_* measures](st_measures.md)), both are planar, in the units of the coordinates, as PostGIS on `geometry`:
`spatial.azimuth` is atan2(dx, dy), clockwise from the y axis, and `spatial.project` moves the point by d sin(azimuth),
d cos(azimuth).

| Function | Returns |
|---|---|
| [`spatial.azimuth`](#spatialazimuth) | float64 |
| [`spatial.project`](#spatialproject) | Point |

## spatial.azimuth

```
spatial.azimuth(a Point, b Point) -> float64
```

PostGIS: `ST_Azimuth(geog, geog)`.

The direction of the geodesic from `a` to `b` at `a`, in radians clockwise from north, in [0, 2π); null when `a` and `b` are the same point.

Difference from PostGIS: PostGIS on `geometry` gives the planar angle; this is the `geography` azimuth.

Example (in degrees):

```mdtest-command dir=lib
super -s -c "import spatial values spatial.azimuth(spatial.point(-73, 45), spatial.point(-72, 46)) * 180.0 / pi()"
```
```mdtest-output
34.7604069643036
```

### Common uses

*Speed at scale: [Measures](../../benchmarks.md#measures) in Benchmarks.*

**In which direction is Lévis from the Château Frontenac?**  The azimuth in degrees from north, clockwise:

```mdtest-command dir=lib
super -s -c "import spatial values round(spatial.azimuth(spatial.point(-71.2054, 46.8118), spatial.point(-71.1817, 46.8033)) * 180 / pi())"
```
```mdtest-output
118.
```

About 118°, east-south-east, across the river.

---

**The bearing of each reach of a river**, from its positions (where it turns):

```mdtest-command dir=lib
super -s -c "import spatial values [[-71.37,46.86],[-71.33,46.84],[-71.29,46.83],[-71.25,46.82]] | values [round(spatial.azimuth(spatial.point(this[0][0], this[0][1]), spatial.point(this[1][0], this[1][1])) * 180 / pi()), round(spatial.azimuth(spatial.point(this[1][0], this[1][1]), spatial.point(this[2][0], this[2][1])) * 180 / pi()), round(spatial.azimuth(spatial.point(this[2][0], this[2][1]), spatial.point(this[3][0], this[3][1])) * 180 / pi())]"
```
```mdtest-output
[126.,110.,110.]
```

## spatial.project

```
spatial.project(p Point, d number, azimuth number) -> Point
```

PostGIS: `ST_Project(geog, distance, azimuth)`.

The point at `d` metres from `p` along the geodesic that leaves it in direction `azimuth` (radians clockwise from north).  The longitude is brought into [-180, 180].

Example:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.project(spatial.point(-73, 45), 135869.091, 34.7604069643 * pi() / 180.0)"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Point"={coordinates:"spatial.Position",bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[-72.00000000185008,45.99999999819076]}::spatial.Point
```

### Common uses

*Speed at scale: [Measures](../../benchmarks.md#measures) in Benchmarks.*

**A point 500 m downstream**, in the direction of the river at a station (azimuth 110°): for instance to place a second sample.

```mdtest-command dir=lib
super -s -c "import spatial values spatial.project(spatial.point(-71.29, 46.83), 500, 110 * pi() / 180) | values {lon:round(this.coordinates[0] * 1e5) / 1e5, lat:round(this.coordinates[1] * 1e5) / 1e5}"
```
```mdtest-output
{lon:-71.28384,lat:46.82846}
```

## See also

- [spatial.distance](st_measures.md#spatialdistance)
- T. Vincenty, *Direct and inverse solutions of geodesics on the ellipsoid*, Survey Review 23 (1975)
