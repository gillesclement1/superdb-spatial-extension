# st_* prédicats {#st_-predicates}

*Fonctions*

Prédicats spatiaux point × point et point × polygone, évalués pour un point à la fois

| En un coup d'œil | |
|---|---|
| Entrée | un Point et un Point, ou un Point et un Polygon ou un MultiPolygon, GeoJSON ou typés |
| Sortie | bool |
| Unités | aucune |
| Hypothèse sur les coordonnées | planaire : chaque arête est un segment de droite entre ses positions, en longitude et latitude ou dans le plan d'une projection ; test exact sur une grille de 1e-7 degré (environ 1 cm), ou de 1 cm pour des coordonnées projetées |
| Cas limites | un point sur la frontière : `spatial.contains` faux, `spatial.covers` et `spatial.intersects` vrais ; un polygone vide : null (`spatial.contains` et `spatial.covers` d'un point par un polygone : faux) ; une géométrie null, un point vide : une erreur |
| Limites | deux polygones, une ligne ou une collection : une erreur qui oriente vers les opérateurs ; chaque appel lit toutes les arêtes du polygone |
| Voir aussi | [Relations](../../geospatial/relations.md) pour les notions, [spatial.locate](../operators/geo_locate.md) pour des couches entières, [spatial.relate](../operators/geo_relate.md) et [spatial.de9im_staged](../operators/geo_de9im.md) pour les polygones |

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` (incluez les quatre). Les exemples s'exécutent
dans le répertoire `lib/`. Les arguments acceptent une géométrie sous forme GeoJSON ou typée (voir [Types](../types.md)
et [Requêtes sur les géométries typées](../typed-geometries.md)). Les noms s'écrivent uniquement en minuscules
(`spatial.area`, et non `ST_Area`), car les noms des fonctions définies par l'utilisateur sont sensibles à la casse en
SuperSQL.

Ces fonctions situent un point par rapport à un polygone ou à un autre point : cette adresse se trouve-t-elle dans
cette municipalité ? Elles acceptent un Point et un Point, ou un Point et un Polygon ou un MultiPolygon. Face à un
point, un Polygon ou un MultiPolygon vide produit null (`spatial.intersects`, `spatial.disjoint`, `spatial.contains` et `spatial.covers`
appliqués au polygone, `spatial.within` et `spatial.coveredby` appliqués au point). En revanche, un point ne contient ni ne
couvre jamais un polygone, vide ou non : `spatial.contains` et `spatial.covers` renvoient alors faux. Toute autre paire produit
une erreur, comme pour les mesures : une ligne, un MultiPoint, une GeometryCollection ou deux
polygones produisent `st: only point x point and point x polygon here…`, un Point vide `st: empty geometry` et une
valeur null `st: null geometry`.

Les prédicats sont exacts sur des coordonnées arrondies. Les fonctions arrondissent les coordonnées à 1e-7 degré
(environ 1 cm), puis exécutent le test du point dans le polygone (le nombre de croisements avec chaque anneau) sur des
entiers `int64`. Un point situé sur la frontière est identifié comme tel. Deux points plus proches que le pas de la
grille sont confondus : `spatial.intersects` de deux points distants de 1e-9 degré renvoie vrai. En longitude et latitude,
les prédicats calculent dans le plan, comme PostGIS avec le type `geometry`.

Comme ils calculent dans le plan, les prédicats point dans polygone acceptent aussi des coordonnées projetées (des
mètres, par exemple en EPSG:32198). Lorsque le polygone a une coordonnée supérieure à 360 en valeur absolue, le pas de
sa grille est la puissance de 10 qui maintient les coordonnées sous 1e9 unités (100 par mètre, soit le centimètre,
jusqu'à 10 000 km), et le test reste exact sur cette grille. Les mesures (`spatial.distance`, `spatial.dwithin`, `spatial.area`,
`spatial.length`, ...) calculent alors elles aussi dans le plan (voir [Mesures](st_measures.md)).

Ces fonctions scalaires situent un point par rapport à un polygone. Chaque appel lit toutes les arêtes du polygone, sauf
si le polygone porte son rectangle englobant enregistré (le membre `bbox`, ajouté une fois pour toutes par
[spatial.addbbox](st_bbox.md#spatialaddbbox)) et que le point se trouve hors de ce rectangle. Dans ce cas, `spatial.intersects`,
`spatial.disjoint`, `spatial.contains`, `spatial.within`, `spatial.covers` et `spatial.coveredby` renvoient leur résultat après quatre
comparaisons, sans que celui-ci change (voir [Le rectangle englobant enregistré](st_bbox.md#the-stored-bounding-box)).
Une paire de polygones produit une erreur qui oriente vers les opérateurs
([spatial.de9im_staged](../operators/geo_de9im.md)). Pour des couches entières, employez
[spatial.locate](../operators/geo_locate.md).

Dans une `join` native, `on spatial.within(P.p, M.g)` fonctionne, mais produit une boucle imbriquée : chaque point est
testé avec chaque polygone. Placez d'abord dans la condition `on` un test sur les rectangles englobants (voir
[spatial.bbox](../functions/geo_geometry.md#geo_bbox)) : seules les paires candidates sont alors soumises au test exact.
Une `bbox` enregistrée joue le même rôle à l'intérieur du prédicat, sans qu'il soit nécessaire d'écrire les
rectangles dans la condition ; la jointure examine néanmoins chaque paire, au prix de quatre comparaisons par paire.

| Fonction | Renvoie |
|---|---|
| [`spatial.intersects`](#spatialintersects) | bool |
| [`spatial.disjoint`](#spatialdisjoint) | bool |
| [`spatial.contains`](#spatialcontains) | bool |
| [`spatial.within`](#spatialwithin) | bool |
| [`spatial.covers`](#spatialcovers) | bool |
| [`spatial.coveredby`](#spatialcoveredby) | bool |
| [`spatial.containsproperly`](#spatialcontainsproperly) | bool |
| [`spatial.relatematch`](#spatialrelatematch) | bool |

Les usages courants ci-dessous lisent trois petits fichiers : un parc représenté sommairement par un rectangle, une
partie de la zone agricole, et des points (bornes de recharge, stations météorologiques, écoles) donnés par leur
longitude et leur latitude.

```mdtest-input parc.json
{"name":"Parc national de la Jacques-Cartier","g":{"type":"Polygon","coordinates":[[[-71.55,47.05],[-71.25,47.05],[-71.25,47.45],[-71.55,47.45],[-71.55,47.05]]]}}
```
```mdtest-input zone-agricole.json
{"name":"Saint-Augustin-de-Desmaures","g":{"type":"Polygon","coordinates":[[[-71.5,46.72],[-71.4,46.72],[-71.4,46.78],[-71.5,46.78],[-71.5,46.72]]]}}
```
```mdtest-input lieux.json
{"id":1,"kind":"charging station","place":"Stoneham","lon":-71.37,"lat":47.0}
{"id":2,"kind":"charging station","place":"Parc national de la Jacques-Cartier","lon":-71.39,"lat":47.25}
{"id":3,"kind":"weather station","place":"Saint-Augustin-de-Desmaures","lon":-71.45,"lat":46.75}
{"id":4,"kind":"weather station","place":"Parc national de la Jacques-Cartier","lon":-71.25,"lat":47.3}
{"id":5,"kind":"school","place":"Saint-Augustin-de-Desmaures","lon":-71.46,"lat":46.74}
{"id":6,"kind":"school","place":"L'Ancienne-Lorette","lon":-71.36,"lat":46.79}
```

## spatial.intersects {#spatialintersects}

```
spatial.intersects(a geometry, b geometry) -> bool
```

PostGIS : `ST_Intersects(geomA, geomB)`.

Renvoie vrai si le point se trouve à l'intérieur du polygone ou sur sa frontière (ou si les deux points sont égaux).

Exemple :

```mdtest-command dir=lib
super -s -c "import spatial values [spatial.intersects({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, spatial.point(-71.25, 46.85)), spatial.intersects({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, spatial.point(-71.2, 46.85))]"
```
```mdtest-output
[true,true]
```

### Usages courants {#common-uses}

*Performances à grande échelle : [Prédicats](../../benchmarks.md#predicates) dans les Bancs d'essai.*

**Quelles bornes de recharge se trouvent dans le parc, frontière comprise ?**

```mdtest-command dir=lib
super -static -s -c "import spatial
  SELECT l.id, l.place FROM '$HOME/lieux.json' AS l CROSS JOIN '$HOME/parc.json' AS p
  WHERE l.kind = 'charging station' AND spatial.intersects(p.g, spatial.point(l.lon, l.lat))"
```
```mdtest-output
{id:2,place:"Parc national de la Jacques-Cartier"}
```

Il s'agit du test courant « ce point est-il dans cette zone ? ». Pour situer de nombreux points par rapport à de
nombreux polygones, employez [spatial.locate](../operators/geo_locate.md).

## spatial.disjoint {#spatialdisjoint}

```
spatial.disjoint(a geometry, b geometry) -> bool
```

PostGIS : `ST_Disjoint(geomA, geomB)`.

`not spatial.intersects(a, b)`.

Exemple :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.disjoint({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, spatial.point(-71.1, 46.85))"
```
```mdtest-output
true
```

### Usages courants {#common-uses-1}

*Performances à grande échelle : [Prédicats](../../benchmarks.md#predicates) dans les Bancs d'essai.*

**Quelles stations météorologiques se trouvent hors de la zone agricole ?**

```mdtest-command dir=lib
super -static -s -c "import spatial
  SELECT l.id, l.place FROM '$HOME/lieux.json' AS l CROSS JOIN '$HOME/zone-agricole.json' AS z
  WHERE l.kind = 'weather station' AND spatial.disjoint(z.g, spatial.point(l.lon, l.lat))"
```
```mdtest-output
{id:4,place:"Parc national de la Jacques-Cartier"}
```

## spatial.contains {#spatialcontains}

```
spatial.contains(a geometry, b geometry) -> bool
```

PostGIS : `ST_Contains(geomA, geomB)`.

Renvoie vrai si le point `b` se trouve à l'intérieur strict du polygone `a`, et faux s'il est sur la frontière, comme
le prévoient l'OGC et PostGIS. Un point ne contient jamais un polygone.

Exemple :

```mdtest-command dir=lib
super -s -c "import spatial values [spatial.contains({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, spatial.point(-71.25, 46.85)), spatial.contains({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, spatial.point(-71.2, 46.85))]"
```
```mdtest-output
[true,false]
```

Sur des coordonnées projetées (EPSG:32198, en mètres), le test reste exact, sur une grille au centimètre :

```mdtest-command dir=lib
super -s -c "import spatial values {type:'Polygon',coordinates:[[[-512345.,1234567.],[-201234.,1301234.],[-150321.,1650123.],[-480111.,1700456.],[-512345.,1234567.]]]} | values [spatial.contains(this, spatial.point(-300000., 1500000.)), spatial.contains(this, spatial.point(-520000., 1500000.)), spatial.contains(this, spatial.point(-201234., 1301234.))]"
```
```mdtest-output
[true,false,false]
```

### Usages courants {#common-uses-2}

*La page [Étude de cas : écoles et zones inondables](../../geospatial/case-study.md) présente la carte de cet exemple
et interprète son résultat.*

**Écoles situées dans une zone inondable ou à proximité.** Dans la région de Maniwaki, une école appartient à la MRC
si l'une des municipalités de la MRC la contient. Elle se trouve dans une zone inondable si la zone la contient
(`spatial.contains`), et à proximité d'une zone si elle en est à moins de 100 m (`spatial.dwithin`, en mètres sur
l'ellipsoïde). Voici la requête, appliquée aux extraits du répertoire `data/` (les écoles qui partagent un bâtiment
sont comptées séparément) :

```mdtest-command dir=lib
super -static -s -c "import spatial
  WITH s AS (
    SELECT s.lon, s.lat, s.level FROM '../../../../data/meq/maniwaki.jsonl' AS s CROSS JOIN '../../../../data/sda/maniwaki.jsonl' AS m
    WHERE m.mrc = '83' AND s.lon BETWEEN -76.03 AND -75.89 AND s.lat BETWEEN 46.35 AND 46.405
      AND spatial.contains(m.geometry, spatial.point(s.lon, s.lat))),
  c AS (
    SELECT s.lon, s.lat, s.level,
           max(CASE WHEN spatial.contains(z.geometry, spatial.point(s.lon, s.lat)) THEN 2
                    WHEN spatial.dwithin(z.geometry, spatial.point(s.lon, s.lat), 100.0) THEN 1 ELSE 0 END) AS k
    FROM s CROSS JOIN '../../../../data/bdzi/maniwaki.jsonl' AS z GROUP BY s.lon, s.lat, s.level)
  SELECT CASE k WHEN 2 THEN 'inside' WHEN 1 THEN 'within 100 m' ELSE 'farther' END AS class, count(*) AS schools
  FROM c GROUP BY k ORDER BY k DESC"
```
```mdtest-output
{class:"inside",schools:5}
{class:"within 100 m",schools:3}
{class:"farther",schools:5}
```

Le script [`scripts/maps/flood-schools.sh`](../../scripts/maps/flood-schools.sh) produit la carte (`sh
doc/book-spatial/src/scripts/maps/flood-schools.sh data map.svg`, exécuté à la racine du dépôt), à partir des
extraits que
[`scripts/maps/fetch-geometry.sh`](../../scripts/maps/fetch-geometry.sh) télécharge dans `data/`. Le SVG lui-même
provient de `spatial.assvg` (voir [WKT, SVG, KML, GML, geohash](st_formats.md#spatialassvg)).

*Performances à grande échelle : [Prédicats](../../benchmarks.md#predicates) dans les Bancs d'essai.*

**Quels lieux se trouvent strictement à l'intérieur du parc ?** La station 4, située sur la limite est du parc
(-71,25), est écartée.

```mdtest-command dir=lib
super -static -s -c "import spatial
  SELECT l.id, l.kind FROM '$HOME/lieux.json' AS l CROSS JOIN '$HOME/parc.json' AS p
  WHERE spatial.contains(p.g, spatial.point(l.lon, l.lat)) ORDER BY id"
```
```mdtest-output
{id:2,kind:"charging station"}
```

## spatial.within {#spatialwithin}

```
spatial.within(a geometry, b geometry) -> bool
```

PostGIS : `ST_Within(geomA, geomB)`.

`spatial.contains(b, a)`.

Exemple :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.within(spatial.point(-71.25, 46.85), {type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})"
```
```mdtest-output
true
```

### Usages courants {#common-uses-3}

*Performances à grande échelle : [Prédicats](../../benchmarks.md#predicates) dans les Bancs d'essai.*

**Indiquer, pour chaque école, si elle se trouve dans la zone agricole.** La requête emploie la syntaxe de pipeline,
et une jointure lit la zone une seule fois :

```mdtest-command dir=lib
super -s -c "import spatial
  from '$HOME/lieux.json' | where kind == 'school'
  | cross join (from '$HOME/zone-agricole.json') as {l, z}
  | values {id:l.id, in_zone:spatial.within(spatial.point(l.lon, l.lat), z.g)} | sort id"
```
```mdtest-output
{id:5,in_zone:true}
{id:6,in_zone:false}
```

## spatial.covers {#spatialcovers}

```
spatial.covers(a geometry, b geometry) -> bool
```

PostGIS : `ST_Covers(geomA, geomB)`.

Renvoie vrai si le point `b` se trouve dans le polygone `a` ou sur sa frontière.

Exemple :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.covers({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, spatial.point(-71.2, 46.85))"
```
```mdtest-output
true
```

### Usages courants {#common-uses-4}

*Performances à grande échelle : [Prédicats](../../benchmarks.md#predicates) dans les Bancs d'essai.*

**Compter les lieux situés dans le parc, frontière comprise.** Contrairement au résultat de `spatial.contains`, la
station 4, située sur la limite, est cette fois comptée :

```mdtest-command dir=lib
super -static -s -c "import spatial
  SELECT count(*) AS places FROM '$HOME/lieux.json' AS l CROSS JOIN '$HOME/parc.json' AS p
  WHERE spatial.covers(p.g, spatial.point(l.lon, l.lat))"
```
```mdtest-output
{places:2}
```

Employez `spatial.covers` plutôt que `spatial.contains` lorsqu'un point situé sur une limite doit être considéré comme
appartenant à la zone, comme c'est habituellement le cas d'une station placée sur la frontière d'un parc.

## spatial.coveredby {#spatialcoveredby}

```
spatial.coveredby(a geometry, b geometry) -> bool
```

PostGIS : `ST_CoveredBy(geomA, geomB)`.

`spatial.covers(b, a)`.

Exemple :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.coveredby(spatial.point(-71.2, 46.85), {type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})"
```
```mdtest-output
true
```

### Usages courants {#common-uses-5}

*Performances à grande échelle : [Prédicats](../../benchmarks.md#predicates) dans les Bancs d'essai.*

**Ajouter à chaque lieu un champ `in_park`**, vrai aussi pour un lieu situé sur la frontière :

```mdtest-command dir=lib
super -static -s -c "import spatial
  SELECT l.id, spatial.coveredby(spatial.point(l.lon, l.lat), p.g) AS in_park
  FROM '$HOME/lieux.json' AS l CROSS JOIN '$HOME/parc.json' AS p ORDER BY id"
```
```mdtest-output
{id:1,in_park:false}
{id:2,in_park:true}
{id:3,in_park:false}
{id:4,in_park:true}
{id:5,in_park:false}
{id:6,in_park:false}
```

## spatial.containsproperly {#spatialcontainsproperly}

```
spatial.containsproperly(a geometry, b geometry) -> bool
```

PostGIS : `ST_ContainsProperly(geomA, geomB)`.

Pour un point, identique à `spatial.contains` : renvoie vrai si le point se trouve à l'intérieur strict du polygone.

Exemple :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.containsproperly({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, spatial.point(-71.25, 46.85))"
```
```mdtest-output
true
```

### Usages courants {#common-uses-6}

*Performances à grande échelle : [Prédicats](../../benchmarks.md#predicates) dans les Bancs d'essai.*

**Vérifier rapidement qu'aucune école ne se trouve dans le parc.** Pour un point, le résultat est le même qu'avec
`spatial.contains` :

```mdtest-command dir=lib
super -static -s -c "import spatial
  SELECT count(*) AS schools FROM '$HOME/lieux.json' AS l CROSS JOIN '$HOME/parc.json' AS p
  WHERE l.kind = 'school' AND spatial.containsproperly(p.g, spatial.point(l.lon, l.lat))"
```
```mdtest-output
{schools:0}
```

## spatial.relatematch {#spatialrelatematch}

```
spatial.relatematch(im string, pattern string) -> bool
```

PostGIS : `ST_RelateMatch(matrix, pattern)`.

Renvoie vrai si la matrice DE-9IM `im` correspond au motif `pattern` (caractères `T`, `F`, `*`, `0`, `1`, `2`).
Appliquez-la, par exemple, à la sortie de [spatial.de9im_staged](../operators/geo_de9im.md).

Exemple :

```mdtest-command dir=lib
super -s -c "import spatial values [spatial.relatematch('212101212', 'T*T***T**'), spatial.relatematch('FF2F11212', 'T********')]"
```
```mdtest-output
[true,false]
```

### Usages courants {#common-uses-7}

*Performances à grande échelle : [Prédicats](../../benchmarks.md#predicates) dans les Bancs d'essai.*

**Nommer la relation entre deux zones d'après leur matrice DE-9IM**, telle que la produit
[spatial.de9im_staged](../operators/geo_de9im.md). Soit trois aires protégées : la première chevauche la zone agricole,
la deuxième la touche seulement, la troisième y est entièrement contenue.

```mdtest-command dir=lib
super -s -c "import spatial
  values {pair:'park / farm zone', im:'212101212'}, {pair:'reserve / farm zone', im:'FF2F11212'}, {pair:'wetland / farm zone', im:'2FF1FF212'}
  | values {pair, overlaps:spatial.relatematch(im, 'T*T***T**'), touches:spatial.relatematch(im, 'F***T****'), within:spatial.relatematch(im, 'T*F**F***')}"
```
```mdtest-output
{pair:"park / farm zone",overlaps:true,touches:false,within:false}
{pair:"reserve / farm zone",overlaps:false,touches:true,within:false}
{pair:"wetland / farm zone",overlaps:false,touches:false,within:true}
```

Ces motifs sont ceux des prédicats de l'OGC : « chevauche » `T*T***T**` (pour deux zones), « touche » `F***T****`
(l'un des trois motifs possibles) et « est dans » `T*F**F***`.

## En SQL {#in-sql}

Les mêmes fonctions s'emploient dans une requête SQL. Sur ce fichier :

```mdtest-input places.json
{"id":1,"name":"square","g":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}
{"id":2,"name":"road","g":{"type":"LineString","coordinates":[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}}
{"id":3,"name":"stop","g":{"type":"Point","coordinates":[-71.25,46.85]}}
```

```mdtest-command dir=lib
super -static -s -c "import spatial
  SELECT id, spatial.intersects(g, spatial.point(-71.25, 46.85)) AS meets FROM '$HOME/places.json' WHERE id <> 2 ORDER BY id"
```
```mdtest-output
{id:1,meets:true}
{id:3,meets:true}
```

La clause `WHERE` écarte la route : une ligne et un point ne forment pas une paire prise en charge. Sans ce filtre, la
ligne de la route porterait l'erreur `st: only point x point and point x polygon here…`, sans pour autant interrompre
la requête. L'arrêt (*stop*) est le point testé lui-même, et deux points égaux s'intersectent.

## Voir aussi {#see-also}

- [spatial.locate](../operators/geo_locate.md), [spatial.de9im_staged](../operators/geo_de9im.md)
- PostGIS : [Spatial Relationships](https://postgis.net/docs/reference.html#Spatial_Relationships)
