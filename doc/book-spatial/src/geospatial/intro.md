# Geospatial for SuperDB Developers

A short path for developers who know SuperDB and SuperSQL but not the geospatial field.  Each page explains one
or two ideas, in a few paragraphs, with a map made from real data and a query that gives its numbers.  The
reference pages of the book assume these ideas; this path lays them out once.

## What Spatial Data Is

Some questions are about *where* things are:
- Which municipality contains this address?
- Which schools lie in a flood zone?
- How far is each school from the nearest park?

The usual tools of data work do not answer them.  A municipality is not a key that an address carries; it is an
area on the ground, and "contains" means that the address falls inside that area.  "How far" is not the
difference of two numbers either: it depends on the shape of the Earth.  To answer, the data must describe
positions and shapes, and the query must reason about them.

That is what spatial data is: ordinary records (a school, a road, a municipality) with one more field that says
where the thing is and what shape it has, its *geometry*.  Three shapes cover almost everything:
- a **point**, one position: a school, an address, a weather station;
- a **line**, a sequence of positions joined end to end: a road, a river;
- a **polygon**, an area enclosed by a line that closes on itself: a municipality, a park, a flood zone.

A position is a pair of numbers that places a point on the Earth; the first page explains which numbers.  The
rest follows from there.

## The Path

1. [Coordinates and Reference Systems](coordinates.md): a position is two angles, longitude then latitude;
   degrees are not metres; a flat map distorts the curved Earth, and a code names the system a coordinate is in.
2. [Measuring on a Curved Earth](measuring.md): measured on the curved Earth or on a flat map; why the straight
   line of a map is not the shortest path; how an area depends on where it is measured; the units of the results.
3. [Understanding Distances, Areas and Units](units.md): the summary, question by question: which function,
   which system, which unit, and when the answer can mislead.
4. [Geometries as ADM Values](adm-values.md): points, lines and polygons written as SuperDB values, whose type
   says their kind; what makes a polygon valid.
5. Relations: is a point in a polygon, do two polygons meet?  A page to come; until then, see
   [Where Are You?](../getting-started/where-are-you.md).
6. Boxes and indexes: filter by box, then refine.  A page to come; until then, see
   [Spatial Indexing the ADM Way](../spatial-indexing.md) and the map of
   [the bounding box functions](../super-sql/functions/st_bbox.md#filter-by-box-then-refine).

The assumptions that change a result when they are wrong (the order of the coordinates, the reference system,
the units, the validity of a polygon, which pairs of shapes a test takes) are set apart in boxes titled
**Key assumption**, so that they can be found again.

The words of the field are in the [Glossary](../glossary.md), with their PostGIS and ISO equivalents.  The maps
are drawn by SuperDB with the extension, from the extracts of `data/`; each map's script is under
[`scripts/maps/`](../scripts/maps/card.spq).
