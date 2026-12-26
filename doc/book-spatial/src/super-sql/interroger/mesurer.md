# Measuring

How large, how long and how far.  Measures are in metres and square metres on the WGS 84 ellipsoid unless a
page says otherwise.  Which function to use, in which system and unit, and when the answer can mislead: see
[Understanding Distances, Areas and Units](../../geospatial/units.md).

**Under `super db` only, on the branch `main`.**  [geo_intersection_area, geo_area_shares, geo_length_in](../operators/geo_intersection_area.md) (and geo_crossings) read tables of the database (geo_acells, geo_aedges, geo_across, geo_bands, geo_boxes), always
on its branch `main` (`from <table>@main`).  They run only under `super db`; under `super -c` the query stops
before it reads anything, and the first line of the error is

```
unknown argument "commit" in <file>.spq at line <n>, column <c>:
```

(the place of the first read of a table).  Before this rule, `super -c` read a file of the table's name in the
current directory instead, and reread it once per input row: wrong results ([Changes](../../changes.md)).

| Entry | Kind | What it answers |
|---|---|---|
| [geo_area](../operators/geo_area.md) | operator | the geodesic area of each polygon |
| [geo_intersection_area](../operators/geo_intersection_area.md) | operator | the area shared by polygons of two layers, the length of lines inside polygons |
| [geo_* distance](../operators/geo_measures.md) | operators | the distance from points of a layer to the polygons of another |
| [Measures](../functions/st_measures.md) | functions | areas, lengths and distances of one geometry or a pair |
| [Comparing Two Geometries](../functions/st_compare.md) | functions | how far apart two geometries are as shapes (Hausdorff, Fréchet), their farthest points |
| [Lines](../functions/st_lines.md) | functions | where a point falls along a line, and lines cut, noded, merged or subdivided |
| [Geodesy](../functions/geo_geodesy.md) | functions | geodesic distance between two points, edge areas |
| [Sphere Distance and Closest Point](../functions/st_closest.md) | functions | distances on the sphere, nearest points |
| [Azimuth and Projection](../functions/st_azimuth.md) | functions | directions and destinations |
| [Linear Referencing](../functions/st_linear_referencing.md) | functions | points and parts of a line by fraction of its length |
