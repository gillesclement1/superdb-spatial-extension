# Prédicats DE-9IM {#de-9im-predicates}

*Fonctions*

Les prédicats spatiaux d'une paire de polygones, à partir de sa matrice DE-9IM

## Synopsis {#synopsis}

```
spatial.im_intersects(im string) -> bool    spatial.im_disjoint(im string) -> bool
spatial.im_touches(im string) -> bool       spatial.im_overlaps(im string) -> bool
spatial.im_equals(im string) -> bool        spatial.im_within(im string) -> bool
spatial.im_contains(im string) -> bool      spatial.im_covers(im string) -> bool
spatial.im_coveredby(im string) -> bool     spatial.im_containsproperly(im string) -> bool
```

Bibliothèque : `geo-de9im.spq`. Équivalents PostGIS : `ST_Intersects`, `ST_Disjoint`, `ST_Touches`, `ST_Overlaps`,
`ST_Equals`, `ST_Within`, `ST_Contains`, `ST_Covers`, `ST_CoveredBy`, `ST_ContainsProperly`, chacun lu à partir de
`ST_Relate(a, b)`.

## Description {#description}

`im` désigne la matrice DE-9IM, à neuf caractères, d'une paire de polygones, telle que la renvoient les opérateurs
[spatial.de9im_staged et spatial.de9im](../operators/geo_de9im.md) dans `{a, b, im}` (et `ST_Relate(a, b)` dans PostGIS).
Chaque fonction compare la matrice au motif d'un prédicat, avec la sémantique de PostGIS pour deux polygones. Ce sont
de simples tests sur des chaînes : ils s'emploient partout où une expression est permise, dans un `where` comme dans
un `SELECT`.

## Exemples {#examples}

---

Soit deux carrés qui partagent une arête, puis un carré situé à l'intérieur d'un autre :

```mdtest-command dir=lib
super -s -c "import spatial
  values {pair:'side by side', im:'FF2F11212'}, {pair:'inside', im:'2FF1FF212'}
  | values {pair, touches:spatial.im_touches(im), within:spatial.im_within(im), intersects:spatial.im_intersects(im)}"
```
```mdtest-output
{pair:"side by side",touches:true,within:false,intersects:true}
{pair:"inside",touches:false,within:true,intersects:true}
```

## Usages courants {#common-uses}

*Performances à grande échelle : [Jointures et relations](../../benchmarks.md#joins-and-relations) dans les Bancs
d'essai.*

![Carte de la basse vallée du Richelieu, de Chambly à Sorel-Tracy : les 18 municipalités que la rivière chevauche sont ombrées, de Chambly et Carignan à Saint-Joseph-de-Sorel ; chaque paire a la matrice 212101212, aucune ne touche simplement la rivière](../../images/maps/municipalities-de9im-richelieu.svg)

<small>Limites : Découpages administratifs (SDA), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25.</small><br>
<small>Hydrographie : Géobase du réseau hydrographique du Québec (GRHQ), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25.</small>

Quelles municipalités le Richelieu touche-t-il ou traverse-t-il, de Chambly au Saint-Laurent ? La rivière se compose de
trois plans d'eau de la GRHQ, et les municipalités proviennent du SDA. [spatial.de9im](../operators/geo_de9im.md) calcule la
matrice de chaque paire dont les rectangles englobants se rencontrent, et les fonctions de cette page en déduisent la
relation. Les 18 municipalités riveraines chevauchent toutes la rivière (`212101212`) : leurs limites passent dans la
rivière, et non le long de ses rives, si bien que chacune contient une partie de ses eaux. Aucune ne fait que la toucher
(`spatial.im_touches`). Ce constat tient au modèle autant qu'au territoire étudié : pour se toucher, deux frontières doivent
partager exactement une ligne, ce qui arrive rarement à une limite et à une rive tracées par deux sources différentes.
La requête qui produit la carte, sur les extraits de `data/`, est la suivante :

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

Chaque municipalité ne compte qu'une fois, selon la relation la plus forte de ses paires : Saint-Mathias-sur-Richelieu,
par exemple, chevauche un plan d'eau et reste disjointe d'un autre dont le rectangle englobant rencontre le sien. Le
script [`scripts/maps/de9im-richelieu.sh`](../../scripts/maps/de9im-richelieu.sh) produit la carte
(`sh doc/book-spatial/src/scripts/maps/de9im-richelieu.sh data map.svg` à la racine du dépôt), à partir des extraits que
[`scripts/maps/fetch-patterns.sh`](../../scripts/maps/fetch-patterns.sh) écrit dans `data/`.

Les matrices ci-dessous proviennent de [spatial.de9im_staged](../operators/geo_de9im.md#common-uses), pour des aires
protégées et des MRC au nord de Québec. La dernière, celle de deux aires éloignées l'une de l'autre, correspond aux
paires que l'opérateur ne produit pas.

---

**Déterminer la relation de chaque paire**, d'après le premier prédicat vérifié :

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

**Tous les prédicats à la fois**, pour déterminer lesquels sont vrais pour chaque paire (`intersects` est vrai pour
toutes, sauf la dernière) :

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

**La MRC contient-elle l'aire au sens strict, ou l'aire atteint-elle sa limite ?** On calcule `contains` et `covers`
du point de vue de la MRC (la paire est inversée, car `spatial.im_contains` lit la matrice de a par rapport à b), puis
`containsproperly`, qui devient faux dès que les frontières se rencontrent :

```mdtest-command dir=lib
super -s -c "import spatial
  values {pair:'La Côte-de-Beaupré / Mont-Sainte-Anne', im:'212FF1FF2'}, {pair:'La Jacques-Cartier / an area along its limit', im:'212F01FF2'}
  | values {pair, contains:spatial.im_contains(im), covers:spatial.im_covers(im), properly:spatial.im_containsproperly(im)}"
```
```mdtest-output
{pair:"La Côte-de-Beaupré / Mont-Sainte-Anne",contains:true,covers:true,properly:true}
{pair:"La Jacques-Cartier / an area along its limit",contains:true,covers:true,properly:false}
```

Un parc tracé jusqu'à la limite de sa MRC y est contenu, mais pas au sens strict.

## Voir aussi {#see-also}

- [spatial.de9im_staged, spatial.de9im](../operators/geo_de9im.md), [st_predicates](st_predicates.md)
