# geo_point_on_surface

*Operator*

a point inside each polygon, for a label or a marker

## Synopsis

```
geo_point_on_surface
```
```
input:  {pid: any, geometry: Polygon | MultiPolygon}
output: {pid: any, x: float64, y: float64}
```

Library: `geo.spq` (with `geo-types.spq`).  PostGIS equivalent: `ST_PointOnSurface(geom)`.

## Description

The `geo_point_on_surface` operator gives, for each polygon, a point that lies inside it, which the centroid does
not guarantee (a crescent's centroid is outside it).  It is computed operation for operation as GEOS
`InteriorPointArea`, what PostGIS returns:
- for each polygon, the scan line is the horizontal line halfway between the two vertex latitudes nearest the
  centre of its box;
- the point is the middle of the widest interior section of that line;
- for a MultiPolygon, the first polygon with the widest section wins.

A null or empty geometry gives no row; a polygon the scan line does not cross gives its first vertex.  A value
that is not a valid geometry gives the row `{pid, x, y}` with the error of `geo_typed`, `{message, on}`, in `x`
and `y`, and another kind the error "geo_point_on_surface: a Polygon or a MultiPolygon is expected" (2.0; 1.x gave `{x: null, y: null}` for a
LineString or an empty polygon, and dropped an invalid one).  Each geometry is computed by a function of its row
(no join), so the rows spread over the threads.

Differences from PostGIS: an operator on a stream of rows, not a scalar; join back on `pid` to keep the other
fields.  The results are those of GEOS (same scan line, same section).

## Examples

---

A U-shaped polygon, whose centroid lies in its notch:

```mdtest-input u.json
{"pid":1,"geometry":{"type":"Polygon","coordinates":[[[0.0,0.0],[3.0,0.0],[3.0,3.0],[2.0,3.0],[2.0,1.0],[1.0,1.0],[1.0,3.0],[0.0,3.0],[0.0,0.0]]]}}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  from '$HOME/u.json'
  | fork (geo_point_on_surface | values {what:'point on surface', p:[x, y]})
         (values {what:'centroid', p:st_centroid(geometry).coordinates})
  | sort what"
```
```mdtest-output
{what:"centroid",p:[1.5,1.3571428571428572]}
{what:"point on surface",p:[0.5,2.]}
```

The centroid (1.5, 1.36) falls in the notch, outside the polygon; the point on surface (0.5, 2) is inside.

The scan line is y = 2, halfway between the vertex latitudes 1 and 3 on either side of the box's centre (1.5); it
crosses both arms in sections of width 1, and of equal sections the leftmost wins.  Only being inside is guaranteed,
not a distance from the boundary: where the widest section is narrow, the point lies close to an edge.

---

SQL:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "SELECT pid, x, y FROM (FROM '$HOME/u.json' | geo_point_on_surface)"
```
```mdtest-output
{pid:1,x:0.5,y:2.}
```

## See also

- PostGIS [ST_PointOnSurface](https://postgis.net/docs/ST_PointOnSurface.html)
- [st_centroid](../functions/st_centroid.md)
