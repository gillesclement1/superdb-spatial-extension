# st_* prédicats {#st_-predicates}

*Fonctions*

relations point × point et point × polygone, pour un point à la fois

| En un coup d'œil | |
|---|---|
| Entrée | un Point et un Point, ou un Point et un Polygon ou un MultiPolygon, GeoJSON ou typés |
| Sortie | bool |
| Unités | aucune |
| Hypothèse sur les coordonnées | planaire : chaque arête est droite entre ses positions, en longitude et latitude ou dans le plan d'une projection ; exact sur une grille de 1e-7 degré (environ 1 cm), ou de 1 cm pour des coordonnées projetées |
| Cas limites | un point sur la frontière : `st_contains` faux, `st_covers` et `st_intersects` vrais ; un polygone vide : null (`st_contains` et `st_covers` d'un point par un polygone : faux) ; une géométrie null, un point vide : une erreur |
| Limites | deux polygones, une ligne ou une collection : une erreur qui renvoie aux opérateurs ; un appel lit chaque arête du polygone |
| Voir aussi | [Relations](../../geospatial/relations.md) pour les notions, [geo_locate](../operators/geo_locate.md) pour des couches entières, [geo_relate](../operators/geo_relate.md) et [geo_de9im_staged](../operators/geo_de9im.md) pour les polygones |

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` (incluez les quatre).  Les exemples s'exécutent dans le
dossier `lib/`.  Les géométries sont des valeurs GeoJSON ou typées ; l'une ou l'autre forme est acceptée en argument
(voir [Types](../types.md) et [Requêtes sur les géométries typées](../typed-geometries.md)) ; les noms s'écrivent
seulement en minuscules (`st_area`, pas `ST_Area`) : les fonctions utilisateur de SuperSQL sont sensibles à la casse.

Employez-les pour tester un point contre un polygone ou contre un autre point : cette adresse est-elle dans cette
municipalité ?  Elles prennent un Point et un Point, ou un Point et un Polygon ou un MultiPolygon.  Un Polygon ou un
MultiPolygon vide donne null contre un point (`st_intersects`, `st_disjoint`, `st_contains` et `st_covers` du polygone,
`st_within` et `st_coveredby` du point) ; `st_contains` et `st_covers` d'un point par un polygone sont faux, vide ou non.
Toute autre paire donne une erreur : une ligne, un MultiPoint, une GeometryCollection ou deux polygones donnent `st: only
point x point and point x polygon here…`, un Point vide `st: empty geometry` et une valeur null `st: null geometry`, comme
les mesures.

Les prédicats sont exacts sur des coordonnées arrondies : les coordonnées sont arrondies à 1e-7 degré (environ 1 cm) et le
test du point dans le polygone (nombre de croisements sur chaque anneau) s'exécute sur des entiers en `int64`.  Un point
sur la frontière est signalé comme tel.  Deux points plus proches que le pas de la grille sont le même point :
`st_intersects` de deux points distants de 1e-9 degré est vrai.  Ils sont planaires en longitude et latitude, comme
PostGIS sur `geometry`.

Les prédicats point dans polygone sont planaires : ils acceptent donc aussi des coordonnées projetées (des mètres, comme
EPSG:32198).  Quand le polygone a une coordonnée au-delà de 360 en valeur absolue, sa grille est la puissance de 10 qui
garde les coordonnées sous 1e9 unités (100 par mètre, le centimètre, jusqu'à 10 000 km), et le test reste exact sur cette
grille.  Les mesures (`st_distance`, `st_dwithin`, `st_area`, `st_length`, ...) sont alors planaires elles aussi (voir [Mesures](st_measures.md)).

Ce sont des fonctions scalaires pour un point contre un polygone : chaque appel lit chaque arête du polygone, sauf si le
polygone porte sa boîte englobante (le membre `bbox`, ajouté une fois par [st_addbbox](st_bbox.md#st_addbbox)) et que le
point est à l'extérieur de cette boîte.  Alors `st_intersects`, `st_disjoint`, `st_contains`, `st_within`, `st_covers` et
`st_coveredby` répondent après quatre comparaisons, avec le même résultat (voir [La boîte englobante enregistrée](st_bbox.md#the-stored-bounding-box)).  Une paire de polygones donne une erreur qui renvoie aux opérateurs
([geo_de9im_staged](../operators/geo_de9im.md)).  Pour des couches entières, employez [geo_locate](../operators/geo_locate.md).

Dans une `join` native, `on st_within(P.p, M.g)` fonctionne, mais c'est une boucle imbriquée : chaque point est testé
contre chaque polygone.  Placer d'abord un test sur les boîtes englobantes dans la condition `on` (voir [geo_bbox](../functions/geo_geometry.md#geo_bbox))
ne laisse que les paires candidates pour le test exact.  Une bbox enregistrée fait de même à l'intérieur du prédicat, sans
écrire les boîtes dans la condition ; la jointure visite tout de même chaque paire, à quatre comparaisons chacune.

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

Les usages courants ci-dessous lisent trois petits fichiers : un parc tracé comme un rectangle grossier, un morceau de la
zone agricole, et des points (bornes de recharge, stations météo, écoles) donnés par leur longitude et leur latitude.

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

Vrai quand le point est à l'intérieur du polygone ou sur sa frontière (ou que les deux points sont égaux).

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_intersects({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.25, 46.85)), st_intersects({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.2, 46.85))]"
```
```mdtest-output
[true,true]
```

### Usages courants {#common-uses}

*La vitesse à grande échelle : [Prédicats](../../benchmarks.md#predicates) dans les Bancs d'essai.*

Quelles bornes de recharge sont dans le parc, frontière comprise ?

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT l.id, l.place FROM '$HOME/lieux.json' AS l CROSS JOIN '$HOME/parc.json' AS p
  WHERE l.kind = 'charging station' AND st_intersects(p.g, st_point(l.lon, l.lat))"
```
```mdtest-output
{id:2,place:"Parc national de la Jacques-Cartier"}
```

C'est le test habituel « ce point est-il dans cette zone ? ».  Pour de nombreux points contre de nombreux polygones, employez [geo_locate](../operators/geo_locate.md).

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

*La vitesse à grande échelle : [Prédicats](../../benchmarks.md#predicates) dans les Bancs d'essai.*

Quelles stations météo sont hors de la zone agricole ?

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

Vrai quand le point `b` est dans l'intérieur du polygone `a` : faux sur la frontière, comme dans l'OGC et PostGIS.  Un point ne contient jamais un polygone.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_contains({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.25, 46.85)), st_contains({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.2, 46.85))]"
```
```mdtest-output
[true,false]
```

Sur des coordonnées projetées (EPSG:32198, en mètres), le même test exact, sur une grille au centimètre :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values {type:'Polygon',coordinates:[[[-512345.,1234567.],[-201234.,1301234.],[-150321.,1650123.],[-480111.,1700456.],[-512345.,1234567.]]]} | values [st_contains(this, st_point(-300000., 1500000.)), st_contains(this, st_point(-520000., 1500000.)), st_contains(this, st_point(-201234., 1301234.))]"
```
```mdtest-output
[true,false,false]
```

### Usages courants {#common-uses-2}

*La carte de cet exemple, et ce que dit sa réponse, se trouvent dans [Étude de cas : écoles et zones inondables](../../geospatial/case-study.md).*

**Les écoles dans une zone inondable ou près d'une telle zone.**  Autour de Maniwaki, une école est dans la MRC quand
l'une de ses municipalités la contient ; elle est dans une zone quand la zone la contient (`st_contains`), près d'une zone
quand elle est à moins de 100 m (`st_dwithin`, en mètres sur l'ellipsoïde).  La requête,
sur les extraits de `data/` (plusieurs écoles d'un même bâtiment sont comptées une à une) :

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

La carte est tracée par [`scripts/maps/flood-schools.sh`](../../scripts/maps/flood-schools.sh) (`sh
doc/book-spatial/src/scripts/maps/flood-schools.sh data map.svg` à la racine du dépôt), à partir des extraits que
[`scripts/maps/fetch-geometry.sh`](../../scripts/maps/fetch-geometry.sh) télécharge et écrit dans `data/` ; le SVG
lui-même vient de `st_assvg` (voir [Sortie en texte](st_output.md)).

*La vitesse à grande échelle : [Prédicats](../../benchmarks.md#predicates) dans les Bancs d'essai.*

Quels lieux se trouvent strictement à l'intérieur du parc ?  La station 4 est sur sa limite est (-71,25) : elle est donc écartée.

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

*La vitesse à grande échelle : [Prédicats](../../benchmarks.md#predicates) dans les Bancs d'essai.*

Marquer chaque école selon qu'elle est dans la zone agricole ou non (syntaxe en pipeline, la zone lue une seule fois par une jointure) :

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

Vrai quand le point `b` est dans le polygone `a` ou sur sa frontière.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_covers({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.2, 46.85))"
```
```mdtest-output
true
```

### Usages courants {#common-uses-4}

*La vitesse à grande échelle : [Prédicats](../../benchmarks.md#predicates) dans les Bancs d'essai.*

Compter les lieux dans le parc, frontière comprise : la station 4, sur la limite, compte maintenant, contrairement à `st_contains`.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT count(*) AS places FROM '$HOME/lieux.json' AS l CROSS JOIN '$HOME/parc.json' AS p
  WHERE st_covers(p.g, st_point(l.lon, l.lat))"
```
```mdtest-output
{places:2}
```

Employez `st_covers` plutôt que `st_contains` quand un point sur une limite appartient à la zone, comme c'est d'ordinaire le cas d'une station sur la frontière d'un parc.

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

*La vitesse à grande échelle : [Prédicats](../../benchmarks.md#predicates) dans les Bancs d'essai.*

Ajouter un champ `in_park` à chaque lieu, vrai aussi sur la frontière :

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

Pour un point, identique à `st_contains` : le point est dans l'intérieur.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_containsproperly({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.25, 46.85))"
```
```mdtest-output
true
```

### Usages courants {#common-uses-6}

*La vitesse à grande échelle : [Prédicats](../../benchmarks.md#predicates) dans les Bancs d'essai.*

Pour un point, la même réponse que `st_contains` ; une vérification rapide qu'aucune école n'est dans le parc :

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

Vrai quand la matrice DE-9IM `im` correspond au motif `pattern` (caractères `T`, `F`, `*`, `0`, `1`, `2`), par exemple sur la sortie de [geo_de9im_staged](../operators/geo_de9im.md).

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_relatematch('212101212', 'T*T***T**'), st_relatematch('FF2F11212', 'T********')]"
```
```mdtest-output
[true,false]
```

### Usages courants {#common-uses-7}

*La vitesse à grande échelle : [Prédicats](../../benchmarks.md#predicates) dans les Bancs d'essai.*

Nommer la relation de paires de zones d'après leurs matrices DE-9IM (telles que [geo_de9im_staged](../operators/geo_de9im.md) les donne) : une aire protégée qui chevauche la zone agricole, une qui la touche seulement, une qui est à l'intérieur.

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

Les motifs sont ceux des prédicats de l'OGC : chevauche `T*T***T**` (pour deux zones), touche `F***T****` (l'un de trois motifs), est dans `T*F**F***`.

## En SQL {#in-sql}

Les mêmes fonctions dans une requête SQL, sur ce fichier :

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

Le `WHERE` écarte la route : une ligne contre un point n'est pas une paire prise en charge, et sa ligne porterait l'erreur
`st: only point x point and point x polygon here…` plutôt que d'arrêter la requête.  L'arrêt est le point testé lui-même,
et deux points égaux s'intersectent.

## Voir aussi {#see-also}

- [geo_locate](../operators/geo_locate.md), [geo_de9im_staged](../operators/geo_de9im.md)
- PostGIS [Spatial Relationships](https://postgis.net/docs/reference.html#Spatial_Relationships)
