# st_* mesures {#st_-measures}

*Fonctions*

superficies, longueurs et distances en mètres, sur l'ellipsoïde WGS 84

| En un coup d'œil | |
|---|---|
| Entrée | une géométrie (`st_area`, `st_length`, `st_perimeter`) ou deux (`st_distance`, `st_distancespheroid`, `st_dwithin`), GeoJSON ou typées |
| Sortie | float64 ; `st_dwithin` : bool |
| Unités | longitude et latitude : mètres et mètres carrés, sur l'ellipsoïde ; coordonnées projetées : les unités de la projection, dans le plan |
| Hypothèse sur les coordonnées | une coordonnée qui dépasse 360 en valeur absolue signale des coordonnées projetées ; un petit repère local qui reste sous 360 est lu en degrés |
| Cas limites | une géométrie null : l'erreur `st: null geometry` ; une géométrie vide : 0 pour la superficie, la longueur et le périmètre, l'erreur `st: empty geometry` pour une distance ; une valeur qui n'est pas une géométrie : l'erreur de `geo_typed` ; la superficie d'un point ou d'une ligne, la longueur d'un polygone : 0 |
| Limites | aucune vérification de validité : un polygone qui se recoupe peut donner, sans erreur, une superficie fausse ([Qualité des données](../../geospatial/quality.md)) |
| Voir aussi | [geo_area](../operators/geo_area.md) pour une couche, [geo_point_distance](../operators/geo_measures.md#geo_point_distance) pour mesurer chaque point par rapport à chaque polygone, [Comprendre les distances, les superficies et les unités](../../geospatial/units.md) |

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` (incluez les quatre). Les exemples s'exécutent
dans le dossier `lib/`. Les arguments acceptent une géométrie sous forme GeoJSON ou typée (voir [Types](../types.md)
et [Requêtes sur les géométries typées](../typed-geometries.md)). Les noms s'écrivent en minuscules seulement
(`st_area`, et non `ST_Area`), car les fonctions définies par l'utilisateur sont sensibles à la casse en SuperSQL.

En longitude et en latitude, les mesures sont géodésiques et s'expriment en mètres, comme avec le type `geography` de
PostGIS (`ST_Area(g::geography)`) ; elles ne se font jamais dans le plan des coordonnées ni en degrés. Les coordonnées
projetées, elles, se mesurent dans le plan (voir plus bas). Les superficies suivent l'algorithme de Karney (comme
GeographicLib) ; les longueurs et les distances entre deux points, la formule inverse de Vincenty. Sur des données
réelles, les superficies concordent avec GeographicLib à 1e-7 près. Les longueurs et les distances concordent avec
`geod` de PROJ (qui applique l'algorithme de GeographicLib) à environ 10 µm près, jusqu'à 2 800 km (voir
[geo_geodesic](geo_geodesy.md)).

**Coordonnées projetées.** Une géométrie dont une coordonnée dépasse 360 en valeur absolue est exprimée en mètres
d'une projection, comme EPSG:32198, la conique conforme de Lambert du Québec. Les fonctions la mesurent alors dans le
plan, dans l'unité de ses coordonnées, sans erreur, comme le fait PostGIS avec le type `geometry` dans ce SRID. Cette
règle vaut pour `st_area` (formule du lacet), `st_length`, `st_perimeter`, `st_distance`, `st_distancespheroid`,
`st_dwithin`, ainsi que pour `st_distancesphere`, `st_closestpoint` et `st_shortestline` (st-extra.spq). Elle vaut
aussi pour [st_azimuth et st_project](st_azimuth.md), les [fonctions de référencement
linéaire](st_linear_referencing.md), [st_linelocatepoint et st_segmentize](st_lines.md), et pour les opérateurs
[geo_area](../operators/geo_area.md), `geo_near_boxes` et [geo_point_distance](../operators/geo_measures.md#geo_point_distance).
La règle s'applique à chaque géométrie, comme pour les [prédicats point dans polygone](st_predicates.md) : une seule
coordonnée au-delà de 360 suffit (les valeurs négatives comptent, par exemple x = -500 000) et, pour deux géométries,
l'une ou l'autre suffit. En longitude et en latitude, les réponses ne changent pas. Limite connue : des coordonnées
projetées qui restent toutes sous 360 (un petit repère local) sont prises pour des degrés.

Prenons un carré de 1 km percé d'un trou de 100 m, dans EPSG:32198. Calculons sa superficie, son périmètre (trous
compris, comme dans PostGIS) et sa distance à un point situé 1 km plus à l'est :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values {type:'Polygon',coordinates:[[[-500000.,200000.],[-499000.,200000.],[-499000.,201000.],[-500000.,201000.],[-500000.,200000.]],[[-499800.,200200.],[-499700.,200200.],[-499700.,200300.],[-499800.,200300.],[-499800.,200200.]]]} | values [st_area(this), st_perimeter(this), st_distance(this, st_point(-498000., 200500.)), st_distance(this, st_point(-499750., 200250.))]"
```
```mdtest-output
[990000.,4400.,1000.,50.]
```

`st_distance` est une fonction scalaire : elle mesure la distance entre un point et un autre point, une ligne ou un
polygone, en un temps proportionnel au nombre d'arêtes. Pour mesurer chaque point d'une couche par rapport à chaque
polygone d'une autre couche, employez plutôt les opérateurs
([geo_point_distance](../operators/geo_measures.md#geo_point_distance)).

| Fonction | Renvoie |
|---|---|
| [`st_area`](#st_area) | float64 |
| [`st_length`](#st_length) | float64 |
| [`st_perimeter`](#st_perimeter) | float64 |
| [`st_distance`](#st_distance) | float64 |
| [`st_distancespheroid`](#st_distancespheroid) | float64 |
| [`st_dwithin`](#st_dwithin) | bool |

Les usages courants ci-dessous lisent un petit fichier de formes de la région de Québec, tracées à main levée : un
tronçon de la rivière Saint-Charles, un lac, un parc et des points (écoles, terrains contaminés, stations météo).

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

Renvoie la superficie d'un polygone ou d'un multipolygone en m², trous soustraits. Elle vaut 0 pour les points, les
lignes et les géométries vides ; pour une GeometryCollection, c'est la somme des superficies de ses membres. Le sens de
parcours des anneaux n'a aucune importance.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_area({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}), st_area({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]],[[-71.27,46.83],[-71.27,46.87],[-71.23,46.87],[-71.23,46.83],[-71.27,46.83]]]})]"
```
```mdtest-output
[8.478617970122528e+07,7.122038773715973e+07]
```

### Usages courants {#common-uses}

*La vitesse à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

Calculons la superficie du parc en km² :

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

Renvoie la longueur géodésique d'une ligne ou d'une multiligne, en mètres. Elle vaut 0 pour les points et les
polygones (comme avec le type `geography` de PostGIS) ; pour une GeometryCollection, c'est la somme des longueurs de
ses membres.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_length({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
13483.505248308018
```

### Usages courants {#common-uses-1}

*La vitesse à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

Calculons la longueur du tronçon de rivière, en km :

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

Renvoie la longueur des anneaux d'un polygone ou d'un multipolygone, en mètres, trous compris. Elle vaut 0 pour les
points et les lignes ; pour une GeometryCollection, c'est la somme des périmètres de ses membres.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_perimeter({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})"
```
```mdtest-output
37487.29453661264
```

### Usages courants {#common-uses-2}

*La vitesse à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

Calculons la longueur du rivage du lac, en km, et son rapport à la superficie (un rivage long pour la taille du lac
signale un contour irrégulier) :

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

Renvoie la distance en mètres entre un point et l'une des géométries suivantes : un autre point (distance
géodésique), un MultiPoint (distance à son point le plus proche), une ligne ou un polygone (0 si le point est à
l'intérieur). Employez-la pour un point à la fois. Deux lignes ou deux polygones produisent une erreur, tout comme une
GeometryCollection ou une géométrie vide.

Méthode : pour une ligne ou un polygone, la fonction cherche d'abord sur la sphère les arêtes susceptibles de porter
le point le plus proche, avec des bornes qui couvrent l'écart avec l'ellipsoïde. Elle cherche ensuite, sur
l'ellipsoïde, le point le plus proche de chacune de ces arêtes. Elle part du pied de la perpendiculaire sur la sphère,
applique une correction dans le repère de la géodésique qui mène au point, puis un pas de sécante. Elle mesure enfin
la géodésique jusqu'à ce point. Sur 5 000 points situés jusqu'à 2 100 km des polygones municipaux du Québec, la
distance concorde à 0,01 mm près avec le minimum de la géodésique calculé par force brute le long des arêtes (`geod` de
PROJ).

Coût : quelques géodésiques (Vincenty) pour chaque arête qui peut être la plus proche. Cela représente une ou deux
arêtes pour un point voisin de la géométrie, mais des dizaines pour un point situé à des centaines de kilomètres face
à une longue frontière.

Différence avec PostGIS : une arête est le segment droit qui relie ses extrémités en longitude et en latitude, alors
que PostGIS, avec le type `geography`, la traite comme une géodésique. Sur des arêtes ordinaires, les distances
concordent à 0,03 % près ; sur de très longues arêtes dans le Nord (des dizaines de kilomètres), l'écart atteint 0,8 %.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_distance(st_point(-71.2, 46.8), st_point(-71.3, 46.9)), st_distance(st_point(-71.25, 46.95), {type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})]"
```
```mdtest-output
[13481.54151419765,5558.4689215959315]
```

Mesurons maintenant la distance entre un point et une longue arête éloignée : la ville de Québec et le méridien 79,5° O
entre 46° N et 52° N (à peu près la frontière avec l'Ontario) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_distance(st_point(-71.2, 46.8), {type:'LineString',coordinates:[[-79.5,46.0],[-79.5,52.0]]})"
```
```mdtest-output
632434.9067355603
```

### Usages courants {#common-uses-3}

*La vitesse à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

**À quelle distance de la rivière se trouve chaque école ?** Les écoles les plus proches viennent en premier :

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

Identique à `st_distance`, qui calcule déjà chaque distance sur l'ellipsoïde.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_distancespheroid(st_point(-71.2, 46.8), st_point(-71.3, 46.9))"
```
```mdtest-output
13481.54151419765
```

### Usages courants {#common-uses-4}

*La vitesse à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

Calculons la distance entre les deux stations météo, en km :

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

Renvoie vrai si `st_distance(a, b) <= d` mètres.

Supposons qu'un argument soit un point et l'autre une ligne ou un polygone qui porte sa boîte englobante (le membre
`bbox` qu'ajoute [st_addbbox](st_bbox.md#st_addbbox)). La fonction agrandit cette boîte de marges prudentes ; si le
point se trouve à plus de `d` de la boîte, elle répond faux sans calculer la distance. Le résultat reste le même (voir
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

**Quels terrains contaminés se trouvent à moins de 100 m d'un cours d'eau ?** Le test porte sur chaque terrain :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT p.id, r.name FROM '$HOME/points.json' AS p CROSS JOIN '$HOME/formes.json' AS r
  WHERE p.kind = 'contaminated site' AND r.g.type = 'LineString' AND st_dwithin(st_point(p.lon, p.lat), r.g, 100)"
```
```mdtest-output
{id:3,name:"Rivière Saint-Charles"}
```

Le terrain 3 se trouve à environ 40 m de la rivière, et le terrain 4 à environ 1,3 km. Pour comparer tous les
terrains d'une couche à tous les cours d'eau, calculez les distances avec
[geo_point_distance](../operators/geo_measures.md#geo_point_distance), ou tracez une seule fois les zones tampons de
100 m avec [geo_buffer](../multi-step/geo_buffer.md).

---

Cherchons les écoles situées à moins de 500 m de la rivière, une largeur de zone tampon courante :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT p.id FROM '$HOME/points.json' AS p CROSS JOIN '$HOME/formes.json' AS r
  WHERE p.kind = 'school' AND r.g.type = 'LineString' AND st_dwithin(st_point(p.lon, p.lat), r.g, 500)"
```
```mdtest-output
{id:1}
```

## En SQL {#in-sql}

Les mêmes fonctions s'emploient dans une requête SQL. Sur ce fichier :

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

Chaque mesure donne 0 pour les types qu'elle ne mesure pas : une seule requête peut donc parcourir, sans filtre, des
lignes de types variés (c'est `st_perimeter`, et non `st_length`, qui mesure les anneaux du carré). En revanche, un 0
ne permet pas de distinguer un point d'un polygone vide. Enfin, un `g` null produit l'erreur `st: null geometry` dans
sa ligne, là où PostGIS renvoie NULL.

## Voir aussi {#see-also}

- [geo_area](../operators/geo_area.md) : la superficie d'une couche entière
- [st_azimuth, st_project](st_azimuth.md)
- PostGIS : [Measurement Functions](https://postgis.net/docs/reference.html#Measurement_Functions)
