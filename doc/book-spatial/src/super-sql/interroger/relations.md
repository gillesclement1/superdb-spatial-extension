# Locating and Relating

Which polygon holds a point, and how two polygons meet.  The operators work on whole layers prepared once
([Preparing Layers](../preparer/index-spatial.md)); the functions test one geometry at a time.

**Under `super db` only, on the branch `main`.**  [geo_locate](../operators/geo_locate.md), [geo_relate](../operators/geo_relate.md) (and geo_contacts), [geo_de9im and geo_de9im_staged](../operators/geo_de9im.md) read tables of the database (geo_cells, geo_bands, geo_boxes, geo_rings, geo_edges, geo_contacts, geo9_*), always
on its branch `main` (`from <table>@main`).  They run only under `super db`; under `super -c` the query stops
before it reads anything, and the first line of the error is

```
unknown argument "commit" in <file>.spq at line <n>, column <c>:
```

(the place of the first read of a table).  Before this rule, `super -c` read a file of the table's name in the
current directory instead, and reread it once per input row: wrong results ([Changes](../../changes.md)).

| Entry | Kind | What it answers |
|---|---|---|
| [geo_locate](../operators/geo_locate.md) | operator | the polygons of a layer that hold each point |
| [geo_relate](../operators/geo_relate.md) | operator | whether polygon pairs of two layers meet, and whether one lies within the other |
| [geo_de9im_staged](../operators/geo_de9im.md) | operator | the DE-9IM matrix of polygon pairs, and the predicates derived from it |
| [Predicates](../functions/st_predicates.md) | functions | point × point and point × polygon relations |
| [DE-9IM Predicates](../functions/geo9_predicates.md) | functions | the predicates of a pair of polygons, from its DE-9IM matrix |
