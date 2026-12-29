# Relations

**The problem.**  Which municipality contains this address?  Which schools lie in a flood zone?  Which
municipalities share a border?  Each question asks how two shapes relate.  In ordinary data, two rows relate
through a value they share, a key; here they relate through where they are, and the answer is a test on their
shapes.  This page builds that test up one idea at a time; the next page shows how it becomes a join.

## Inside, on the Boundary, Outside

A polygon divides the plane into three parts:
- its **interior**, the area inside;
- its **boundary**, the rings themselves: the outer ring, and the ring of each hole;
- its **exterior**, everything else, holes included.

A point is in exactly one of the three.  The municipality of Saint-Aimé has a hole, an enclave that belongs to
another municipality; a point there is outside Saint-Aimé, though it is surrounded by it:

![The municipality of Saint-Aimé, shaded, with its boundary drawn in a thick line: the outer ring and the ring of a small hole, an enclave. Three points: A inside, where spatial.contains and spatial.intersects are true; B on the outer ring, where spatial.contains is false and spatial.intersects true; C in the hole, where both are false](../images/maps/relations-saint-aime.svg)

<small>Data: Découpages administratifs (SDA), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25. Modified: generalised by the server.</small>

What to look at: B lies on the boundary, and the two tests disagree there.  The difference between them is
exactly the boundary.

## Tests That Answer True or False

A function that answers true or false about how two shapes relate is a *predicate*.  In plain words first:

| In plain words | Predicate | On the boundary |
|---|---|---|
| the point is inside the polygon, not on its boundary | `spatial.contains(polygon, point)`, or `spatial.within(point, polygon)` | false |
| the point is inside or on the boundary | `spatial.covers(polygon, point)`, or `spatial.coveredby(point, polygon)` | true |
| the two share at least one point | `spatial.intersects(a, b)` | true |
| the two share no point at all | `spatial.disjoint(a, b)`, the opposite of `spatial.intersects` | false |

These relations, which depend only on what touches what and not on distances, are called *topological
relationships*.  The same square with a hole, and four points:

```mdtest-command dir=lib
super -s -c "import spatial (
  const zone = {type:'Polygon', coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]],
                                             [[-71.27,46.83],[-71.23,46.83],[-71.23,46.87],[-71.27,46.87],[-71.27,46.83]]]}
  values {name:'A, inside', p:spatial.point(-71.29, 46.85)}, {name:'B, on the boundary', p:spatial.point(-71.2, 46.85)},
         {name:'C, in the hole', p:spatial.point(-71.25, 46.85)}, {name:'D, outside', p:spatial.point(-71.1, 46.85)}
  | values {name, contains:spatial.contains(zone, p), covers:spatial.covers(zone, p), intersects:spatial.intersects(zone, p),
            disjoint:spatial.disjoint(zone, p)} )"
```
```mdtest-output
{name:"A, inside",contains:true,covers:true,intersects:true,disjoint:false}
{name:"B, on the boundary",contains:false,covers:true,intersects:true,disjoint:false}
{name:"C, in the hole",contains:false,covers:false,intersects:false,disjoint:true}
{name:"D, outside",contains:false,covers:false,intersects:false,disjoint:true}
```

Which one to use depends on the question: a school on the very edge of a flood zone is *covered* by the zone but
not *contained* in it.  For most questions about places, `spatial.intersects` (or `spatial.covers`) is the safer choice,
because a point on a shared boundary is then found in both polygons rather than in neither.

These scalar predicates take a point and a point, or a point and a polygon (see
[Which Pairs the Predicates Take](../getting-started/where-are-you.md#which-pairs-the-predicates-take)).  They
draw each edge straight in longitude and latitude, and they are exact on a grid of about 1 cm (see
[Precision](../super-sql/types.md#precision)).

## Two Polygons

Two polygons can relate in more ways than a point and a polygon: they can *overlap* (share some area, each with
area of its own), one can lie *within* the other, or they can *touch* (meet along their boundaries only, like two
neighbouring municipalities).  Comparing two whole layers of polygons is the work of the operators on streams of
rows: [spatial.relate](../super-sql/operators/geo_relate.md) answers "do they meet, and is one within the other?", and
[spatial.de9im_staged](../super-sql/operators/geo_de9im.md) gives every relation, through the matrix below.  Both read
prepared datasets in a SuperDB database (see [Boxes, Indexes and Spatial Joins](boxes.md)).

Saint-Denis-sur-Richelieu against the shapes around it: a rectangle drawn inside it, one drawn across its limit, the
river, and its neighbours.

![Saint-Denis-sur-Richelieu, shaded, against the shapes around it, each with the DE-9IM matrix of the pair: rectangle A, inside it, 2FF1FF212, within; rectangle B, across its limit, 212101212, overlaps; the river, 212101212, overlaps; two neighbours, FF2F11212, touch; four neighbours overlap it by slivers of 4 to 7411 m²; two municipalities whose boxes meet are disjoint](../images/maps/relations-richelieu.svg)

<small>Data: Découpages administratifs (SDA) and Géobase du réseau hydrographique du Québec (GRHQ), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25. Modified: geometry, code and name only; generalised by the server. Rectangles drawn for the figure.</small>

What to look at: only two of the six neighbours *touch* Saint-Denis.  The four others *overlap* it, by slivers of a
few square metres to under a hectare: their shared limits no longer match exactly once generalised.  The predicate
is exact; it answers about the drawing, not the ground (see [Data Quality](quality.md)).  To ask "are they
neighbours?" on such data, accept a small shared area as well
(measured with [spatial.intersection_area](../super-sql/operators/geo_intersection_area.md)), rather than `touches` alone.

## The DE-9IM Matrix, Step by Step

`spatial.contains` and `spatial.intersects` are enough for most work, and they can be used without what follows.  For two
polygons, every relation can be read from one small table.

1. Each shape has its three parts: interior, boundary, exterior.
2. Take one part of the first shape and one part of the second, and ask what they share.
3. The answer is described by its dimension: `F` if they share nothing, `0` if they share points, `1` if they
   share a line, `2` if they share an area.
4. Three parts against three parts give nine answers.
5. Written in a fixed order (the interior of the first against the interior, boundary and exterior of the second,
   then its boundary, then its exterior), they make a string of nine characters: the *DE-9IM matrix*
   (Dimensionally Extended 9-Intersection Model).
6. Each predicate is a pattern on that string.  *Touches*, for two polygons, means that the interiors share
   nothing (`F` first) while the boundaries meet.

Two neighbouring municipalities give `FF2F11212`: the interiors share nothing, the boundaries share a line (`1`).
Two overlapping squares give `212101212`: the interiors share an area (`2`).  The `geo9_*` functions read the
patterns:

```mdtest-command dir=lib
super -s -c "import spatial
  values {matrix:'FF2F11212', touches:spatial.im_touches('FF2F11212'), overlaps:spatial.im_overlaps('FF2F11212'), intersects:spatial.im_intersects('FF2F11212')},
         {matrix:'212101212', touches:spatial.im_touches('212101212'), overlaps:spatial.im_overlaps('212101212'), intersects:spatial.im_intersects('212101212')}"
```
```mdtest-output
{matrix:"FF2F11212",touches:true,overlaps:false,intersects:true}
{matrix:"212101212",touches:false,overlaps:true,intersects:true}
```

The matrix of two overlapping squares, row by row:

![Two overlapping squares a and b, and their DE-9IM matrix 212101212: rows for the interior, boundary and exterior of a, columns for those of b](../images/de9im.svg)

The municipalities that the Richelieu overlaps are mapped on the page of the
[DE-9IM predicates](../super-sql/functions/geo9_predicates.md).

See also: [st_* predicates](../super-sql/functions/st_predicates.md), [spatial.locate](../super-sql/operators/geo_locate.md) for a layer of points against a layer of
polygons, [Locating and Relating](../super-sql/interroger/relations.md).

Next: [Boxes, Indexes and Spatial Joins](boxes.md).
