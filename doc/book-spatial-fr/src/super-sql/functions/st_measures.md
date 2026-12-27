# st_* mesures {#st_-measures}

*Fonctions*

superficies, longueurs et distances en mètres, sur l'ellipsoïde WGS 84

| En un coup d'œil | |
|---|---|
| Entrée | une géométrie (`st_area`, `st_length`, `st_perimeter`) ou deux (`st_distance`, `st_distancespheroid`, `st_dwithin`), GeoJSON ou typées |
| Sortie | float64 ; `st_dwithin` : bool |
| Unités | longitude et latitude : mètres et mètres carrés, sur l'ellipsoïde ; coordonnées projetées : les unités de la projection, dans le plan |
| Hypothèse sur les coordonnées | une coordonnée au-delà de 360 en valeur absolue signifie des coordonnées projetées ; un petit repère local qui reste en deçà de 360 est lu en degrés |
| Cas limites | une géométrie null : l'erreur `st: null geometry` ; une géométrie vide : 0 pour la superficie, la longueur et le périmètre, l'erreur `st: empty geometry` pour une distance ; une valeur qui n'est pas une géométrie : l'erreur de `geo_typed` ; la superficie d'un point ou d'une ligne, la longueur d'un polygone : 0 |
| Limites | la validité n'est pas vérifiée : un polygone qui s'auto-intersecte peut donner une superficie fausse sans erreur ([Qualité des données](../../geospatial/quality.md)) |
| Voir aussi | [geo_area](../operators/geo_area.md) pour une couche, [geo_point_distance](../operators/geo_measures.md#geo_point_distance) pour chaque point contre chaque polygone, [Comprendre les distances, les superficies et les unités](../../geospatial/units.md) |

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` (incluez les quatre).  Les exemples s'exécutent dans le
dossier `lib/`.  Les géométries sont des valeurs GeoJSON ou typées ; l'une ou l'autre forme est acceptée en argument
(voir [Types](../types.md) et [Requêtes sur les géométries typées](../typed-geometries.md)) ; les noms s'écrivent
seulement en minuscules (`st_area`, pas `ST_Area`) : les fonctions utilisateur de SuperSQL sont sensibles à la casse.

En longitude et latitude, les mesures sont géodésiques, en mètres, comme PostGIS sur le type `geography`
(`ST_Area(g::geography)`), jamais dans le plan des coordonnées ni en degrés ; les coordonnées projetées sont mesurées dans
le plan (voir plus bas).  Les superficies suivent l'algorithme de Karney (comme GeographicLib), les longueurs et les
distances d'un point à un autre la formule inverse de Vincenty : sur des données réelles, elles concordent avec
GeographicLib à 1e-7 près (superficies) ; les longueurs et les distances concordent avec `geod` de PROJ (l'algorithme de
GeographicLib) à environ 10 µm près jusqu'à 2 800 km (voir [geo_geodesic](geo_geodesy.md)).

**Coordonnées projetées.**  Une géométrie dont une coordonnée dépasse 360 en valeur absolue (des mètres d'une projection,
comme EPSG:32198, la conique conforme de Lambert du Québec) est mesurée dans le plan, dans les unités de ses coordonnées,
sans erreur : `st_area` (la formule du lacet), `st_length`, `st_perimeter`, `st_distance`, `st_distancespheroid`,
`st_dwithin`, ainsi que `st_distancesphere`, `st_closestpoint` et `st_shortestline` (st-extra.spq), comme PostGIS sur
`geometry` dans ce SRID ; de même pour [st_azimuth et st_project](st_azimuth.md), les [fonctions de référencement
linéaire](st_linear_referencing.md), [st_linelocatepoint et st_segmentize](st_lines.md), et les opérateurs
[geo_area](../operators/geo_area.md), `geo_near_boxes` et [geo_point_distance](../operators/geo_measures.md#geo_point_distance).  La règle s'applique à chaque géométrie, comme pour les [prédicats point dans polygone](st_predicates.md) : une coordonnée au-delà
de 360 suffit (les négatives comptent, x = -500 000 par exemple), et pour deux géométries, l'une ou l'autre.  En longitude
et latitude, les réponses restent les mêmes qu'avant.  Limite connue : des coordonnées projetées qui restent toutes en
deçà de 360 (un petit repère local) sont prises pour des degrés.

Un carré de 1 km avec un trou de 100 m, dans EPSG:32198 : sa superficie, son périmètre (trous compris, comme dans
PostGIS), et un point à 1 km à l'est :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values {type:'Polygon',coordinates:[[[-500000.,200000.],[-499000.,200000.],[-499000.,201000.],[-500000.,201000.],[-500000.,200000.]],[[-499800.,200200.],[-499700.,200200.],[-499700.,200300.],[-499800.,200300.],[-499800.,200200.]]]} | values [st_area(this), st_perimeter(this), st_distance(this, st_point(-498000., 200500.)), st_distance(this, st_point(-499750., 200250.))]"
```
```mdtest-output
[990000.,4400.,1000.,50.]
```

`st_distance` est une fonction scalaire : elle traite un point contre un autre point, une ligne ou un polygone, en un temps
linéaire en nombre d'arêtes.  Pour chaque point d'une couche contre chaque polygone d'une autre, employez les opérateurs
([geo_point_distance](../operators/geo_measures.md#geo_point_distance)).

| Fonction | Renvoie |
|---|---|
| [`st_area`](#st_area) | float64 |
| [`st_length`](#st_length) | float64 |
| [`st_perimeter`](#st_perimeter) | float64 |
| [`st_distance`](#st_distance) | float64 |
| [`st_distancespheroid`](#st_distancespheroid) | float64 |
| [`st_dwithin`](#st_dwithin) | bool |

Les usages courants ci-dessous lisent un petit fichier de formes de la région de Québec, tracées grossièrement : un
tronçon de la rivière Saint-Charles, un lac, un parc, et des points (écoles, terrains contaminés, stations météo).

```mdtest-input formes.json
{"name":"Rivière Saint-Charles","g":{"type":"LineString","coordinates":[[-71.37,46.86],[-71.33,46.84],[-71.29,46.83],[-71.25,46.82],[-71.22,46.82]]}}
{"name":"Lac Saint-Charles","g":{"type":"Polygon","coordinates":[[[-71.39,46.90],[-71.37,46.90],[-71.36,46.93],[-71.38,46.94],[-71.39,46.90]]]}}
{"name":"Parc national de la Jacques-Cartier","g":{"type":"Polygon","coordinates":[[[-71.55,47.05],[-71.25,47.05],[-71.25,47.45],[-71.55,47.45],[-71.55,47.05]]]}}
```
```mdtest-input points.json
{"id":1,"kind":"school","lon":-71.30,"lat":46.835}
{"id":2,"kind":"school","lon":-71.28,"lat":46.85}
{"id":3,"kind":"contaminated site","lon":-71.2905,"lat":46.8305}
{"id":4,"kind":"contaminated site","lon":-71.26,"lat":46.835}
{"id":5,"kind":"weather station","lon":-71.39,"lat":46.79}
{"id":6,"kind":"weather station","lon":-71.18,"lat":46.80}
```

## st_area {#st_area}

```
st_area(g geometry) -> float64
```

PostGIS : `ST_Area(geog)`.

La superficie d'un polygone ou d'un multipolygone en m², trous soustraits ; 0 pour les points, les lignes et les géométries vides ; pour une GeometryCollection, la somme sur ses membres.  Le sens de parcours des anneaux n'a pas d'importance.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_area({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}), st_area({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]],[[-71.27,46.83],[-71.27,46.87],[-71.23,46.87],[-71.23,46.83],[-71.27,46.83]]]})]"
```
```mdtest-output
[8.478617970122528e+07,7.122038773715973e+07]
```

### Usages courants {#common-uses}

*La vitesse à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

La superficie du parc en km² :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | where name == 'Parc national de la Jacques-Cartier' | values {name, km2:round(st_area(g) / 1e6)}"
```
```mdtest-output
{name:"Parc national de la Jacques-Cartier",km2:1010.}
```

## st_length {#st_length}

```
st_length(g geometry) -> float64
```

PostGIS : `ST_Length(geog)`.

La longueur géodésique d'une ligne ou d'une multiligne en mètres ; 0 pour les points et les polygones (comme PostGIS sur `geography`) ; pour une GeometryCollection, la somme sur ses membres.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_length({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
13483.505248308018
```

### Usages courants {#common-uses-1}

*La vitesse à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

La longueur du tronçon de rivière, en km :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | where g.type == 'LineString' | values {name, km:round(st_length(g) / 10) / 100}"
```
```mdtest-output
{name:"Rivière Saint-Charles",km:12.56}
```

## st_perimeter {#st_perimeter}

```
st_perimeter(g geometry) -> float64
```

PostGIS : `ST_Perimeter(geog)`.

La longueur des anneaux d'un polygone ou d'un multipolygone en mètres, trous compris ; 0 pour les points et les lignes ; pour une GeometryCollection, la somme sur ses membres.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_perimeter({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})"
```
```mdtest-output
37487.29453661264
```

### Usages courants {#common-uses-2}

*La vitesse à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

Le rivage du lac, en km, et son rapport à la superficie (un long rivage pour sa taille signale un lac irrégulier) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | where name == 'Lac Saint-Charles' | values {name, shore_km:round(st_perimeter(g) / 10) / 100, m_per_ha:round(st_perimeter(g) / (st_area(g) / 1e4))}"
```
```mdtest-output
{name:"Lac Saint-Charles",shore_km:11.34,m_per_ha:18.}
```

## st_distance {#st_distance}

```
st_distance(a geometry, b geometry) -> float64
```

PostGIS : `ST_Distance(geog, geog)`.

La distance en mètres entre un point et un autre point (géodésique), un MultiPoint (son point le plus proche), une ligne ou un polygone (0 à l'intérieur).  Employez-la pour un point à la fois ; deux lignes ou deux polygones donnent une erreur, tout comme une GeometryCollection et une géométrie vide.

Méthode : pour une ligne ou un polygone, les arêtes qui peuvent porter le point le plus proche sont trouvées sur la sphère (avec des bornes qui couvrent l'ellipsoïde), puis le point le plus proche de chacune est trouvé sur l'ellipsoïde : à partir du pied de la perpendiculaire sur la sphère, une correction dans le repère de la géodésique vers le point et un pas de sécante, puis la géodésique jusqu'à ce point est mesurée.  Sur 5 000 points situés jusqu'à 2 100 km des polygones municipaux du Québec, la distance concorde à 0,01 mm près avec un minimum de la géodésique calculé par force brute (`geod` de PROJ) le long des arêtes.

Coût : quelques géodésiques (Vincenty) pour chaque arête qui peut être la plus proche : une ou deux arêtes près de la géométrie, des dizaines pour un point à des centaines de kilomètres qui fait face à une longue frontière.

Différence avec PostGIS : une arête est le segment droit entre ses extrémités en longitude et latitude (dans PostGIS, sur `geography` : une géodésique).  Sur des arêtes ordinaires, les distances concordent à 0,03 % près ; sur de très longues arêtes dans le Nord (des dizaines de kilomètres), l'écart atteint 0,8 %.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_distance(st_point(-71.2, 46.8), st_point(-71.3, 46.9)), st_distance(st_point(-71.25, 46.95), {type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})]"
```
```mdtest-output
[13481.54151419765,5558.4689215959315]
```

Un point loin d'une longue arête, ici la ville de Québec et le méridien 79,5° O entre 46° N et 52° N (à peu près la
frontière avec l'Ontario) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_distance(st_point(-71.2, 46.8), {type:'LineString',coordinates:[[-79.5,46.0],[-79.5,52.0]]})"
```
```mdtest-output
632434.9067355603
```

### Usages courants {#common-uses-3}

*La vitesse à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

À quelle distance de la rivière se trouve chaque école ?  La plus proche d'abord :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT p.id, round(st_distance(st_point(p.lon, p.lat), r.g)) AS metres
  FROM '$HOME/points.json' AS p CROSS JOIN '$HOME/formes.json' AS r
  WHERE p.kind = 'school' AND r.name = 'Rivière Saint-Charles' ORDER BY metres"
```
```mdtest-output
{id:1,metres:261.}
{id:2,metres:2350.}
```

## st_distancespheroid {#st_distancespheroid}

```
st_distancespheroid(a geometry, b geometry) -> float64
```

PostGIS : `ST_DistanceSpheroid(geom, geom)`.

Identique à `st_distance` : chaque distance est déjà calculée sur l'ellipsoïde.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_distancespheroid(st_point(-71.2, 46.8), st_point(-71.3, 46.9))"
```
```mdtest-output
13481.54151419765
```

### Usages courants {#common-uses-4}

*La vitesse à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

La distance entre les deux stations météo, en km :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  from '$HOME/points.json' | where kind == 'weather station' | collect(st_point(lon, lat))
  | values round(st_distancespheroid(this[0], this[1]) / 10) / 100"
```
```mdtest-output
16.07
```

## st_dwithin {#st_dwithin}

```
st_dwithin(a geometry, b geometry, d number) -> bool
```

PostGIS : `ST_DWithin(geog, geog, d)`.

Vrai quand `st_distance(a, b) <= d` mètres.

Quand un argument est un point et l'autre une ligne ou un polygone qui porte sa boîte englobante (le membre `bbox`, ajouté
par [st_addbbox](st_bbox.md#st_addbbox)), un point plus loin que `d` de la boîte, agrandie de marges du côté sûr, reçoit
la réponse faux sans calcul de la distance ; le résultat est le même (voir
[La boîte englobante enregistrée](st_bbox.md#the-stored-bounding-box)).

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_dwithin(st_point(-71.2, 46.8), st_point(-71.3, 46.9), 15000)"
```
```mdtest-output
true
```

### Usages courants {#common-uses-5}

*La vitesse à grande échelle : [Prédicats](../../benchmarks.md#predicates) dans les Bancs d'essai.*

**Quels terrains contaminés sont à moins de 100 m d'un cours d'eau ?**  Un test à faire pour chaque terrain :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT p.id, r.name FROM '$HOME/points.json' AS p CROSS JOIN '$HOME/formes.json' AS r
  WHERE p.kind = 'contaminated site' AND r.g.type = 'LineString' AND st_dwithin(st_point(p.lon, p.lat), r.g, 100)"
```
```mdtest-output
{id:3,name:"Rivière Saint-Charles"}
```

Le terrain 3 est à environ 40 m de la rivière, le terrain 4 à environ 1,3 km.  Pour chaque terrain d'une couche contre chaque cours d'eau, calculez les distances avec [geo_point_distance](../operators/geo_measures.md#geo_point_distance) ou tracez une fois les zones de 100 m avec [geo_buffer](../multi-step/geo_buffer.md).

---

Les écoles à moins de 500 m de la rivière, une distance de zone tampon courante :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT p.id FROM '$HOME/points.json' AS p CROSS JOIN '$HOME/formes.json' AS r
  WHERE p.kind = 'school' AND r.g.type = 'LineString' AND st_dwithin(st_point(p.lon, p.lat), r.g, 500)"
```
```mdtest-output
{id:1}
```

## En SQL {#in-sql}

Les mêmes fonctions dans une requête SQL, sur ce fichier :

```mdtest-input places.json
{"id":1,"name":"square","g":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}
{"id":2,"name":"road","g":{"type":"LineString","coordinates":[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}}
{"id":3,"name":"stop","g":{"type":"Point","coordinates":[-71.25,46.85]}}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT id, round(st_area(g)) AS m2, round(st_length(g)) AS m FROM '$HOME/places.json' ORDER BY id"
```
```mdtest-output
{id:1,m2:84786180.,m:0.}
{id:2,m2:0.,m:13484.}
{id:3,m2:0.,m:0.}
```

Chaque mesure donne 0 pour les types qu'elle ne mesure pas : une seule requête parcourt donc des lignes de types mêlés sans
filtre (les anneaux du carré sont mesurés par `st_perimeter`, pas par `st_length`).  Un 0 ne distingue pas un point d'un
polygone vide, et un `g` null donne l'erreur `st: null geometry` dans sa ligne, là où PostGIS renvoie NULL.

## Voir aussi {#see-also}

- [geo_area](../operators/geo_area.md), la superficie d'une couche entière
- [st_azimuth, st_project](st_azimuth.md)
- PostGIS [Measurement Functions](https://postgis.net/docs/reference.html#Measurement_Functions)
