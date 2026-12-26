# Building Geometries

**The problem.**  The questions so far tested shapes that already existed.  Many questions need a new shape: one
point to stand for a municipality on a map, the band within 100 m of a river, the part of a park that lies in each
municipality, the area that a set of schools spans.  This page names the constructions a reader meets first, and
what each one guarantees.

## A Point That Stands for a Polygon

The *centroid* of a polygon is its balance point, the average of its area.  It is easy to compute, and it is the
usual choice for a label or for a distance between two areas.  It does not always fall inside: for a shape that
bends, a U or a municipality wrapped around a neighbour, the balance point is in the hollow.

![The municipality of Westbury, which wraps around a neighbour: its centroid, computed by st_centroid, lies in the neighbour, outside Westbury; the point given by geo_point_on_surface lies inside](../images/maps/centroid-westbury.svg)

<small>Data: Découpages administratifs (SDA), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25. Modified: geometry, code and name only; generalised by the server.</small>

When the point must lie inside, to label the area or to join it to another layer by position, use
[geo_point_on_surface](../super-sql/operators/geo_point_on_surface.md), an operator on a stream of
`{pid, geometry}` rows, which guarantees a point in the interior.  The same comparison on a U:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "(
  const u = {type:'Polygon', coordinates:[[[0.,0.],[3.,0.],[3.,3.],[2.,3.],[2.,1.],[1.,1.],[1.,3.],[0.,3.],[0.,0.]]]}
  values {pid:1, geometry:u}
  | geo_point_on_surface
  | values {centroid:st_centroid(u).coordinates, centroid_inside:st_contains(u, st_centroid(u)),
            point_on_surface:[x, y], inside:st_contains(u, st_point(x, y))} )"
```
```mdtest-output
{centroid:[1.5,1.3571428571428572],centroid_inside:false,point_on_surface:[0.5,2.],inside:true}
```

## The Places Within a Distance

A *buffer* is the set of places within a distance of a geometry: a disc around a point, a band along a river, a
polygon grown (or, with a negative distance, shrunk) at its edge.  It answers "what lies within 100 m of the
river?" as a polygon that can then be measured, drawn or overlaid.  The distance is in metres on the ground; the
extension builds buffers with a multi-step operation,
[geo_buffer](../super-sql/multi-step/geo_buffer.md), a driver script that runs several queries in turn, and
whose page shows bands of 10 to 500 m along the Rivière Saint-Charles.

A buffer is not needed to *select* what lies near: the predicate `st_dwithin(geometry, point, 100.0)` answers that
directly, without building any shape (see the schools near the flood zones of Maniwaki on the
[st_* predicates](../super-sql/functions/st_predicates.md) page).  Build the buffer when the band itself is the
result.

## Cutting and Combining Areas

Two layers of polygons, protected areas and municipalities, combine in four ways, the set operations of
geometry, an *overlay*:
- **intersection**: the parts that lie in both, each piece with the ids of its two parents (the protected part of
  each municipality);
- **difference**: what is in the first and not in the second;
- **union**: everything, with the shared boundaries dissolved;
- **symmetric difference**: what is in one but not in both.

The result is a new layer of polygons, not a true or false answer.  [geo_overlay](../super-sql/multi-step/geo_overlay.md),
another multi-step operation, computes the four; its page maps the protected areas of Estrie cut by the municipal
limits.  When only the area of each intersection is needed, not its shape,
[geo_intersection_area](../super-sql/operators/geo_intersection_area.md) computes it without building the polygons.

## Shapes That Enclose

Two shapes summarize the extent of a set of positions:
- the **envelope**, the bounding box as a polygon, aligned on longitude and latitude
  ([st_envelope](../super-sql/functions/st_bbox.md#st_envelope));
- the **convex hull**, the smallest convex polygon that holds every position, like a rubber band stretched around
  them ([st_convexhull](../super-sql/functions/st_hulls.md#st_convexhull)).

On five positions, the envelope keeps four corners where no position lies; the hull keeps only the positions on the
outside:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-hull.spq -s -c "(
  const pts = {type:'MultiPoint', coordinates:[[0.,0.],[4.,0.],[1.,1.],[2.,3.],[0.,2.]]}
  values {envelope:geo_untyped(st_envelope(pts)).coordinates, hull:geo_untyped(st_convexhull(pts)).coordinates} )"
```
```mdtest-output
{envelope:[[[0.,0.],[0.,3.],[4.,3.],[4.,0.],[0.,0.]]],hull:[[[0.,0.],[4.,0.],[2.,3.],[0.,2.],[0.,0.]]]}
```

A convex hull also covers the empty bays between positions; a *concave hull*
([geo_concavehull](../super-sql/multi-step/geo_concavehull.md)) follows them more closely.

See also: [Hulls and Enclosing Shapes](../super-sql/functions/st_hulls.md),
[Building Polygons](../super-sql/multi-step/geo_build.md), [st_centroid](../super-sql/functions/st_centroid.md).

Next: [Data Quality](quality.md).
