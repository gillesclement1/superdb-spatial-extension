# spatial.prepare {#spatialprepare}

*Opérateur*

Prépare une couche de polygones sous forme de tables, qui tiennent lieu d'index spatial pour l'extension

## Synopsis {#synopsis}

```
spatial.prepare
spatial.prepare_locate
spatial.prepare_area
spatial.prepare_lines
spatial.prepare_valid
```
```
entrée: {layer: string, fid: int64, geometry: MultiPolygon}   (MultiLineString pour spatial.prepare_lines)
sortie: aucune (lignes chargées dans des tables de la base de données courante)
```

Bibliothèque : `geo-rel.spq` (`spatial.prepare`, `spatial.prepare_locate`), `geo-area.spq` (`spatial.prepare_area`,
`spatial.prepare_lines`, qui exigent aussi `geo-types.spq`, `geo.spq` et `geo-rel.spq`), `geo-valid.spq`
(`spatial.prepare_valid`, voir [spatial.validate](geo_validate.md)). Équivalent PostGIS : `CREATE INDEX … USING GIST (geom)`.

## Description {#description}

Exécutez ces opérateurs une fois par couche, avant tout opérateur qui met des couches en relation
([spatial.locate](geo_locate.md), [spatial.relate](geo_relate.md), [spatial.de9im_staged](geo_de9im.md),
[spatial.intersection_area](geo_intersection_area.md), [spatial.validate](geo_validate.md)). Ces derniers lisent les
tables préparées, et non les géométries.

Préparées une fois pour chaque couche, ces tables contiennent chaque polygone déjà décomposé en éléments exploités par
les tests spatiaux.
Elles jouent le rôle de l'index spatial de PostGIS (voir
[Les jeux de données préparés comme index spatial](../../postgis.md#prepared-datasets-as-a-spatial-index)).

Chaque opérateur de préparation lit des lignes `{layer, fid, geometry}` et charge ses tables. Toutes les couches
partagent les mêmes tables (chaque ligne porte son champ `layer`), qu'il faut créer au préalable avec `super db create`.
Les opérateurs arrondissent les coordonnées à 1e-7 degré et les enregistrent en `int64` : il doit donc s'agir de
longitudes et de latitudes. Un polygone ou une ligne dont une position a une longitude hors de [-180, 180] ou une
latitude hors de [-90, 90] (des coordonnées projetées, en mètres, par exemple) produit une erreur dans la sortie de
l'opérateur, `{message, on: {layer, fid}}`, et n'est pas chargé dans les tables. Convertissez d'abord une couche
projetée avec [spatial.transform](../functions/st_transform.md).

L'entrée doit comporter :
- un MultiPolygon dans `geometry` (un MultiLineString pour `spatial.prepare_lines`). Un Polygon provoque l'erreur
  « indexed entity is not indexable » ; [spatial.to_multipolygon](../functions/geo_geometry.md) et
  [spatial.polygons](geo_utilities.md) convertissent une couche ;
- un `fid` entier, unique dans la couche ;
- au plus 2^24 (16,7 millions) sommets par requête, car le numéro d'une arête vaut `fid` × 2^24 plus le rang du
  sommet dans l'entrée de la requête. Préparez une couche plus grande par lots de `fid` (voir plus bas).

| Opérateur | Tables chargées | Employées par |
|---|---|---|
| `spatial.prepare` | `geo_rings`, `geo_edges`, `geo_cells`, `geo_bands`, `geo_boxes` | [spatial.relate](geo_relate.md), [spatial.locate](geo_locate.md) |
| `spatial.prepare_locate` | `geo_bands`, `geo_boxes` (plus légère) | [spatial.locate](geo_locate.md) |
| `spatial.prepare_area` | `geo_aedges`, `geo_acells`, `geo_bands`, `geo_boxes` | [spatial.intersection_area](geo_intersection_area.md), [spatial.de9im_staged](geo_de9im.md) |
| `spatial.prepare_lines` | `geo_aedges` (avec la longueur géodésique `s12` de chaque arête), `geo_acells` | [spatial.length_in](geo_intersection_area.md#geo_length_in) |
| `spatial.prepare_valid` | `geo_vrings`, `geo_vedges`, `geo_vcells`, `geo_vbands`, `geo_vpairs` | [spatial.validate](geo_validate.md) |

![Un polygone troué, dessiné trois fois : ses arêtes et le premier sommet de chaque anneau ; son rectangle englobant sur la grille où un point fait sa jointure ; ses bandes horizontales, avec la bande d'un point et les trois croisements à l'est qui le placent à l'intérieur](../../images/geo-prepare-tables.svg)

Les tables :
- `geo_rings {layer, fid, rid, x, y}` : le premier sommet de chaque anneau ;
- `geo_edges {layer, fid, eid, rid, x1, y1, x2, y2}` : chaque arête ;
- `geo_cells {key, layer, fid, eid, rid, x1, y1, x2, y2}` : chaque arête, répétée dans chacune des cellules carrées
  (2^14 unités de 1e-7 degré) qu'elle traverse, pour les jointures entre arêtes ;
- `geo_bands {key, layer, x1, y1, x2, y2}` : chaque arête, répartie dans des bandes horizontales à plusieurs
  niveaux, pour dénombrer les croisements à partir d'un point ;
- `geo_boxes {layer, fid, x0, y0, x1, y1}` : le rectangle englobant de chaque polygone ;
- `geo_aedges`, `geo_acells` : les arêtes orientées, l'intérieur à leur gauche, numérotées le long de l'anneau.

Pour limiter l'utilisation de la mémoire, vous pouvez préparer une couche en plusieurs requêtes, chacune portant sur
une plage de `fid`. Les tables ne sont pas mises à jour automatiquement : lorsque les polygones d'une couche changent,
supprimez les lignes de cette couche des tables (ou recréez celles-ci), puis préparez-la de nouveau.

Différences avec PostGIS :
- l'index est un ensemble de tables ordinaires, construites par une requête et lues par des jointures sur des clés
  égales (cellules, bandes), et non une structure arborescente que le planificateur de requêtes sélectionne
  automatiquement ;
- il n'est pas mis à jour lorsque les données changent ;
- la géométrie est décomposée une seule fois (arêtes, cellules, bandes), si bien que les tests suivants ne lisent
  aucune géométrie.

## Exemples {#examples}

---

Préparons deux carrés adjacents comme couche `regions` :

```mdtest-input regions.json
{"fid":1,"name":"West","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]]}}
{"fid":2,"name":"East","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.2,46.8],[-71.1,46.8],[-71.1,46.9],[-71.2,46.9],[-71.2,46.8]]]]}}
```

```mdtest-command dir=lib
super db init -q ~/lake
for t in "fid geo_rings" "eid geo_edges" "key geo_cells" "key geo_bands" "fid geo_boxes" "fid regions"; do
  super db -attach ~/lake create -q -orderby $t
done
super db -attach ~/lake load -q -use regions ~/regions.json
super db -attach ~/lake -o /dev/null -c "import spatial from regions | values {layer:'regions', fid, geometry} | spatial.prepare"
for t in geo_rings geo_edges geo_cells geo_bands geo_boxes; do
  echo "$t $(super db -attach ~/lake -f line -c "from $t | aggregate count()")"
done
super db -attach ~/lake -s -c "from geo_edges | where fid == 1 | values {eid, x1, y1, x2, y2} | sort eid"
```
```mdtest-output
geo_rings 2
geo_edges 8
geo_cells 496
geo_bands 12
geo_boxes 2
{eid:16777217,x1:-713000000,y1:468000000,x2:-712000000,y2:468000000}
{eid:16777218,x1:-712000000,y1:468000000,x2:-712000000,y2:469000000}
{eid:16777219,x1:-712000000,y1:469000000,x2:-713000000,y2:469000000}
{eid:16777220,x1:-713000000,y1:469000000,x2:-713000000,y2:468000000}
```

Chaque carré produit un anneau et quatre arêtes ; les coordonnées valent les degrés multipliés par 10^7. Chaque arête de
0,1° traverse environ 61 cellules de 2^14 unités (0,0016384°), d'où 62 lignes par arête dans `geo_cells` : la taille de
cette table croît avec la longueur des arêtes, et non seulement avec leur nombre. Le rang est compté sur les sommets de
l'ensemble de la requête : les arêtes du fid 2 vont donc de 2 × 2^24 + 6 à 2 × 2^24 + 9. Les numéros sont uniques, mais
pas consécutifs d'un polygone à l'autre.

---

Préparons la même couche en deux lots de `fid`, une requête par lot. Nous employons ici `spatial.prepare_locate`, qui
fournit tout ce qu'exige [spatial.locate](geo_locate.md) :

```mdtest-command dir=lib
super db init -q ~/lake2
for t in "key geo_bands" "fid geo_boxes" "fid regions"; do super db -attach ~/lake2 create -q -orderby $t; done
super db -attach ~/lake2 load -q -use regions ~/regions.json
for r in "0 2" "2 3"; do
  set -- $r
  super db -attach ~/lake2 -o /dev/null -c "import spatial from regions | where fid >= $1 and fid < $2 | values {layer:'regions', fid, geometry} | spatial.prepare_locate"
done
super db -attach ~/lake2 -s -c "from geo_boxes | sort fid"
```
```mdtest-output
{layer:"regions",fid:1,x0:-713000000,y0:468000000,x1:-712000000,y1:469000000}
{layer:"regions",fid:2,x0:-712000000,y0:468000000,x1:-711000000,y1:469000000}
```

Les rectangles englobants sont identiques à ceux d'une requête unique, puisque chaque lot prépare ses polygones en
entier. Les lignes d'un `fid` préparé deux fois figurent en double dans les tables. spatial.locate et les étapes « point
dans un polygone » des opérateurs de superficie ne retiennent qu'une fois chaque rectangle englobant et chaque bande,
mais les autres opérateurs ne sont pas tous conçus pour ce cas : les lots ne doivent donc pas se chevaucher.

## Voir aussi {#see-also}

- [CREATE INDEX … USING GIST](https://postgis.net/workshops/postgis-intro/indexing.html) de PostGIS
- [spatial.locate](geo_locate.md), [spatial.relate](geo_relate.md), [spatial.intersection_area](geo_intersection_area.md),
  [spatial.de9im_staged](geo_de9im.md), [spatial.validate](geo_validate.md)
