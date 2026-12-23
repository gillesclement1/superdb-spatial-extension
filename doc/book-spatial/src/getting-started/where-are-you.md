# Where Are You?

"Hello World" for geometry is a point and a few areas: which area holds the
point, and how far away are the others?  The examples run in the directory
of the library files (see [Installation](install.md)).

## One Point, One Polygon

A point is built with `st_point(lon, lat)`, and a polygon is a GeoJSON
value written inline.  Is the point inside?
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_within(st_point(-71.207, 46.812), {type:'Polygon',coordinates:[[[-71.215,46.808],[-71.200,46.808],[-71.200,46.818],[-71.215,46.818],[-71.215,46.808]]]})"
```
```mdtest-output
true
```
The answer is a plain SuperSQL value, here a `bool`, and the polygon a
plain record: there is no geometry type to construct first.

## A Layer of Areas

Real areas come from a file.  Here are three neighbouring ones, as
newline-delimited GeoJSON features, in `areas.json`:
```mdtest-input areas.json
{"name":"Old Town","geometry":{"type":"Polygon","coordinates":[[[-71.215,46.808],[-71.200,46.808],[-71.200,46.818],[-71.215,46.818],[-71.215,46.808]]]}}
{"name":"Harbour","geometry":{"type":"Polygon","coordinates":[[[-71.200,46.808],[-71.190,46.808],[-71.190,46.818],[-71.200,46.818],[-71.200,46.808]]]}}
{"name":"Plains","geometry":{"type":"Polygon","coordinates":[[[-71.230,46.795],[-71.215,46.795],[-71.215,46.808],[-71.230,46.808],[-71.230,46.795]]]}}
```
Name the point once with a
[constant](https://superdb.org/super-sql/declarations/constants.html), and
ask each area where it stands:
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "const here = st_point(-71.207, 46.812) values {name, where: st_contains(geometry, here) ? 'inside' : st_intersects(geometry, here) ? 'on the boundary' : 'outside'}" ~/areas.json
```
```mdtest-output
{name:"Old Town",where:"inside"}
{name:"Harbour",where:"outside"}
{name:"Plains",where:"outside"}
```
The point lies west of Harbour, which begins at the meridian -71.2, and
north of Plains, which ends at latitude 46.808.  The order of the tests
matters: `st_intersects` is true inside as well as on the boundary, so
`st_contains` is asked first.

## On the Boundary

Old Town and Harbour share the meridian -71.2.  A point exactly on it is in
neither interior, but it touches both:
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "const here = st_point(-71.2, 46.812) where st_intersects(geometry, here) | values {name, inside: st_contains(geometry, here)}" ~/areas.json
```
```mdtest-output
{name:"Old Town",inside:false}
{name:"Harbour",inside:false}
```
The test is exact on a grid: coordinates are rounded to 1e-7 degree (about
1 cm) and compared as integers, so a point on a boundary is found on the
boundary every time, whatever the floating-point rounding of its decimal
coordinates.  A point within about half a grid step of a boundary can be
reported on it.

## How Far?

Distances are geodesic, in metres on the WGS 84 ellipsoid, and 0 for an
area that holds the point:
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "const here = st_point(-71.207, 46.812) values {name, m: round(st_distance(here, geometry))::int64} | sort m" ~/areas.json
```
```mdtest-output
{name:"Old Town",m:0}
{name:"Harbour",m:534}
{name:"Plains",m:755}
```
A distance runs to the nearest point of the boundary, not to the centre:
534 m is the gap east to Harbour's side on the meridian -71.2, 755 m the gap
to the corner of Plains at (-71.215, 46.808).  `st_distance` relates a point
to a point, a line or a polygon; two polygons give an error.

## Many Points, Many Areas

The scalar functions test one point against one geometry.  For a whole
layer of points against a whole layer of polygons, the
[geo_locate](../super-sql/operators/geo_locate.md) operator prepares the
polygons once in a SuperDB database, then locates every point with joins
on grid keys, the way PostGIS would use a spatial index.
