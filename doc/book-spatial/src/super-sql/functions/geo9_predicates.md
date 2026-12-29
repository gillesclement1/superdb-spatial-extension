# DE-9IM Predicates

*Functions*

the spatial predicates of a pair of polygons, from its DE-9IM matrix

## Synopsis

```
spatial.im_intersects(im string) -> bool    spatial.im_disjoint(im string) -> bool
spatial.im_touches(im string) -> bool       spatial.im_overlaps(im string) -> bool
spatial.im_equals(im string) -> bool        spatial.im_within(im string) -> bool
spatial.im_contains(im string) -> bool      spatial.im_covers(im string) -> bool
spatial.im_coveredby(im string) -> bool     spatial.im_containsproperly(im string) -> bool
```

Library: `geo-de9im.spq`.  PostGIS equivalents: `ST_Intersects`, `ST_Disjoint`, `ST_Touches`, `ST_Overlaps`,
`ST_Equals`, `ST_Within`, `ST_Contains`, `ST_Covers`, `ST_CoveredBy`, `ST_ContainsProperly`, each read from
`ST_Relate(a, b)`.

## Description

`im` is the nine-character DE-9IM matrix of a pair of polygons, as the operators
[spatial.de9im_staged and spatial.de9im](../operators/geo_de9im.md) return it in `{a, b, im}` (and as PostGIS
`ST_Relate(a, b)` returns it).  Each function tests the pattern of one predicate, with the semantics of PostGIS
for two polygons; they are pure string tests, so they fit anywhere an expression does, a `where` or a `SELECT`.

## Examples

---

Two squares that share an edge, then one square inside another:

```mdtest-command dir=lib
super -s -c "import spatial
  values {pair:'side by side', im:'FF2F11212'}, {pair:'inside', im:'2FF1FF212'}
  | values {pair, touches:spatial.im_touches(im), within:spatial.im_within(im), intersects:spatial.im_intersects(im)}"
```
```mdtest-output
{pair:"side by side",touches:true,within:false,intersects:true}
{pair:"inside",touches:false,within:true,intersects:true}
```

## Common uses

*Speed at scale: [Joins and relations](../../benchmarks.md#joins-and-relations) in Benchmarks.*

![Map of the lower Richelieu valley, from Chambly to Sorel-Tracy: the 18 municipalities that the river overlaps are shaded, from Chambly and Carignan to Saint-Joseph-de-Sorel; every pair has the matrix 212101212, none merely touches the river](../../images/maps/municipalities-de9im-richelieu.svg)

<small>Boundaries: Découpages administratifs (SDA), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25.</small><br>
<small>Hydrography: Géobase du réseau hydrographique du Québec (GRHQ), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25.</small>

Which municipalities does the Richelieu touch or run through, from Chambly to the St. Lawrence?  The river is three
water bodies of the GRHQ, the municipalities those of the SDA; [spatial.de9im](../operators/geo_de9im.md) gives the
matrix of each pair whose boxes meet, and the functions of this page name it.  The 18 municipalities along the river
all overlap it (`212101212`): their limits run down the river, not along its banks, so each holds part of its water.
None merely touches it (`spatial.im_touches`), and that is a lesson of the model as much as of the place: a touch needs the
two boundaries to share a line exactly, and a limit and a shore drawn by two sources rarely do.  The query of the map,
on the extracts of `data/`:

```mdtest-command dir=lib
MP="values {fid, geometry:geometry.type == 'Polygon' ? {type:'MultiPolygon', coordinates:[geometry.coordinates]} : geometry}"
super -o ~/mun.bsup -c "$MP" ../../../../data/sda/richelieu.jsonl
super -o ~/riv.bsup -c "$MP" ../../../../data/grhq/richelieu.jsonl
super db init -q ~/rlake
for t in "eid geo_aedges" "key geo_acells" "key geo_bands" "fid geo_boxes" "a de9im_contacts" "fid mun" "fid riv"; do
  super db -attach ~/rlake create -q -orderby $t
done
super db -attach ~/rlake load -q -use mun ~/mun.bsup
super db -attach ~/rlake load -q -use riv ~/riv.bsup
for l in mun riv; do super db -attach ~/rlake -o /dev/null -c "import spatial from $l | values {layer:'$l', fid, geometry} | spatial.prepare_area"; done
super db -attach ~/rlake -o /dev/null -c "import spatial spatial.de9im_contacts 'mun', 'riv' | load de9im_contacts"
super db -attach ~/rlake -o ~/im.bsup -c "import spatial spatial.de9im 'mun', 'riv'"
super -s -c "aggregate pairs:=count() by im | sort -r pairs" ~/im.bsup
super -s -c "import spatial values {a, k:spatial.im_overlaps(im) ? 3 : spatial.im_touches(im) ? 2 : spatial.im_within(im) ? 1 : 0}
  | aggregate k:=max(k) by a
  | aggregate municipalities:=count() by relation:=k == 3 ? 'overlaps' : k == 2 ? 'touches' : k == 1 ? 'within' : 'disjoint'
  | sort relation" ~/im.bsup
```
```mdtest-output
{im:"212101212",pairs:23}
{im:"FF2FF1212",pairs:18}
{relation:"disjoint",municipalities:16}
{relation:"overlaps",municipalities:18}
```

A municipality counts once, by the strongest relation of its pairs (Saint-Mathias-sur-Richelieu overlaps one water body and is disjoint
from another whose box its box meets).  The map is drawn by
[`scripts/maps/de9im-richelieu.sh`](../../scripts/maps/de9im-richelieu.sh) (`sh
doc/book-spatial/src/scripts/maps/de9im-richelieu.sh data map.svg` at the root of the repository), from the extracts
that [`scripts/maps/fetch-patterns.sh`](../../scripts/maps/fetch-patterns.sh) writes to `data/`.

The matrices below are those that [spatial.de9im_staged](../operators/geo_de9im.md#common-uses) gives for protected
areas and MRC north of Québec City (the last one, for two areas far apart, is the matrix of pairs that it does not
output).

---

**Name the relation of each pair**, from the first predicate that holds:

```mdtest-command dir=lib
super -s -c "import spatial
  values {pair:'national park / La Jacques-Cartier', im:'212101212'}, {pair:'Mont-Sainte-Anne / La Côte-de-Beaupré', im:'2FF1FF212'}, {pair:'Plage-Jacques-Cartier / La Jacques-Cartier', im:'FF2F11212'}, {pair:'Montmorency falls / La Côte-de-Beaupré', im:'FF2FF1212'}
  | values {pair, relation:spatial.im_equals(im) ? 'equals' : spatial.im_within(im) ? 'within' : spatial.im_contains(im) ? 'contains' : spatial.im_overlaps(im) ? 'overlaps' : spatial.im_touches(im) ? 'touches' : 'disjoint'}"
```
```mdtest-output
{pair:"national park / La Jacques-Cartier",relation:"overlaps"}
{pair:"Mont-Sainte-Anne / La Côte-de-Beaupré",relation:"within"}
{pair:"Plage-Jacques-Cartier / La Jacques-Cartier",relation:"touches"}
{pair:"Montmorency falls / La Côte-de-Beaupré",relation:"disjoint"}
```

---

**Every predicate at once**, to see which hold for which pair (`intersects` is true for all but the last):

```mdtest-command dir=lib
super -s -c "import spatial
  values {pair:'national park / La Jacques-Cartier', im:'212101212'}, {pair:'Mont-Sainte-Anne / La Côte-de-Beaupré', im:'2FF1FF212'}, {pair:'Plage-Jacques-Cartier / La Jacques-Cartier', im:'FF2F11212'}, {pair:'Montmorency falls / La Côte-de-Beaupré', im:'FF2FF1212'}
  | values {im, i:spatial.im_intersects(im), d:spatial.im_disjoint(im), t:spatial.im_touches(im), o:spatial.im_overlaps(im), w:spatial.im_within(im), cb:spatial.im_coveredby(im)}"
```
```mdtest-output
{im:"212101212",i:true,d:false,t:false,o:true,w:false,cb:false}
{im:"2FF1FF212",i:true,d:false,t:false,o:false,w:true,cb:true}
{im:"FF2F11212",i:true,d:false,t:true,o:false,w:false,cb:false}
{im:"FF2FF1212",i:false,d:true,t:false,o:false,w:false,cb:false}
```

---

**Is the MRC containing the area properly, or does the area reach its limit?**  `contains` and `covers` of the MRC (the pair reversed: `spatial.im_contains` reads the matrix of a against b), and `containsproperly`, false as soon as the boundaries meet:

```mdtest-command dir=lib
super -s -c "import spatial
  values {pair:'La Côte-de-Beaupré / Mont-Sainte-Anne', im:'212FF1FF2'}, {pair:'La Jacques-Cartier / an area along its limit', im:'212F01FF2'}
  | values {pair, contains:spatial.im_contains(im), covers:spatial.im_covers(im), properly:spatial.im_containsproperly(im)}"
```
```mdtest-output
{pair:"La Côte-de-Beaupré / Mont-Sainte-Anne",contains:true,covers:true,properly:true}
{pair:"La Jacques-Cartier / an area along its limit",contains:true,covers:true,properly:false}
```

A park drawn up to the limit of its MRC is contained, not properly contained.

## See also

- [spatial.de9im_staged, spatial.de9im](../operators/geo_de9im.md), [st_predicates](st_predicates.md)
