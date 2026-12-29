# Measuring

How large, how long and how far.  Measures are in metres and square metres on the WGS 84 ellipsoid unless a
page says otherwise.  Which function to use, in which system and unit, and when the answer can mislead: see
[Understanding Distances, Areas and Units](../../geospatial/units.md).

**Under `super db` only.**  [spatial.intersection_area, spatial.area_shares, spatial.length_in](../operators/geo_intersection_area.md) (and spatial.crossings) read tables of the database (geo_acells, geo_aedges, geo_across, geo_bands, geo_boxes): they run under
`super db`, and under `super -c` the query stops with an error (see
[Queries on Files, Queries on a Database](../queries.md#queries-on-files-queries-on-a-database)).

In longitude and latitude, the unit of each answer (on projected coordinates, the units of the projection, in the
plane):

| Entry | Kind | What it answers | Unit |
|---|---|---|---|
| [spatial.areas](../operators/geo_area.md) | operator | the geodesic area of each polygon | m², ellipsoid |
| [spatial.intersection_area](../operators/geo_intersection_area.md) | operator | the area shared by polygons of two layers, the length of lines inside polygons | m², m, ellipsoid; longitude and latitude only |
| [geo_* distance](../operators/geo_measures.md) | operators | the distance from points of a layer to the polygons of another | m, ellipsoid |
| [Measures](../functions/st_measures.md) | functions | areas, lengths and distances of one geometry or a pair | m², m, ellipsoid |
| [Comparing Two Geometries](../functions/st_compare.md) | functions | how far apart two geometries are as shapes (Hausdorff, Fréchet), their farthest points | **degrees**, planar: project first for metres |
| [Lines](../functions/st_lines.md) | functions | where a point falls along a line, and lines cut, noded, merged or subdivided | fractions; m, ellipsoid |
| [Geodesy](../functions/geo_geodesy.md) | functions | geodesic distance between two points, edge areas | m, m², ellipsoid |
| [Sphere Distance and Closest Point](../functions/st_closest.md) | functions | distances on the sphere, nearest points | m, sphere |
| [Azimuth and Projection](../functions/st_azimuth.md) | functions | directions and destinations | radians clockwise from north; m |
| [Linear Referencing](../functions/st_linear_referencing.md) | functions | points and parts of a line by fraction of its length | fractions of the geodesic length |
