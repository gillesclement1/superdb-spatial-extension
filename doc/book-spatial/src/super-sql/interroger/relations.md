# Locating and Relating

Which polygon holds a point, and how two polygons meet.  The operators work on whole layers prepared once
([Preparing Layers](../preparer/index-spatial.md)); the functions test one geometry at a time.

| Entry | Kind | What it answers |
|---|---|---|
| [geo_locate](../operators/geo_locate.md) | operator | the polygons of a layer that hold each point |
| [geo_relate](../operators/geo_relate.md) | operator | whether polygon pairs of two layers meet, and whether one lies within the other |
| [geo_de9im_staged](../operators/geo_de9im.md) | operator | the DE-9IM matrix of polygon pairs, and the predicates derived from it |
| [Predicates](../functions/st_predicates.md) | functions | point × point and point × polygon relations |
| [DE-9IM Predicates](../functions/geo9_predicates.md) | functions | the predicates of a pair of polygons, from its DE-9IM matrix |
