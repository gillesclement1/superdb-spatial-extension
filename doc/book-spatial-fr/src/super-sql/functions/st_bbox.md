# st_* rectangle englobant {#st_-bounding-box}

*Fonctions*

Les bornes d'une géométrie, en degrés

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` (incluez les quatre). Les exemples s'exécutent
dans le dossier `lib/`. Les arguments acceptent une géométrie sous forme GeoJSON ou typée (voir [Types](../types.md)
et [Requêtes sur les géométries typées](../typed-geometries.md)). Les noms s'écrivent en minuscules seulement
(`spatial.area`, et non `ST_Area`), car les fonctions définies par l'utilisateur sont sensibles à la casse en SuperSQL.

Le rectangle englobant est le plus petit rectangle, en longitude et en latitude, qui contient toutes les positions
de la géométrie (de tous ses membres, pour une GeometryCollection). Une géométrie vide n'a pas de rectangle
englobant : ces fonctions renvoient alors l'erreur `"st: empty geometry"`.

| Fonction | Renvoie |
|---|---|
| [`spatial.xmin`](#spatialxmin) | float64 |
| [`spatial.ymin`](#spatialymin) | float64 |
| [`spatial.xmax`](#spatialxmax) | float64 |
| [`spatial.ymax`](#spatialymax) | float64 |
| [`spatial.envelope`](#spatialenvelope) | Polygon \| Point |
| [`spatial.expand`](#spatialexpand) | Polygon |
| [`spatial.addbbox`](#spatialaddbbox) | geometry |
| [`spatial.dropbbox`](#spatialdropbbox) | geometry |
| [`spatial.hasbbox`](#spatialhasbbox) | bool |

Les usages courants ci-dessous s'appuient sur un petit fichier de géométries tracées à main levée : un lac et son
île (un trou), une municipalité formée de deux îles, une rivière et une station météo.

```mdtest-input formes.json
{"name":"Lac Saint-Charles","g":{"type":"Polygon","coordinates":[[[-71.39,46.90],[-71.37,46.90],[-71.36,46.93],[-71.38,46.94],[-71.39,46.90]],[[-71.38,46.915],[-71.375,46.915],[-71.375,46.92],[-71.38,46.92],[-71.38,46.915]]]}}
{"name":"Saint-François-de-l'Île-d'Orléans","g":{"type":"MultiPolygon","coordinates":[[[[-70.85,46.97],[-70.80,46.97],[-70.80,47.01],[-70.85,47.01],[-70.85,46.97]]],[[[-70.78,47.02],[-70.77,47.02],[-70.77,47.03],[-70.78,47.03],[-70.78,47.02]]]]}}
{"name":"Rivière Saint-Charles","g":{"type":"LineString","coordinates":[[-71.37,46.86],[-71.33,46.84],[-71.29,46.83],[-71.25,46.82],[-71.22,46.82]]}}
{"name":"Québec/Jean-Lesage station","g":{"type":"Point","coordinates":[-71.38,46.79]}}
```

## spatial.xmin {#spatialxmin}

```
spatial.xmin(g geometry) -> float64
```

PostGIS : `ST_XMin(box3d)`.

La plus petite longitude.

Exemple :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.xmin({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
-71.3
```

### Usages courants {#common-uses}

*Performances à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

**La borne ouest de chaque géométrie**, pour trier une couche d'ouest en est :

```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/formes.json' | values {name, west:spatial.xmin(g)} | sort west"
```
```mdtest-output
{name:"Lac Saint-Charles",west:-71.39}
{name:"Québec/Jean-Lesage station",west:-71.38}
{name:"Rivière Saint-Charles",west:-71.37}
{name:"Saint-François-de-l'Île-d'Orléans",west:-70.85}
```

## spatial.ymin {#spatialymin}

```
spatial.ymin(g geometry) -> float64
```

PostGIS : `ST_YMin(box3d)`.

La plus petite latitude.

Exemple :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.ymin({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
46.8
```

### Usages courants {#common-uses-1}

*Performances à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

**Les géométries qui s'étendent au sud de 46,85°** : un filtre rapide sur le rectangle englobant, avant le test
exact :

```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/formes.json' | values {name, south:spatial.ymin(g) < 46.85}"
```
```mdtest-output
{name:"Lac Saint-Charles",south:false}
{name:"Saint-François-de-l'Île-d'Orléans",south:false}
{name:"Rivière Saint-Charles",south:true}
{name:"Québec/Jean-Lesage station",south:true}
```

## spatial.xmax {#spatialxmax}

```
spatial.xmax(g geometry) -> float64
```

PostGIS : `ST_XMax(box3d)`.

La plus grande longitude.

Exemple :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.xmax({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
-71.2
```

### Usages courants {#common-uses-2}

*Performances à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

**La largeur de chaque surface**, en degrés de longitude :

```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/formes.json' | where spatial.dimension(g) == 2 | values {name, deg:round((spatial.xmax(g) - spatial.xmin(g)) * 1000) / 1000}"
```
```mdtest-output
{name:"Lac Saint-Charles",deg:0.03}
{name:"Saint-François-de-l'Île-d'Orléans",deg:0.08}
```

## spatial.ymax {#spatialymax}

```
spatial.ymax(g geometry) -> float64
```

PostGIS : `ST_YMax(box3d)`.

La plus grande latitude.

Exemple :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.ymax({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
46.85
```

### Usages courants {#common-uses-3}

*Performances à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

**L'emprise de toute la couche**, du sud au nord, pour cadrer une carte :

```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/formes.json' | aggregate s:=min(spatial.ymin(g)), n:=max(spatial.ymax(g))"
```
```mdtest-output
{s:46.79,n:47.03}
```

## spatial.envelope {#spatialenvelope}

```
spatial.envelope(g geometry) -> Polygon | Point
```

PostGIS : `ST_Envelope(geom)`.

Le rectangle englobant, sous forme de polygone (un point est sa propre enveloppe).

Différence avec PostGIS : l'anneau part de (xmin ymin) et passe par (xmin ymax), comme avec `ST_MakeEnvelope`.
PostGIS produit le même anneau, mais réduit un rectangle englobant dégénéré (une ligne verticale ou horizontale) à
une ligne ; l'extension renvoie toujours un polygone.

Exemple :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.envelope({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
{type:"Polygon",coordinates:[[[-71.3,46.8],[-71.3,46.85],[-71.2,46.85],[-71.2,46.8],[-71.3,46.8]]]}
```

### Usages courants {#common-uses-4}

*Performances à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

**Le rectangle englobant du lac**, sous forme de polygone, pour le dessiner ou pour découper une image matricielle :

```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/formes.json' | where name == 'Lac Saint-Charles' | values spatial.astext(spatial.envelope(g))"
```
```mdtest-output
"POLYGON((-71.39 46.9,-71.39 46.94,-71.36 46.94,-71.36 46.9,-71.39 46.9))"
```

## spatial.expand {#spatialexpand}

```
spatial.expand(g geometry, d number) -> Polygon
```

PostGIS : `ST_Expand(geom, d)`.

Le rectangle englobant, agrandi de `d` degrés de chaque côté.

Différence avec PostGIS : `d` s'exprime en degrés, comme avec le type `geometry` de PostGIS, et non en mètres.

Exemple :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.expand(spatial.point(-71.2, 46.8), 0.01)"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Polygon"={coordinates:[["spatial.Position"]],bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[[[-71.21000000000001,46.79],[-71.21000000000001,46.809999999999995],[-71.19,46.809999999999995],[-71.19,46.79],[-71.21000000000001,46.79]]]}::spatial.Polygon
```

### Usages courants {#common-uses-5}

*Performances à grande échelle : [Transformations](../../benchmarks.md#transformations) dans les Bancs d'essai.*

**Un rectangle de recherche de 0,01° autour de la station** (environ 1,1 km du nord au sud et 0,75 km d'est en
ouest), pour présélectionner les géométries voisines :

```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/formes.json' | where g.type == 'Point' | values spatial.astext(spatial.expand(g, 0.01))"
```
```mdtest-output
"POLYGON((-71.39 46.78,-71.39 46.8,-71.36999999999999 46.8,-71.36999999999999 46.78,-71.39 46.78))"
```

Le rectangle s'exprime en degrés : pour une distance en mètres, affinez ensuite le résultat avec
[spatial.dwithin](st_measures.md#spatialdwithin).

## spatial.addbbox {#spatialaddbbox}

```
spatial.addbbox(g geometry) -> geometry
```

PostGIS : `ST_AddBBox(geometry)`.

Renvoie `g` munie de son membre `bbox`, calculé à partir de ses positions (RFC 7946, section 5 :
`[west, south, east, north]`, plus le z minimal et le z maximal si une position a un z). Une `bbox` existante est
remplacée. Une géométrie vide et un Point sont renvoyés sans `bbox`, puisqu'un point est son propre rectangle
englobant. Ajoutez la `bbox` une seule fois, au chargement de la couche (voir
[Le rectangle englobant enregistré](#the-stored-bounding-box)).

Exemple :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.addbbox({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.25,46.9],[-71.3,46.8]]]})"
```
```mdtest-output
{type:"Polygon",coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.25,46.9],[-71.3,46.8]]],bbox:[-71.3,46.8,-71.2,46.9]}
```

## spatial.dropbbox {#spatialdropbbox}

```
spatial.dropbbox(g geometry) -> geometry
```

PostGIS : `ST_DropBBox(geometry)`.

Renvoie `g` sans sa `bbox`.

Exemple :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.dropbbox({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.25,46.9],[-71.3,46.8]]],bbox:[-71.3,46.8,-71.2,46.9]})"
```
```mdtest-output
{type:"Polygon",coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.25,46.9],[-71.3,46.8]]]}
```

## spatial.hasbbox {#spatialhasbbox}

```
spatial.hasbbox(g geometry) -> bool
```

PostGIS : `ST_HasBBox(geometry)`.

Indique si `g` porte une `bbox`.

Exemple :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.hasbbox(spatial.addbbox(spatial.point(-71.2, 46.8))), spatial.hasbbox(spatial.addbbox(spatial.makeenvelope(-71.3, 46.8, -71.2, 46.9)))"
```
```mdtest-output
false
true
```

## Filtrer par rectangle englobant, puis affiner {#filter-by-box-then-refine}

Voici la première étape d'un filtrage par rectangles englobants : parmi les municipalités de l'Estrie de l'extrait
`data/`, celles dont le rectangle englobant intersecte celui d'un disque de 15 km centré sur Sherbrooke. La page
[Rectangles englobants, index et jointures spatiales](../../geospatial/boxes.md) explique l'intérêt de filtrer d'abord par rectangle
englobant et présente la carte de cet exemple.

```mdtest-command dir=lib
super -s -c "import spatial
  values {ring:[unnest spatial._st_range(73) | values spatial.project(spatial.point(-71.89, 45.40), 15000.0, (this % 72) * 5.0 * pi() / 180.0).coordinates]}
  | values {w:{type:'Polygon', coordinates:[ring]}, side:'w'}
  | join (from '../../../../data/sda/estrie.jsonl') as {q, m} on true
  | values {box_meets:spatial.xmin(m.geometry) <= spatial.xmax(q.w) and spatial.xmax(m.geometry) >= spatial.xmin(q.w)
                      and spatial.ymin(m.geometry) <= spatial.ymax(q.w) and spatial.ymax(m.geometry) >= spatial.ymin(q.w)}
  | aggregate municipalities:=count() by box_meets | sort box_meets"
```
```mdtest-output
{box_meets:false,municipalities:101}
{box_meets:true,municipalities:18}
```

Ici, le test exact entre deux polygones n'est pas une fonction scalaire (`spatial.intersects` accepte un point et un
polygone). La carte l'effectue sur les candidats à l'aide de la matrice DE-9IM de chaque paire
([spatial.de9im_staged](../operators/geo_de9im.md), lue par `spatial.im_intersects`). Pour une question du type « à moins de telle
distance », `spatial.expand` agrandit d'abord le rectangle englobant (en degrés : un degré de latitude vaut environ 111 km,
un degré de longitude 78 km à 45,4° N), puis [spatial.dwithin](st_measures.md#spatialdwithin) affine le résultat. Les jeux de
données préparés des opérateurs suivent la même démarche à l'échelle d'une couche : d'abord les rectangles englobants et
les cellules, ensuite les tests exacts (voir [L'indexation spatiale à la manière de l'ADM](../../spatial-indexing.md) et
[Joindre sur un prédicat spatial](../../joins.md)). Le script
[`scripts/maps/bbox-estrie.sh`](../../scripts/maps/bbox-estrie.sh) trace la carte
(`sh doc/book-spatial/src/scripts/maps/bbox-estrie.sh data map.svg` à la racine du dépôt).

## Le rectangle englobant enregistré {#the-stored-bounding-box}

Une géométrie peut porter son rectangle englobant dans le membre `bbox` défini par GeoJSON (RFC 7946, section 5), qui
correspond au champ `bbox?:BBox` des types nommés (`type BBox = [float64]`, dans `geo-types.spq`). `spatial.addbbox` le
calcule ; aucune autre fonction de la bibliothèque ne l'écrit. Une fois la couche chargée avec ses rectangles
englobants, les fonctions suivantes les exploitent :

| Fonctions | Paires | Calcul évité grâce au rectangle englobant |
|---|---|---|
| `spatial.contains`, `spatial.within`, `spatial.covers`, `spatial.coveredby`, `spatial.intersects`, `spatial.disjoint` | un point et un polygone | un point situé hors du rectangle est hors du polygone : aucun anneau n'est lu |
| `spatial.dwithin` | un point et une ligne ou un polygone | un point plus éloigné du rectangle que la distance l'est aussi de la géométrie : aucune distance n'est calculée |
| `spatial.xmin`, `spatial.ymin`, `spatial.xmax`, `spatial.ymax`, `spatial.envelope`, `spatial.expand` | une géométrie | les bornes sont lues dans le rectangle, et non dans les positions |

Pour `spatial.dwithin`, le rectangle englobant est agrandi de la distance, avec des marges prudentes. Un degré de latitude
compte pour 110 000 m (il ne fait jamais moins de 110 574 m). La marge en longitude se calcule sur une sphère 1 % plus
petite que le rayon moyen, à la latitude du rectangle la plus éloignée de l'équateur ; au-delà de 89° de latitude, la
longitude n'est pas testée. Ces marges s'expriment en degrés : sur des coordonnées projetées (une coordonnée au-delà de
360 ; voir [Mesures](st_measures.md)), `spatial.dwithin` ignore le rectangle et calcule chaque distance. Un rectangle
englobant dont la borne ouest est supérieure à la borne est traverse l'antiméridien (RFC 7946, section 5.2), et les
fonctions l'interprètent comme tel.

Les résultats restent identiques, erreurs comprises. `validation/bbox/validate.sh` compare 16 200 paires sur les
prédicats, avec et sans rectangle englobant, sous les deux formes (GeoJSON et typée) ; le jeu couvre les frontières, les
trous, les lignes, les géométries vides, les collections, un polygone à 180° et un point près d'un pôle. Seul le temps
d'exécution change : de 2,15 s à 0,03 s pour 50 000 points situés hors du rectangle englobant de Montréal (voir [Bancs
d'essai](../../benchmarks.md#bbox)).

L'exemple suivant charge une couche de municipalités (contours simplifiés pour l'exemple) avec leurs rectangles
englobants, puis recherche les écoles de chacune :

```mdtest-input municipalities.json
{"code":"A","name":"Lakeside","g":{"type":"Polygon","coordinates":[[[-71.30,46.80],[-71.20,46.80],[-71.20,46.90],[-71.30,46.90],[-71.30,46.80]]]}}
{"code":"B","name":"Riverbend","g":{"type":"Polygon","coordinates":[[[-71.20,46.80],[-71.05,46.80],[-71.10,46.95],[-71.20,46.90],[-71.20,46.80]]]}}
```
```mdtest-input schools.json
{"sid":1,"p":{"type":"Point","coordinates":[-71.25,46.85]}}
{"sid":2,"p":{"type":"Point","coordinates":[-71.12,46.86]}}
{"sid":3,"p":{"type":"Point","coordinates":[-70.50,46.50]}}
```

```mdtest-command dir=lib
super -o $HOME/municipalities.bsup -c "import spatial
  from '$HOME/municipalities.json' | values {code, name, g:spatial.addbbox(g)}" &&
super -s -c "import spatial
  from '$HOME/schools.json' | values {...this, k:0}
  | join (from '$HOME/municipalities.bsup' | values {...this, k:0}) as {S, M} on S.k = M.k
  | where spatial.contains(M.g, S.p)
  | values {sid:S.sid, code:M.code}
  | sort sid"
```
```mdtest-output
{sid:1,code:"A"}
{sid:2,code:"B"}
```

La jointure apparie chaque école à chaque municipalité (une boucle imbriquée ; voir
[Joindre sur un prédicat spatial](../../joins.md)). L'école 3 se trouve hors des deux rectangles englobants :
quatre comparaisons suffisent à rejeter ses deux paires, sans test d'appartenance du point au polygone. Les écoles 1
et 2 ne sont testées qu'avec les municipalités dont le rectangle englobant les contient.

### Le rectangle englobant fait foi {#the-box-is-trusted}

Les fonctions font confiance au rectangle englobant enregistré, comme PostGIS à celui qu'il conserve en cache : elles
ne le vérifient pas. Un rectangle englobant qui ne contient pas sa géométrie produit des résultats erronés. Dans
l'exemple suivant, le rectangle place le polygone près de Montréal, et le point situé au milieu du carré est déclaré
hors du polygone :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.contains({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]],bbox:[-74,45.4,-73.5,45.7]}, spatial.point(-71.25, 46.85)), spatial.xmin({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]],bbox:[-74,45.4,-73.5,45.7]})"
```
```mdtest-output
false
-74.
```

Un rectangle englobant devient erroné dans trois cas : il a été écrit manuellement ; il provient d'un fichier dont la
`bbox` ne concorde pas avec les coordonnées ; une requête a modifié les coordonnées d'une géométrie en conservant le
reste (`{...g, coordinates:…}`). Après une telle modification, recalculez le rectangle avec `spatial.addbbox`, ou retirez-le
avec `spatial.dropbbox`. Les fonctions de la bibliothèque qui construisent une géométrie (`spatial.translate`, `spatial.affine`,
`spatial.snaptogrid`, `spatial.multi`, …) la renvoient sans rectangle englobant : leurs résultats sont exacts, mais les prédicats
relisent chaque anneau tant que `spatial.addbbox` n'a pas été appliquée.

```mdtest-command dir=lib
super -s -c "import spatial values {g:spatial.translate(spatial.addbbox(spatial.makeenvelope(-71.3, 46.8, -71.2, 46.9)), 0.5, 0.0)} | values [spatial.hasbbox(g), spatial.hasbbox(spatial.addbbox(g))], spatial.xmin(spatial.addbbox(g))"
```
```mdtest-output
[false,true]
-70.8
```

## En SQL {#in-sql}

Les mêmes fonctions s'emploient dans une requête SQL. Sur ce fichier :

```mdtest-input places.json
{"id":1,"name":"square","g":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}
{"id":2,"name":"road","g":{"type":"LineString","coordinates":[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}}
{"id":3,"name":"stop","g":{"type":"Point","coordinates":[-71.25,46.85]}}
```

```mdtest-command dir=lib
super -static -s -c "import spatial
  SELECT id, spatial.xmin(g) AS xmin, spatial.xmax(g) AS xmax FROM '$HOME/places.json' ORDER BY id"
```
```mdtest-output
{id:1,xmin:-71.3,xmax:-71.2}
{id:2,xmin:-71.3,xmax:-71.2}
{id:3,xmin:-71.25,xmax:-71.25}
```

Le rectangle englobant du point n'a pas de largeur (`xmin` = `xmax`), et la route a les mêmes longitudes que le carré :
deux rectangles englobants égaux n'impliquent pas deux géométries égales. Une géométrie vide produit l'erreur
`st: empty geometry` dans sa ligne, et non un null ; écartez-la d'abord avec [spatial.isempty](st_accessors.md#spatialisempty).

## Voir aussi {#see-also}

- [spatial.bbox](../functions/geo_geometry.md#geo_bbox) : le même rectangle englobant pour les polygones, en un seul enregistrement
- PostGIS : [Bounding Box Functions](https://postgis.net/docs/reference.html#Bounding_Box_Functions)
