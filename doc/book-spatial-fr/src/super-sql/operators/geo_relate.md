# geo_relate {#geo_relate}

*Opérateur*

si les paires de polygones de deux couches s'intersectent, et si l'un est dans l'autre

## Synopsis {#synopsis}

```
geo_contacts <la>, <lb>
geo_relate <la>, <lb>
```
```
geo_contacts  sortie: {la: string, lb: string, a: int64, b: int64, x: bool, t: bool}   (à charger dans geo_contacts)
geo_relate    entrée: {a: int64, b: int64}
              sortie: {a: int64, b: int64, intersects: bool, within: bool | null}
```

Bibliothèque : `geo-rel.spq`.  Équivalents dans PostGIS : `ST_Intersects(a, b)`, `ST_Within(a, b)` (c'est-à-dire
`ST_Contains(b, a)`), pour deux polygones.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | aucune : `intersects` et `within` sont des bool |
| Hypothèse sur les coordonnées | longitude et latitude, arrondies à 1e-7 degré ; arêtes droites en longitude et latitude.  Transformez d'abord une couche projetée avec [st_transform](../functions/st_transform.md) |
| Cas limites | un anneau situé entièrement sur la frontière de l'autre polygone : `within` est null |
| Limites | polygones seulement, qui devraient être valides ; pas une matrice DE-9IM (pour touche, chevauche et la matrice, [geo_de9im_staged](geo_de9im.md)) |
| Voir aussi | [Relations](../../geospatial/relations.md), [geo_locate](geo_locate.md) pour les points |

## Description {#description}

Les deux couches doivent d'abord être préparées avec [geo_prepare](geo_prepare.md) (les cinq tables).

`geo_contacts <la>, <lb>` trouve, une fois pour les deux couches, les paires de polygones dont les frontières se
rencontrent : `x` est vrai quand deux arêtes se croisent franchement, `t` quand elles se touchent (un sommet sur une
arête, ou des arêtes l'une le long de l'autre).  Ses lignes vont dans la table `geo_contacts`.

`geo_relate <la>, <lb>` transforme ensuite des paires `{a, b}` (`fid` a de la couche `<la>`, `fid` b de la couche
`<lb>`), d'habitude celles dont les boîtes se rencontrent, en `{a, b, intersects, within}` :
- `intersects` est vrai quand les polygones ont au moins un point en commun ;
- `within` est vrai quand a est à l'intérieur de b, contacts de frontière permis (`ST_Within(a, b)`).

Quand les frontières ne se croisent pas, la réponse vient de la localisation d'un sommet de chaque anneau dans l'autre
polygone.  Le seul cas qui reste indécis est celui d'un anneau situé entièrement sur la frontière de l'autre polygone :
`within` est alors null.  Malgré son nom, `geo_relate` ne rend pas une matrice DE-9IM, comme le fait `ST_Relate` de
PostGIS : utilisez [geo_de9im_staged](geo_de9im.md) pour la matrice complète et les autres prédicats.

Les paires peuvent être données par lots (les paires d'une plage de `fid` de `<la>`), une requête par lot, pour borner
la mémoire.

Différences avec PostGIS :
- le test est exact sur des coordonnées arrondies à 1e-7 degré (tests d'orientation en `int64`) ;
- polygones seulement, qui devraient être valides ; planaire en longitude et latitude, comme le type `geometry` de
  PostGIS (`geo_prepare` refuse un polygone en coordonnées projetées, voir [geo_prepare](geo_prepare.md)).

## Exemples {#examples}

---

Couche `regions` : deux carrés adjacents.  Couche `zones` : un rectangle à cheval sur les deux (1), un petit carré à
l'intérieur de West (2) et un carré éloigné (3).

```mdtest-input regions.json
{"fid":1,"name":"West","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]]}}
{"fid":2,"name":"East","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.2,46.8],[-71.1,46.8],[-71.1,46.9],[-71.2,46.9],[-71.2,46.8]]]]}}
```
```mdtest-input zones.json
{"fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.25,46.82],[-71.15,46.82],[-71.15,46.88],[-71.25,46.88],[-71.25,46.82]]]]}}
{"fid":2,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.28,46.82],[-71.26,46.82],[-71.26,46.84],[-71.28,46.84],[-71.28,46.82]]]]}}
{"fid":3,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.0,46.8],[-70.9,46.8],[-70.9,46.9],[-71.0,46.9],[-71.0,46.8]]]]}}
```

Préparez les deux couches, puis trouvez leurs contacts :

```mdtest-command dir=lib
super db init -q ~/lake
for t in "fid geo_rings" "eid geo_edges" "key geo_cells" "key geo_bands" "fid geo_boxes" "a geo_contacts" \
         "fid regions" "fid zones"; do
  super db -attach ~/lake create -q -orderby $t
done
super db -attach ~/lake load -q -use regions ~/regions.json
super db -attach ~/lake load -q -use zones ~/zones.json
for l in regions zones; do
  super db -attach ~/lake -I geo-rel.spq -o /dev/null -c "from $l | values {layer:'$l', fid, geometry} | geo_prepare"
done
super db -attach ~/lake -I geo-rel.spq -o /dev/null -c "geo_contacts 'zones', 'regions' | load geo_contacts"
super db -attach ~/lake -s -c "from geo_contacts | values {a, b, x, t} | sort a, b"
```
```mdtest-output
{a:1,b:1,x:true,t:false}
{a:1,b:2,x:true,t:false}
```

Seule la zone 1 a des contacts : ses côtés croisent le côté commun des deux carrés.  La zone 2, à l'intérieur de West
sans toucher sa frontière, et la zone 3, éloignée, n'en ont aucun ; `geo_relate` tranche ces paires d'après la
localisation d'un sommet de chaque anneau.

---

Syntaxe pipe : chaque paire dont les boîtes se rencontrent (tirée de la table `geo_boxes`), puis les prédicats.

```mdtest-command dir=lib
super db -attach ~/lake -I geo-rel.spq -s -c "
  from geo_boxes | where layer == 'zones'
  | join (from geo_boxes | where layer == 'regions') as {Z, M}
    on Z.x0 <= M.x1 and Z.x1 >= M.x0 and Z.y0 <= M.y1 and Z.y1 >= M.y0
  | values {a:Z.fid, b:M.fid}
  | geo_relate 'zones', 'regions'
  | sort a, b"
```
```mdtest-output
{a:1,b:1,intersects:true,within:false}
{a:1,b:2,intersects:true,within:false}
{a:2,b:1,intersects:true,within:true}
```

La zone 3 n'obtient aucune ligne : sa boîte ne rencontre aucune boîte de région ; la jointure des candidats l'écarte
donc avant `geo_relate`.  Une paire absente de l'entrée n'est pas déclarée disjointe (`intersects` faux) ; elle est
simplement absente.

---

SQL pour les paires candidates, puis l'opérateur, puis les noms : une requête SQL peut être suivie d'opérateurs de
pipeline.  Après un opérateur qui contient lui-même des jointures, écrivez la dernière jointure sous la forme
`fork (pass) (from regions) | join as {R, M}` : la forme `join (from regions) as {R, M}` y est refusée (« join requires
two upstream parallel query paths »).

```mdtest-command dir=lib
super db -attach ~/lake -I geo-rel.spq -s -c "
  SELECT z.fid AS a, m.fid AS b
  FROM geo_boxes AS z JOIN geo_boxes AS m
    ON z.x0 <= m.x1 AND z.x1 >= m.x0 AND z.y0 <= m.y1 AND z.y1 >= m.y0
  WHERE z.layer = 'zones' AND m.layer = 'regions'
  | geo_relate 'zones', 'regions'
  | where within
  | fork (pass) (from regions)
  | join as {R, M} on R.b = M.fid
  | values {zone:R.a, region:M.name}"
```
```mdtest-output
{zone:2,region:"West"}
```

## Usages courants {#common-uses}

*La vitesse à grande échelle : [Jointures et relations](../../benchmarks.md#joins-and-relations) dans les Bancs d'essai.*

Deux municipalités régionales de comté (MRC) au nord de Québec et cinq aires protégées ou récréatives, toutes dessinées
comme des rectangles grossiers : le parc national chevauche les deux MRC, le Mont-Sainte-Anne est à l'intérieur de
La Côte-de-Beaupré, Duchesnay croise la limite ouest de La Jacques-Cartier, la chute Montmorency est hors des deux, et
le parc de la Plage-Jacques-Cartier touche La Jacques-Cartier le long de sa limite sud.

```mdtest-input mrc.json
{"fid":10,"name":"La Jacques-Cartier","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.6,46.85],[-71.25,46.85],[-71.25,47.3],[-71.6,47.3],[-71.6,46.85]]]]}}
{"fid":11,"name":"La Côte-de-Beaupré","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.25,46.9],[-70.6,46.9],[-70.6,47.4],[-71.25,47.4],[-71.25,46.9]]]]}}
```
```mdtest-input aires.json
{"fid":1,"name":"Parc national de la Jacques-Cartier","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.55,47.05],[-71.1,47.05],[-71.1,47.25],[-71.55,47.25],[-71.55,47.05]]]]}}
{"fid":2,"name":"Mont-Sainte-Anne","geometry":{"type":"MultiPolygon","coordinates":[[[[-70.95,47.05],[-70.85,47.05],[-70.85,47.12],[-70.95,47.12],[-70.95,47.05]]]]}}
{"fid":3,"name":"Station touristique Duchesnay","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.68,46.86],[-71.58,46.86],[-71.58,46.89],[-71.68,46.89],[-71.68,46.86]]]]}}
{"fid":4,"name":"Parc de la Chute-Montmorency","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.16,46.88],[-71.14,46.88],[-71.14,46.895],[-71.16,46.895],[-71.16,46.88]]]]}}
{"fid":5,"name":"Parc de la Plage-Jacques-Cartier","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.45,46.82],[-71.4,46.82],[-71.4,46.85],[-71.45,46.85],[-71.45,46.82]]]]}}
```

Chargez et préparez les deux couches dans la base de données des exemples, puis trouvez leurs contacts :

```mdtest-command dir=lib
for t in "fid mrc" "fid aires"; do super db -attach ~/lake create -q -orderby $t; done
for l in mrc aires; do
  super db -attach ~/lake load -q -use $l ~/$l.json
  super db -attach ~/lake -I geo-rel.spq -o /dev/null -c "from $l | values {layer:'$l', fid, geometry} | geo_prepare"
done
super db -attach ~/lake -I geo-rel.spq -o /dev/null -c "geo_contacts 'aires', 'mrc' | load geo_contacts"
super db -attach ~/lake -s -c "from geo_contacts | where la == 'aires' | values {a, b, x, t} | sort a, b"
```
```mdtest-output
{a:1,b:10,x:true,t:false}
{a:1,b:11,x:true,t:false}
{a:3,b:10,x:true,t:false}
{a:5,b:10,x:false,t:true}
```

Le parc national et Duchesnay croisent les limites d'une MRC (`x`) ; le parc de la Plage-Jacques-Cartier n'en touche
qu'une (`t`).

---

**Dans quelle MRC se trouve chaque aire protégée, et quelles aires chevauchent une limite?**

```mdtest-command dir=lib
super db -attach ~/lake -I geo-rel.spq -s -c "
  from geo_boxes | where layer == 'aires'
  | join (from geo_boxes | where layer == 'mrc') as {A, M}
    on A.x0 <= M.x1 and A.x1 >= M.x0 and A.y0 <= M.y1 and A.y1 >= M.y0
  | values {a:A.fid, b:M.fid}
  | geo_relate 'aires', 'mrc'
  | where intersects
  | values {area:a, mrc:b, whole:within} | sort area, mrc"
```
```mdtest-output
{area:1,mrc:10,whole:false}
{area:1,mrc:11,whole:false}
{area:2,mrc:11,whole:true}
{area:3,mrc:10,whole:false}
{area:5,mrc:10,whole:false}
```

Le Mont-Sainte-Anne (2) est entièrement dans La Côte-de-Beaupré (11) ; le parc national (1) est dans les deux MRC, et
entièrement dans aucune ; Duchesnay (3) est en partie dans La Jacques-Cartier.  Le parc de la Plage-Jacques-Cartier (5)
la touche : `intersects` est vrai aussi pour une frontière commune, et `within` faux.  La chute Montmorency (4) ne
rencontre aucune MRC.

---

**Compter les aires protégées entièrement à l'intérieur de chaque MRC**, avec les noms :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-rel.spq -s -c "
  SELECT a.fid AS a, m.fid AS b
  FROM geo_boxes AS a JOIN geo_boxes AS m
    ON a.x0 <= m.x1 AND a.x1 >= m.x0 AND a.y0 <= m.y1 AND a.y1 >= m.y0
  WHERE a.layer = 'aires' AND m.layer = 'mrc'
  | geo_relate 'aires', 'mrc'
  | where within
  | fork (pass) (from mrc)
  | join as {R, M} on R.b = M.fid
  | aggregate areas:=count() by mrc:=M.name"
```
```mdtest-output
{mrc:"La Côte-de-Beaupré",areas:1}
```

## Voir aussi {#see-also}

- PostGIS [ST_Intersects](https://postgis.net/docs/ST_Intersects.html), [ST_Within](https://postgis.net/docs/ST_Within.html)
- [geo_de9im_staged](geo_de9im.md), la matrice complète ; [geo_prepare](geo_prepare.md)
