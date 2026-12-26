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

Real areas come from a file.  Here are three neighbouring ones, one record
per line, in `areas.json`.  Each line is a row of a layer: a name and a
geometry side by side.  (A GeoJSON file wraps the same row in a Feature,
with the name under `properties`; `values {...properties, geometry}` turns
one into the other, see [File Formats](../super-sql/preparer/formats.md).)
```mdtest-input areas.json
{"name":"Old Town","geometry":{"type":"Polygon","coordinates":[[[-71.215,46.808],[-71.200,46.808],[-71.200,46.818],[-71.215,46.818],[-71.215,46.808]]]}}
{"name":"Harbour","geometry":{"type":"Polygon","coordinates":[[[-71.200,46.808],[-71.190,46.808],[-71.190,46.818],[-71.200,46.818],[-71.200,46.808]]]}}
{"name":"Plains","geometry":{"type":"Polygon","coordinates":[[[-71.230,46.795],[-71.215,46.795],[-71.215,46.808],[-71.230,46.808],[-71.230,46.795]]]}}
```
Name the point once with a
[constant](https://superdb.org/super-sql/declarations/constants.html), and
ask each area where it stands:
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "( const here = st_point(-71.207, 46.812) values {name, where: st_contains(geometry, here) ? 'inside' : st_intersects(geometry, here) ? 'on the boundary' : 'outside'} )" ~/areas.json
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
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "( const here = st_point(-71.2, 46.812) where st_intersects(geometry, here) | values {name, inside: st_contains(geometry, here)} )" ~/areas.json
```
```mdtest-output
{name:"Old Town",inside:false}
{name:"Harbour",inside:false}
```
> [!IMPORTANT]
> **Key assumption: numerical precision.**  Three different things:
> - *the precision of the coordinates*: for the tests, positions are rounded
>   to a grid of 1e-7 degree (1.1 cm north–south, 0.76 cm east–west at
>   46.8° N).  Two positions closer than that can become one, and a point
>   within half a step of a boundary can be reported on it;
> - *the exactness of the tests*: on the rounded coordinates, the tests are
>   computed with integers, so a point on a boundary is found on the
>   boundary every time, whatever the floating-point rounding of its decimal
>   coordinates;
> - *the accuracy of the data*: how close the boundary in the file is to the
>   boundary on the ground.  That comes from the source (a survey, a
>   generalisation to 500 m, the 1.5 m between NAD83 and WGS 84), not from
>   the extension: an exact test on a boundary drawn 10 m off gives an exact
>   answer about the wrong line.
>
> All the figures of precision are gathered on the page [Types](../super-sql/types.md#precision).

## How Far?

Distances are geodesic, in metres on the WGS 84 ellipsoid, and 0 for an
area that holds the point:
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "( const here = st_point(-71.207, 46.812) values {name, m: round(st_distance(here, geometry))::int64} | sort m )" ~/areas.json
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

## Which Pairs the Predicates Take

The tests above, `st_contains`, `st_within`, `st_intersects` and their kin,
are called *predicates*: functions that answer true or false about how two
shapes relate.  They carry the names of PostGIS, but not all of its
behaviour: they take a point and a point, or a point and a polygon.  Two
polygons, or a line, give an error rather than an answer:
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_intersects(st_makeenvelope(-71.3, 46.8, -71.2, 46.9), st_makeenvelope(-71.25, 46.85, -71.1, 47.0))"
```
```mdtest-output
error({message:"st: only point x point and point x polygon here; for polygon x polygon use geo_de9im_staged"})
```

> [!IMPORTANT]
> **Key assumption: which pairs the predicates take.**  The scalar
> predicates relate a point to a point or to a polygon.  To relate two
> layers of polygons (which buildings lie within a flood zone, which
> municipalities touch), use the operators made for whole layers:
> [geo_relate](../super-sql/operators/geo_relate.md) (do they meet, is one
> within the other) and
> [geo_de9im_staged](../super-sql/operators/geo_de9im.md) (every relation,
> from the DE-9IM matrix).

## Many Points, Many Areas

The scalar functions test one point against one geometry.  For a whole
layer of points against a whole layer of polygons, the
[geo_locate](../super-sql/operators/geo_locate.md) operator prepares the
polygons once in a SuperDB database, then locates every point with joins
on grid keys: the prepared datasets play the part of a spatial index, a
structure that finds the few polygons near a point without testing them
all.
