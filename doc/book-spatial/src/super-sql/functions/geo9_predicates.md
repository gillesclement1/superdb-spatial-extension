# DE-9IM Predicates

*Functions*

the spatial predicates of a pair of polygons, from its DE-9IM matrix

## Synopsis

```
geo9_intersects(im string) -> bool    geo9_disjoint(im string) -> bool
geo9_touches(im string) -> bool       geo9_overlaps(im string) -> bool
geo9_equals(im string) -> bool        geo9_within(im string) -> bool
geo9_contains(im string) -> bool      geo9_covers(im string) -> bool
geo9_coveredby(im string) -> bool     geo9_containsproperly(im string) -> bool
```

Library: `geo-de9im.spq`.  PostGIS equivalents: `ST_Intersects`, `ST_Disjoint`, `ST_Touches`, `ST_Overlaps`,
`ST_Equals`, `ST_Within`, `ST_Contains`, `ST_Covers`, `ST_CoveredBy`, `ST_ContainsProperly`, each read from
`ST_Relate(a, b)`.

## Description

`im` is the nine-character DE-9IM matrix of a pair of polygons, as the operators
[geo_de9im_staged and geo_de9im](../operators/geo_de9im.md) return it in `{a, b, im}` (and as PostGIS
`ST_Relate(a, b)` returns it).  Each function tests the pattern of one predicate, with the semantics of PostGIS
for two polygons; they are pure string tests, so they fit anywhere an expression does, a `where` or a `SELECT`.

## Examples

---

Two squares that share an edge, then one square inside another:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-area.spq -I geo-de9im.spq -s -c "
  values {pair:'side by side', im:'FF2F11212'}, {pair:'inside', im:'2FF1FF212'}
  | values {pair, touches:geo9_touches(im), within:geo9_within(im), intersects:geo9_intersects(im)}"
```
```mdtest-output
{pair:"side by side",touches:true,within:false,intersects:true}
{pair:"inside",touches:false,within:true,intersects:true}
```

## See also

- [geo_de9im_staged, geo_de9im](../operators/geo_de9im.md), [st_predicates](st_predicates.md)
