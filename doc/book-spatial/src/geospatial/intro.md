# Geospatial for SuperDB Developers

A short path for developers who know SuperDB and SuperSQL but not the geospatial field.  Each page explains one
or two ideas, in a few paragraphs, with a map made from real data and a query that gives its numbers.  The
reference pages of the book assume these ideas; this path lays them out once.

1. [Coordinates and Reference Systems](coordinates.md): a position is two angles, longitude then latitude; degrees
   are not metres; an EPSG code names the system a coordinate is in.
2. [Measuring on a Curved Earth](measuring.md): planar or geodesic; why the straight line of a map is not the
   shortest path; how an area depends on where it is measured.
3. [Geometries as ADM Values](adm-values.md): a geometry is an ordinary SuperDB value whose type says its kind.
4. Relations: is a point in a polygon, do two polygons meet?  A page to come; until then, see
   [Where Are You?](../getting-started/where-are-you.md).
5. Boxes and indexes: filter by box, then refine.  A page to come; until then, see
   [Spatial Indexing the ADM Way](../spatial-indexing.md) and the map of
   [the bounding box functions](../super-sql/functions/st_bbox.md#filter-by-box-then-refine).

The words of the field are in the [Glossary](../glossary.md), with their PostGIS and ISO equivalents.  The maps
are drawn by SuperDB with the extension, from the extracts of `data/`; each map's script is under
[`scripts/maps/`](../scripts/maps/card.spq).
