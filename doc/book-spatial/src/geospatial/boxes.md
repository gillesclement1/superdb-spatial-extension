# Boxes, Indexes and Spatial Joins

**The problem.**  A layer of 300 000 addresses and a layer of 1 100 municipalities: which municipality holds each
address?  Tested pair by pair, that is 330 million point-in-polygon tests, each of which walks the edges of a
polygon.  A data engineer knows the answer to this kind of problem in ordinary data: an index, and a join on keys.
Spatial data needs the same two things, with one difference.

## A Join on a Relation, Not on a Key

| | Key join | Spatial join |
|---|---|---|
| What links two rows | a common value, an id | a position: the two shapes relate in space |
| The condition | equality: `a.code = b.code` | a relation: inclusion, intersection, distance below a threshold |
| What makes it fast | a hash table, or an index on the key | a coarse test on boxes first, the exact test on the survivors |
| A row with no partner | its key is missing in the other table | its shape meets no shape of the other layer |

The spatial join is the ordinary join with another kind of condition: "the address lies in the municipality"
instead of "the address has the municipality's code".  The query still says *what* to relate; the work lies in
not testing every pair.

## Filter by Box, Then Refine

The *bounding box* of a shape is the smallest rectangle, in longitude and latitude, that holds it: four numbers,
`xmin`, `ymin`, `xmax`, `ymax`.  Testing whether a point lies in a box takes four comparisons; testing whether it
lies in a polygon takes a walk along all its edges.  Hence the two steps of every spatial query that is fast:
1. **filter**: compare the boxes, and reject every pair whose boxes do not meet;
2. **refine**: run the exact test on the pairs that remain, the *candidates*.

A box that meets is a candidate, not an answer.  A U-shaped town and three points: the point in the notch of the U
is in the box, and the exact test rejects it; the point east of the town is rejected by the box alone, and the
exact test never runs for it:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "(
  const town = {type:'Polygon', coordinates:[[[-71.30,46.80],[-71.27,46.80],[-71.27,46.83],[-71.28,46.83],
               [-71.28,46.81],[-71.29,46.81],[-71.29,46.83],[-71.30,46.83],[-71.30,46.80]]]}
  const box = geo_bbox(town)
  values {name:'in the left arm', lon:-71.295, lat:46.825}, {name:'in the notch', lon:-71.285, lat:46.825},
         {name:'east of the town', lon:-71.25, lat:46.82}
  | values {name, lon, lat, in_box:lon >= box.xmin and lon <= box.xmax and lat >= box.ymin and lat <= box.ymax}
  | values {name, in_box, in_town:in_box ? st_intersects(town, st_point(lon, lat)) : false} )"
```
```mdtest-output
{name:"in the left arm",in_box:true,in_town:true}
{name:"in the notch",in_box:true,in_town:false}
{name:"east of the town",in_box:false,in_town:false}
```

The conditional `? :` matters: SuperDB evaluates `and` on whole vectors of rows, both sides on every row, while a
conditional runs each branch only on the rows that take it (see
[Joining on a Spatial Predicate](../joins.md#first-improvement-the-boxes-in-the-condition)).

On real data, the box rejects most of the work.  Around Sherbrooke, the municipalities that meet a disc of 15 km:

![Map of the municipalities of Estrie around Sherbrooke and a disc of 15 km: 101 municipalities whose box misses the box of the disc are rejected by four comparisons; 18 boxes meet it; of those, 4 municipalities do not meet the disc, and 14 do](../images/maps/bbox-filter-estrie.svg)

<small>Data: Découpages administratifs (SDA), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25. Modified: geometry, code and name only; generalised by the server.</small>

What to look at: of 119 municipalities, 101 are settled by four comparisons each; the exact test runs on 18, and 4
of those are false candidates, boxes that meet while the shapes do not.

## From Boxes to an Index

In a database such as PostGIS, the boxes go into a *spatial index*, a tree of boxes kept beside the table, and the
query planner walks it before it reads a row.  SuperDB has no such structure and no planner for a spatial
condition.  The extension keeps the two steps and expresses them in what SuperDB runs well:
- **the box as data**: a geometry can carry its box, and the predicates read it
  ([Spatial Indexing the ADM Way](../spatial-indexing.md));
- **the index as tables**: for two layers, a preparation step writes the boxes, with keys on a grid, and the
  edges of the polygons into ordinary tables of a SuperDB database, the *prepared datasets*; the spatial join then
  becomes joins on equal keys, which SuperDB runs as hash joins
  ([Joining on a Spatial Predicate](../joins.md#the-superdb-way-an-index-made-of-tables-a-join-on-equal-keys)).

The relation stays logical: "the address lies in the municipality".  Its implementation is boxes, keys and tables,
and the result is a set of key pairs, `{pid, fid}`, joined back to the attributes as in any data model.

| How many | Write |
|---|---|
| a few points, a few polygons | a scalar predicate in `where` or in `ON`, the box test first as a conditional |
| one layer against a fixed box | a filter on the stored box, on a layer sorted by a spatial key |
| two layers | prepare, then locate or relate: [geo_locate](../super-sql/operators/geo_locate.md) for points, [geo_relate](../super-sql/operators/geo_relate.md) or [geo_de9im_staged](../super-sql/operators/geo_de9im.md) for polygons |

See also: [Filter by Box, Then Refine](../super-sql/functions/st_bbox.md#filter-by-box-then-refine),
[st_expand](../super-sql/functions/st_bbox.md#st_expand) for a box around a point at a given distance.

Next: [Building Geometries](building.md).
