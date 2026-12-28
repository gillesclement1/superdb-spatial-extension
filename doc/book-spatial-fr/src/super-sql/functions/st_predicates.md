# st_* prédicats {#st_-predicates}

*Fonctions*

Prédicats spatiaux point × point et point × polygone, évalués pour un point à la fois

| En un coup d'œil | |
|---|---|
| Entrée | un Point et un Point, ou un Point et un Polygon ou un MultiPolygon, GeoJSON ou typés |
| Sortie | bool |
| Unités | aucune |
| Hypothèse sur les coordonnées | planaire : chaque arête est un segment de droite entre ses positions, en longitude et latitude ou dans le plan d'une projection ; test exact sur une grille de 1e-7 degré (environ 1 cm), ou de 1 cm pour des coordonnées projetées |
| Cas limites | un point sur la frontière : `st_contains` faux, `st_covers` et `st_intersects` vrais ; un polygone vide : null (`st_contains` et `st_covers` d'un point par un polygone : faux) ; une géométrie null, un point vide : une erreur |
| Limites | deux polygones, une ligne ou une collection : une erreur qui oriente vers les opérateurs ; chaque appel lit toutes les arêtes du polygone |
| Voir aussi | [Relations](../../geospatial/relations.md) pour les notions, [geo_locate](../operators/geo_locate.md) pour des couches entières, [geo_relate](../operators/geo_relate.md) et [geo_de9im_staged](../operators/geo_de9im.md) pour les polygones |

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` (incluez les quatre). Les exemples s'exécutent
dans le répertoire `lib/`. Les arguments acceptent une géométrie sous forme GeoJSON ou typée (voir [Types](../types.md)
et [Requêtes sur les géométries typées](../typed-geometries.md)). Les noms s'écrivent uniquement en minuscules
(`st_area`, et non `ST_Area`), car les noms des fonctions définies par l'utilisateur sont sensibles à la casse en
SuperSQL.

Ces fonctions situent un point par rapport à un polygone ou à un autre point : cette adresse se trouve-t-elle dans
cette municipalité ? Elles acceptent un Point et un Point, ou un Point et un Polygon ou un MultiPolygon. Face à un
point, un Polygon ou un MultiPolygon vide produit null (`st_intersects`, `st_disjoint`, `st_contains` et `st_covers`
appliqués au polygone, `st_within` et `st_coveredby` appliqués au point). En revanche, un point ne contient ni ne
couvre jamais un polygone, vide ou non : `st_contains` et `st_covers` renvoient alors faux. Toute autre paire produit
une erreur, comme pour les mesures : une ligne, un MultiPoint, une GeometryCollection ou deux
polygones produisent `st: only point x point and point x polygon here…`, un Point vide `st: empty geometry` et une
valeur null `st: null geometry`.

Les prédicats sont exacts sur des coordonnées arrondies. Les fonctions arrondissent les coordonnées à 1e-7 degré
(environ 1 cm), puis exécutent le test du point dans le polygone (le nombre de croisements avec chaque anneau) sur des
entiers `int64`. Un point situé sur la frontière est identifié comme tel. Deux points plus proches que le pas de la
grille sont confondus : `st_intersects` de deux points distants de 1e-9 degré renvoie vrai. En longitude et latitude,
les prédicats calculent dans le plan, comme PostGIS avec le type `geometry`.

Comme ils calculent dans le plan, les prédicats point dans polygone acceptent aussi des coordonnées projetées (des
mètres, par exemple en EPSG:32198). Lorsque le polygone a une coordonnée supérieure à 360 en valeur absolue, le pas de
sa grille est la puissance de 10 qui maintient les coordonnées sous 1e9 unités (100 par mètre, soit le centimètre,
jusqu'à 10 000 km), et le test reste exact sur cette grille. Les mesures (`st_distance`, `st_dwithin`, `st_area`,
`st_length`, ...) calculent alors elles aussi dans le plan (voir [Mesures](st_measures.md)).

Ces fonctions scalaires situent un point par rapport à un polygone. Chaque appel lit toutes les arêtes du polygone, sauf
si le polygone porte son rectangle englobant enregistré (le membre `bbox`, ajouté une fois pour toutes par
[st_addbbox](st_bbox.md#st_addbbox)) et que le point se trouve hors de ce rectangle. Dans ce cas, `st_intersects`,
`st_disjoint`, `st_contains`, `st_within`, `st_covers` et `st_coveredby` renvoient leur résultat après quatre
comparaisons, sans que celui-ci change (voir [Le rectangle englobant enregistré](st_bbox.md#the-stored-bounding-box)).
Une paire de polygones produit une erreur qui oriente vers les opérateurs
([geo_de9im_staged](../operators/geo_de9im.md)). Pour des couches entières, employez
[geo_locate](../operators/geo_locate.md).

Dans une `join` native, `on st_within(P.p, M.g)` fonctionne, mais produit une boucle imbriquée : chaque point est
testé avec chaque polygone. Placez d'abord dans la condition `on` un test sur les rectangles englobants (voir
[geo_bbox](../functions/geo_geometry.md#geo_bbox)) : seules les paires candidates sont alors soumises au test exact.
Une `bbox` enregistrée joue le même rôle à l'intérieur du prédicat, sans qu'il soit nécessaire d'écrire les
rectangles dans la condition ; la jointure examine néanmoins chaque paire, au prix de quatre comparaisons par paire.

| Fonction | Renvoie |
|---|---|
| [`st_intersects`](#st_intersects) | bool |
| [`st_disjoint`](#st_disjoint) | bool |
| [`st_contains`](#st_contains) | bool |
| [`st_within`](#st_within) | bool |
| [`st_covers`](#st_covers) | bool |
| [`st_coveredby`](#st_coveredby) | bool |
| [`st_containsproperly`](#st_containsproperly) | bool |
| [`st_relatematch`](#st_relatematch) | bool |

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

## st_intersects {#st_intersects}

```
st_intersects(a geometry, b geometry) -> bool
```

PostGIS : `ST_Intersects(geomA, geomB)`.

Renvoie vrai si le point se trouve à l'intérieur du polygone ou sur sa frontière (ou si les deux points sont égaux).

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_intersects({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.25, 46.85)), st_intersects({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.2, 46.85))]"
```
```mdtest-output
[true,true]
```

### Usages courants {#common-uses}

*Performances à grande échelle : [Prédicats](../../benchmarks.md#predicates) dans les Bancs d'essai.*

**Quelles bornes de recharge se trouvent dans le parc, frontière comprise ?**

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT l.id, l.place FROM '$HOME/lieux.json' AS l CROSS JOIN '$HOME/parc.json' AS p
  WHERE l.kind = 'charging station' AND st_intersects(p.g, st_point(l.lon, l.lat))"
```
```mdtest-output
{id:2,place:"Parc national de la Jacques-Cartier"}
```

Il s'agit du test courant « ce point est-il dans cette zone ? ». Pour situer de nombreux points par rapport à de
nombreux polygones, employez [geo_locate](../operators/geo_locate.md).

## st_disjoint {#st_disjoint}

```
st_disjoint(a geometry, b geometry) -> bool
```

PostGIS : `ST_Disjoint(geomA, geomB)`.

`not st_intersects(a, b)`.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_disjoint({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.1, 46.85))"
```
```mdtest-output
true
```

### Usages courants {#common-uses-1}

*Performances à grande échelle : [Prédicats](../../benchmarks.md#predicates) dans les Bancs d'essai.*

**Quelles stations météorologiques se trouvent hors de la zone agricole ?**

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT l.id, l.place FROM '$HOME/lieux.json' AS l CROSS JOIN '$HOME/zone-agricole.json' AS z
  WHERE l.kind = 'weather station' AND st_disjoint(z.g, st_point(l.lon, l.lat))"
```
```mdtest-output
{id:4,place:"Parc national de la Jacques-Cartier"}
```

## st_contains {#st_contains}

```
st_contains(a geometry, b geometry) -> bool
```

PostGIS : `ST_Contains(geomA, geomB)`.

Renvoie vrai si le point `b` se trouve à l'intérieur strict du polygone `a`, et faux s'il est sur la frontière, comme
le prévoient l'OGC et PostGIS. Un point ne contient jamais un polygone.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_contains({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.25, 46.85)), st_contains({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.2, 46.85))]"
```
```mdtest-output
[true,false]
```

Sur des coordonnées projetées (EPSG:32198, en mètres), le test reste exact, sur une grille au centimètre :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values {type:'Polygon',coordinates:[[[-512345.,1234567.],[-201234.,1301234.],[-150321.,1650123.],[-480111.,1700456.],[-512345.,1234567.]]]} | values [st_contains(this, st_point(-300000., 1500000.)), st_contains(this, st_point(-520000., 1500000.)), st_contains(this, st_point(-201234., 1301234.))]"
```
```mdtest-output
[true,false,false]
```

### Usages courants {#common-uses-2}

*La page [Étude de cas : écoles et zones inondables](../../geospatial/case-study.md) présente la carte de cet exemple
et interprète son résultat.*

**Écoles situées dans une zone inondable ou à proximité.** Dans la région de Maniwaki, une école appartient à la MRC
si l'une des municipalités de la MRC la contient. Elle se trouve dans une zone inondable si la zone la contient
(`st_contains`), et à proximité d'une zone si elle en est à moins de 100 m (`st_dwithin`, en mètres sur
l'ellipsoïde). Voici la requête, appliquée aux extraits du répertoire `data/` (les écoles qui partagent un bâtiment
sont comptées séparément) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  WITH s AS (
    SELECT s.lon, s.lat, s.level FROM '../../../../data/meq/maniwaki.jsonl' AS s CROSS JOIN '../../../../data/sda/maniwaki.jsonl' AS m
    WHERE m.mrc = '83' AND s.lon BETWEEN -76.03 AND -75.89 AND s.lat BETWEEN 46.35 AND 46.405
      AND st_contains(m.geometry, st_point(s.lon, s.lat))),
  c AS (
    SELECT s.lon, s.lat, s.level,
           max(CASE WHEN st_contains(z.geometry, st_point(s.lon, s.lat)) THEN 2
                    WHEN st_dwithin(z.geometry, st_point(s.lon, s.lat), 100.0) THEN 1 ELSE 0 END) AS k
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
provient de `st_assvg` (voir [WKT, SVG, KML, GML, geohash](st_formats.md#st_assvg)).

*Performances à grande échelle : [Prédicats](../../benchmarks.md#predicates) dans les Bancs d'essai.*

**Quels lieux se trouvent strictement à l'intérieur du parc ?** La station 4, située sur la limite est du parc
(-71,25), est écartée.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT l.id, l.kind FROM '$HOME/lieux.json' AS l CROSS JOIN '$HOME/parc.json' AS p
  WHERE st_contains(p.g, st_point(l.lon, l.lat)) ORDER BY id"
```
```mdtest-output
{id:2,kind:"charging station"}
```

## st_within {#st_within}

```
st_within(a geometry, b geometry) -> bool
```

PostGIS : `ST_Within(geomA, geomB)`.

`st_contains(b, a)`.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_within(st_point(-71.25, 46.85), {type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})"
```
```mdtest-output
true
```

### Usages courants {#common-uses-3}

*Performances à grande échelle : [Prédicats](../../benchmarks.md#predicates) dans les Bancs d'essai.*

**Indiquer, pour chaque école, si elle se trouve dans la zone agricole.** La requête emploie la syntaxe de pipeline,
et une jointure lit la zone une seule fois :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  from '$HOME/lieux.json' | where kind == 'school'
  | cross join (from '$HOME/zone-agricole.json') as {l, z}
  | values {id:l.id, in_zone:st_within(st_point(l.lon, l.lat), z.g)} | sort id"
```
```mdtest-output
{id:5,in_zone:true}
{id:6,in_zone:false}
```

## st_covers {#st_covers}

```
st_covers(a geometry, b geometry) -> bool
```

PostGIS : `ST_Covers(geomA, geomB)`.

Renvoie vrai si le point `b` se trouve dans le polygone `a` ou sur sa frontière.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_covers({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.2, 46.85))"
```
```mdtest-output
true
```

### Usages courants {#common-uses-4}

*Performances à grande échelle : [Prédicats](../../benchmarks.md#predicates) dans les Bancs d'essai.*

**Compter les lieux situés dans le parc, frontière comprise.** Contrairement au résultat de `st_contains`, la
station 4, située sur la limite, est cette fois comptée :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT count(*) AS places FROM '$HOME/lieux.json' AS l CROSS JOIN '$HOME/parc.json' AS p
  WHERE st_covers(p.g, st_point(l.lon, l.lat))"
```
```mdtest-output
{places:2}
```

Employez `st_covers` plutôt que `st_contains` lorsqu'un point situé sur une limite doit être considéré comme
appartenant à la zone, comme c'est habituellement le cas d'une station placée sur la frontière d'un parc.

## st_coveredby {#st_coveredby}

```
st_coveredby(a geometry, b geometry) -> bool
```

PostGIS : `ST_CoveredBy(geomA, geomB)`.

`st_covers(b, a)`.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_coveredby(st_point(-71.2, 46.85), {type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})"
```
```mdtest-output
true
```

### Usages courants {#common-uses-5}

*Performances à grande échelle : [Prédicats](../../benchmarks.md#predicates) dans les Bancs d'essai.*

**Ajouter à chaque lieu un champ `in_park`**, vrai aussi pour un lieu situé sur la frontière :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT l.id, st_coveredby(st_point(l.lon, l.lat), p.g) AS in_park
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

## st_containsproperly {#st_containsproperly}

```
st_containsproperly(a geometry, b geometry) -> bool
```

PostGIS : `ST_ContainsProperly(geomA, geomB)`.

Pour un point, identique à `st_contains` : renvoie vrai si le point se trouve à l'intérieur strict du polygone.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_containsproperly({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.25, 46.85))"
```
```mdtest-output
true
```

### Usages courants {#common-uses-6}

*Performances à grande échelle : [Prédicats](../../benchmarks.md#predicates) dans les Bancs d'essai.*

**Vérifier rapidement qu'aucune école ne se trouve dans le parc.** Pour un point, le résultat est le même qu'avec
`st_contains` :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT count(*) AS schools FROM '$HOME/lieux.json' AS l CROSS JOIN '$HOME/parc.json' AS p
  WHERE l.kind = 'school' AND st_containsproperly(p.g, st_point(l.lon, l.lat))"
```
```mdtest-output
{schools:0}
```

## st_relatematch {#st_relatematch}

```
st_relatematch(im string, pattern string) -> bool
```

PostGIS : `ST_RelateMatch(matrix, pattern)`.

Renvoie vrai si la matrice DE-9IM `im` correspond au motif `pattern` (caractères `T`, `F`, `*`, `0`, `1`, `2`).
Appliquez-la, par exemple, à la sortie de [geo_de9im_staged](../operators/geo_de9im.md).

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_relatematch('212101212', 'T*T***T**'), st_relatematch('FF2F11212', 'T********')]"
```
```mdtest-output
[true,false]
```

### Usages courants {#common-uses-7}

*Performances à grande échelle : [Prédicats](../../benchmarks.md#predicates) dans les Bancs d'essai.*

**Nommer la relation entre deux zones d'après leur matrice DE-9IM**, telle que la produit
[geo_de9im_staged](../operators/geo_de9im.md). Soit trois aires protégées : la première chevauche la zone agricole,
la deuxième la touche seulement, la troisième y est entièrement contenue.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  values {pair:'park / farm zone', im:'212101212'}, {pair:'reserve / farm zone', im:'FF2F11212'}, {pair:'wetland / farm zone', im:'2FF1FF212'}
  | values {pair, overlaps:st_relatematch(im, 'T*T***T**'), touches:st_relatematch(im, 'F***T****'), within:st_relatematch(im, 'T*F**F***')}"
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
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT id, st_intersects(g, st_point(-71.25, 46.85)) AS meets FROM '$HOME/places.json' WHERE id <> 2 ORDER BY id"
```
```mdtest-output
{id:1,meets:true}
{id:3,meets:true}
```

La clause `WHERE` écarte la route : une ligne et un point ne forment pas une paire prise en charge. Sans ce filtre, la
ligne de la route porterait l'erreur `st: only point x point and point x polygon here…`, sans pour autant interrompre
la requête. L'arrêt (*stop*) est le point testé lui-même, et deux points égaux s'intersectent.

## Voir aussi {#see-also}

- [geo_locate](../operators/geo_locate.md), [geo_de9im_staged](../operators/geo_de9im.md)
- PostGIS : [Spatial Relationships](https://postgis.net/docs/reference.html#Spatial_Relationships)
