# geo_prepare {#geo_prepare}

*Opérateur*

préparer une couche de polygones en tables : l'index spatial de l'extension

## Synopsis {#synopsis}

```
geo_prepare
geo_prepare_locate
geo_prepare_area
geo_prepare_lines
geo_prepare_valid
```
```
entrée: {layer: string, fid: int64, geometry: MultiPolygon}   (MultiLineString pour geo_prepare_lines)
sortie: aucune (lignes chargées dans des tables de la base de données courante)
```

Bibliothèque : `geo-rel.spq` (`geo_prepare`, `geo_prepare_locate`), `geo-area.spq` (`geo_prepare_area`,
`geo_prepare_lines`, qui demandent aussi `geo-types.spq`, `geo.spq` et `geo-rel.spq`), `geo-valid.spq` (`geo_prepare_valid`, voir
[geo_validate](geo_validate.md)).  Équivalent PostGIS : `CREATE INDEX … USING GIST (geom)`.

## Description {#description}

Employez ces opérateurs une fois par couche, avant tout opérateur qui met des couches en relation ([geo_locate](geo_locate.md),
[geo_relate](geo_relate.md), [geo_de9im_staged](geo_de9im.md), [geo_intersection_area](geo_intersection_area.md),
[geo_validate](geo_validate.md)) : chacun de ces opérateurs lit les tables, pas les géométries.

Les opérateurs entre couches ne lisent pas les géométries : ils lisent des tables, préparées une fois par couche, qui
contiennent chaque polygone déjà décomposé en ce dont les tests ont besoin.  Elles jouent le rôle d'un index spatial
dans PostGIS (voir [Les jeux de données préparés comme index spatial](../../postgis.md#prepared-datasets-as-a-spatial-index)).

Chaque opérateur de préparation lit des lignes `{layer, fid, geometry}` et charge ses tables.  Les tables sont communes
à toutes les couches (chaque ligne porte son champ `layer`) et doivent être créées d'avance avec `super db create`.
Les coordonnées sont arrondies à 1e-7 degré et enregistrées en `int64` ; elles doivent donc être des longitudes et des
latitudes : un polygone ou une ligne qui a une position dont la longitude n'est pas dans [-180, 180] ou dont la latitude
n'est pas dans [-90, 90] (des coordonnées projetées, en mètres) donne une erreur dans la sortie de l'opérateur,
`{message, on: {layer, fid}}`, et est écarté des tables.  Convertissez d'abord une couche projetée avec
[st_transform](../functions/st_transform.md).

L'entrée doit comporter :
- un MultiPolygon dans `geometry` (un MultiLineString pour `geo_prepare_lines`) : un Polygon échoue avec l'erreur
  « indexed entity is not indexable » ; [geo_to_multipolygon](../functions/geo_geometry.md) et
  [geo_polygons](geo_utilities.md) convertissent une couche ;
- un `fid` entier, unique dans la couche ;
- au plus 2^24 (16,7 millions) sommets par requête : les numéros d'arêtes valent `fid` × 2^24 plus le rang du sommet
  dans l'entrée de la requête.  Une couche plus grande se prépare par lots de `fid` (ci-dessous).

| Opérateur | Tables chargées | Employées par |
|---|---|---|
| `geo_prepare` | `geo_rings`, `geo_edges`, `geo_cells`, `geo_bands`, `geo_boxes` | [geo_relate](geo_relate.md), [geo_locate](geo_locate.md) |
| `geo_prepare_locate` | `geo_bands`, `geo_boxes` (plus légère) | [geo_locate](geo_locate.md) |
| `geo_prepare_area` | `geo_aedges`, `geo_acells`, `geo_bands`, `geo_boxes` | [geo_intersection_area](geo_intersection_area.md), [geo_de9im_staged](geo_de9im.md) |
| `geo_prepare_lines` | `geo_aedges` (avec la longueur géodésique `s12` de chaque arête), `geo_acells` | [geo_length_in](geo_intersection_area.md#geo_length_in) |
| `geo_prepare_valid` | `geo_vrings`, `geo_vedges`, `geo_vcells`, `geo_vbands`, `geo_vpairs` | [geo_validate](geo_validate.md) |

![Un polygone troué, dessiné trois fois : ses arêtes et le premier sommet de chaque anneau ; sa boîte englobante sur la grille où un point fait sa jointure ; ses bandes horizontales, avec la bande d'un point et les trois croisements à l'est qui le placent à l'intérieur](../../images/geo-prepare-tables.svg)

Les tables :
- `geo_rings {layer, fid, rid, x, y}` : le premier sommet de chaque anneau ;
- `geo_edges {layer, fid, eid, rid, x1, y1, x2, y2}` : chaque arête ;
- `geo_cells {key, layer, fid, eid, rid, x1, y1, x2, y2}` : chaque arête dans les cellules carrées (2^14 unités de 1e-7
  degré) qu'elle traverse, pour les jointures entre arêtes ;
- `geo_bands {key, layer, x1, y1, x2, y2}` : chaque arête dans des bandes horizontales à plusieurs niveaux, pour le test
  du nombre de croisements d'un point ;
- `geo_boxes {layer, fid, x0, y0, x1, y1}` : la boîte englobante de chaque polygone ;
- `geo_aedges`, `geo_acells` : les arêtes orientées avec l'intérieur à gauche, numérotées le long de l'anneau.

Une couche peut être préparée en plusieurs requêtes, chacune sur une plage de `fid`, pour borner la mémoire.  Rien n'est
tenu à jour automatiquement : quand les polygones d'une couche changent, supprimez ses lignes des tables (ou recréez-les)
et préparez-la de nouveau.

Différences avec PostGIS :
- l'index est un ensemble de tables ordinaires, construites par une requête et lues par des jointures sur des clés égales
  (cellules, bandes), et non un arbre que le planificateur choisit de lui-même ;
- il n'est pas mis à jour quand les données changent ;
- la géométrie est décomposée une fois (arêtes, cellules, bandes) : les tests suivants ne lisent aucune géométrie.

## Exemples {#examples}

---

Deux carrés adjacents, préparés comme couche `regions` :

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
super db -attach ~/lake -I geo-rel.spq -o /dev/null -c "from regions | values {layer:'regions', fid, geometry} | geo_prepare"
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

Chaque carré donne un anneau et quatre arêtes ; les coordonnées sont les degrés multipliés par 10^7.  Chaque arête de 0,1°
traverse environ 61 cellules de 2^14 unités (0,0016384°), d'où 62 lignes par arête dans `geo_cells` : la taille de cette
table croît avec la longueur des arêtes, pas seulement avec leur nombre.  Le rang compte les sommets de toute la requête :
les arêtes du fid 2 vont donc de 2 × 2^24 + 6 à 2 × 2^24 + 9.  Les numéros sont uniques, pas consécutifs par polygone.

---

La même couche préparée en deux lots de `fid`, une requête chacun (ici `geo_prepare_locate`, tout ce dont
[geo_locate](geo_locate.md) a besoin) :

```mdtest-command dir=lib
super db init -q ~/lake2
for t in "key geo_bands" "fid geo_boxes" "fid regions"; do super db -attach ~/lake2 create -q -orderby $t; done
super db -attach ~/lake2 load -q -use regions ~/regions.json
for r in "0 2" "2 3"; do
  set -- $r
  super db -attach ~/lake2 -I geo-rel.spq -o /dev/null -c "from regions | where fid >= $1 and fid < $2 | values {layer:'regions', fid, geometry} | geo_prepare_locate"
done
super db -attach ~/lake2 -s -c "from geo_boxes | sort fid"
```
```mdtest-output
{layer:"regions",fid:1,x0:-713000000,y0:468000000,x1:-712000000,y1:469000000}
{layer:"regions",fid:2,x0:-712000000,y0:468000000,x1:-711000000,y1:469000000}
```

Les boîtes sont celles que donne une seule requête, puisque chaque polygone est préparé en entier dans un seul lot.  Un `fid`
préparé deux fois a ses lignes en double dans les tables : geo_locate et les étapes de point dans un polygone des opérateurs
de superficie gardent chaque boîte et chaque bande une seule fois, mais tous les opérateurs ne sont pas conçus pour cela ;
les lots ne doivent donc pas se chevaucher.

## Voir aussi {#see-also}

- [CREATE INDEX … USING GIST](https://postgis.net/workshops/postgis-intro/indexing.html) de PostGIS
- [geo_locate](geo_locate.md), [geo_relate](geo_relate.md), [geo_intersection_area](geo_intersection_area.md),
  [geo_de9im_staged](geo_de9im.md), [geo_validate](geo_validate.md)
