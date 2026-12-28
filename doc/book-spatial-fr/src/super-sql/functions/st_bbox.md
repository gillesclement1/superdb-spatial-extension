# st_* rectangle englobant {#st_-bounding-box}

*Fonctions*

Les bornes d'une géométrie, en degrés

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` (incluez les quatre). Les exemples s'exécutent
dans le dossier `lib/`. Les arguments acceptent une géométrie sous forme GeoJSON ou typée (voir [Types](../types.md)
et [Requêtes sur les géométries typées](../typed-geometries.md)). Les noms s'écrivent en minuscules seulement
(`st_area`, et non `ST_Area`), car les fonctions définies par l'utilisateur sont sensibles à la casse en SuperSQL.

Le rectangle englobant est le plus petit rectangle, en longitude et en latitude, qui contient toutes les positions
de la géométrie (de tous ses membres, pour une GeometryCollection). Une géométrie vide n'a pas de rectangle
englobant : ces fonctions renvoient alors l'erreur `"st: empty geometry"`.

| Fonction | Renvoie |
|---|---|
| [`st_xmin`](#st_xmin) | float64 |
| [`st_ymin`](#st_ymin) | float64 |
| [`st_xmax`](#st_xmax) | float64 |
| [`st_ymax`](#st_ymax) | float64 |
| [`st_envelope`](#st_envelope) | Polygon \| Point |
| [`st_expand`](#st_expand) | Polygon |
| [`st_addbbox`](#st_addbbox) | geometry |
| [`st_dropbbox`](#st_dropbbox) | geometry |
| [`st_hasbbox`](#st_hasbbox) | bool |

Les usages courants ci-dessous s'appuient sur un petit fichier de géométries tracées à main levée : un lac et son
île (un trou), une municipalité formée de deux îles, une rivière et une station météo.

```mdtest-input formes.json
{"name":"Lac Saint-Charles","g":{"type":"Polygon","coordinates":[[[-71.39,46.90],[-71.37,46.90],[-71.36,46.93],[-71.38,46.94],[-71.39,46.90]],[[-71.38,46.915],[-71.375,46.915],[-71.375,46.92],[-71.38,46.92],[-71.38,46.915]]]}}
{"name":"Saint-François-de-l'Île-d'Orléans","g":{"type":"MultiPolygon","coordinates":[[[[-70.85,46.97],[-70.80,46.97],[-70.80,47.01],[-70.85,47.01],[-70.85,46.97]]],[[[-70.78,47.02],[-70.77,47.02],[-70.77,47.03],[-70.78,47.03],[-70.78,47.02]]]]}}
{"name":"Rivière Saint-Charles","g":{"type":"LineString","coordinates":[[-71.37,46.86],[-71.33,46.84],[-71.29,46.83],[-71.25,46.82],[-71.22,46.82]]}}
{"name":"Québec/Jean-Lesage station","g":{"type":"Point","coordinates":[-71.38,46.79]}}
```

## st_xmin {#st_xmin}

```
st_xmin(g geometry) -> float64
```

PostGIS : `ST_XMin(box3d)`.

La plus petite longitude.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_xmin({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
-71.3
```

### Usages courants {#common-uses}

*Performances à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

**La borne ouest de chaque géométrie**, pour trier une couche d'ouest en est :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | values {name, west:st_xmin(g)} | sort west"
```
```mdtest-output
{name:"Lac Saint-Charles",west:-71.39}
{name:"Québec/Jean-Lesage station",west:-71.38}
{name:"Rivière Saint-Charles",west:-71.37}
{name:"Saint-François-de-l'Île-d'Orléans",west:-70.85}
```

## st_ymin {#st_ymin}

```
st_ymin(g geometry) -> float64
```

PostGIS : `ST_YMin(box3d)`.

La plus petite latitude.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_ymin({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
46.8
```

### Usages courants {#common-uses-1}

*Performances à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

**Les géométries qui s'étendent au sud de 46,85°** : un filtre rapide sur le rectangle englobant, avant le test
exact :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | values {name, south:st_ymin(g) < 46.85}"
```
```mdtest-output
{name:"Lac Saint-Charles",south:false}
{name:"Saint-François-de-l'Île-d'Orléans",south:false}
{name:"Rivière Saint-Charles",south:true}
{name:"Québec/Jean-Lesage station",south:true}
```

## st_xmax {#st_xmax}

```
st_xmax(g geometry) -> float64
```

PostGIS : `ST_XMax(box3d)`.

La plus grande longitude.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_xmax({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
-71.2
```

### Usages courants {#common-uses-2}

*Performances à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

**La largeur de chaque surface**, en degrés de longitude :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | where st_dimension(g) == 2 | values {name, deg:round((st_xmax(g) - st_xmin(g)) * 1000) / 1000}"
```
```mdtest-output
{name:"Lac Saint-Charles",deg:0.03}
{name:"Saint-François-de-l'Île-d'Orléans",deg:0.08}
```

## st_ymax {#st_ymax}

```
st_ymax(g geometry) -> float64
```

PostGIS : `ST_YMax(box3d)`.

La plus grande latitude.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_ymax({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
46.85
```

### Usages courants {#common-uses-3}

*Performances à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

**L'emprise de toute la couche**, du sud au nord, pour cadrer une carte :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | aggregate s:=min(st_ymin(g)), n:=max(st_ymax(g))"
```
```mdtest-output
{s:46.79,n:47.03}
```

## st_envelope {#st_envelope}

```
st_envelope(g geometry) -> Polygon | Point
```

PostGIS : `ST_Envelope(geom)`.

Le rectangle englobant, sous forme de polygone (un point est sa propre enveloppe).

Différence avec PostGIS : l'anneau part de (xmin ymin) et passe par (xmin ymax), comme avec `ST_MakeEnvelope`.
PostGIS produit le même anneau, mais réduit un rectangle englobant dégénéré (une ligne verticale ou horizontale) à
une ligne ; l'extension renvoie toujours un polygone.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_envelope({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
{type:"Polygon",coordinates:[[[-71.3,46.8],[-71.3,46.85],[-71.2,46.85],[-71.2,46.8],[-71.3,46.8]]]}
```

### Usages courants {#common-uses-4}

*Performances à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

**Le rectangle englobant du lac**, sous forme de polygone, pour le dessiner ou pour découper une image matricielle :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | where name == 'Lac Saint-Charles' | values st_astext(st_envelope(g))"
```
```mdtest-output
"POLYGON((-71.39 46.9,-71.39 46.94,-71.36 46.94,-71.36 46.9,-71.39 46.9))"
```

## st_expand {#st_expand}

```
st_expand(g geometry, d number) -> Polygon
```

PostGIS : `ST_Expand(geom, d)`.

Le rectangle englobant, agrandi de `d` degrés de chaque côté.

Différence avec PostGIS : `d` s'exprime en degrés, comme avec le type `geometry` de PostGIS, et non en mètres.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_expand(st_point(-71.2, 46.8), 0.01)"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Polygon={coordinates:[[Position]],bbox?:BBox,foreign?:super(all)}
{coordinates:[[[-71.21000000000001,46.79],[-71.21000000000001,46.809999999999995],[-71.19,46.809999999999995],[-71.19,46.79],[-71.21000000000001,46.79]]]}::Polygon
```

### Usages courants {#common-uses-5}

*Performances à grande échelle : [Transformations](../../benchmarks.md#transformations) dans les Bancs d'essai.*

**Un rectangle de recherche de 0,01° autour de la station** (environ 1,1 km du nord au sud et 0,75 km d'est en
ouest), pour présélectionner les géométries voisines :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | where g.type == 'Point' | values st_astext(st_expand(g, 0.01))"
```
```mdtest-output
"POLYGON((-71.39 46.78,-71.39 46.8,-71.36999999999999 46.8,-71.36999999999999 46.78,-71.39 46.78))"
```

Le rectangle s'exprime en degrés : pour une distance en mètres, affinez ensuite le résultat avec
[st_dwithin](st_measures.md#st_dwithin).

## st_addbbox {#st_addbbox}

```
st_addbbox(g geometry) -> geometry
```

PostGIS : `ST_AddBBox(geometry)`.

Renvoie `g` munie de son membre `bbox`, calculé à partir de ses positions (RFC 7946, section 5 :
`[west, south, east, north]`, plus le z minimal et le z maximal si une position a un z). Une `bbox` existante est
remplacée. Une géométrie vide et un Point sont renvoyés sans `bbox`, puisqu'un point est son propre rectangle
englobant. Ajoutez la `bbox` une seule fois, au chargement de la couche (voir
[Le rectangle englobant enregistré](#the-stored-bounding-box)).

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_addbbox({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.25,46.9],[-71.3,46.8]]]})"
```
```mdtest-output
{type:"Polygon",coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.25,46.9],[-71.3,46.8]]],bbox:[-71.3,46.8,-71.2,46.9]}
```

## st_dropbbox {#st_dropbbox}

```
st_dropbbox(g geometry) -> geometry
```

PostGIS : `ST_DropBBox(geometry)`.

Renvoie `g` sans sa `bbox`.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_dropbbox({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.25,46.9],[-71.3,46.8]]],bbox:[-71.3,46.8,-71.2,46.9]})"
```
```mdtest-output
{type:"Polygon",coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.25,46.9],[-71.3,46.8]]]}
```

## st_hasbbox {#st_hasbbox}

```
st_hasbbox(g geometry) -> bool
```

PostGIS : `ST_HasBBox(geometry)`.

Indique si `g` porte une `bbox`.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_hasbbox(st_addbbox(st_point(-71.2, 46.8))), st_hasbbox(st_addbbox(st_makeenvelope(-71.3, 46.8, -71.2, 46.9)))"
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
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "
  values {ring:[unnest _st_range(73) | values st_project(st_point(-71.89, 45.40), 15000.0, (this % 72) * 5.0 * pi() / 180.0).coordinates]}
  | values {w:{type:'Polygon', coordinates:[ring]}, side:'w'}
  | join (from '../../../../data/sda/estrie.jsonl') as {q, m} on true
  | values {box_meets:st_xmin(m.geometry) <= st_xmax(q.w) and st_xmax(m.geometry) >= st_xmin(q.w)
                      and st_ymin(m.geometry) <= st_ymax(q.w) and st_ymax(m.geometry) >= st_ymin(q.w)}
  | aggregate municipalities:=count() by box_meets | sort box_meets"
```
```mdtest-output
{box_meets:false,municipalities:101}
{box_meets:true,municipalities:18}
```

Ici, le test exact entre deux polygones n'est pas une fonction scalaire (`st_intersects` accepte un point et un
polygone). La carte l'effectue sur les candidats à l'aide de la matrice DE-9IM de chaque paire
([geo_de9im_staged](../operators/geo_de9im.md), lue par `geo9_intersects`). Pour une question du type « à moins de telle
distance », `st_expand` agrandit d'abord le rectangle englobant (en degrés : un degré de latitude vaut environ 111 km,
un degré de longitude 78 km à 45,4° N), puis [st_dwithin](st_measures.md#st_dwithin) affine le résultat. Les jeux de
données préparés des opérateurs suivent la même démarche à l'échelle d'une couche : d'abord les rectangles englobants et
les cellules, ensuite les tests exacts (voir [L'indexation spatiale à la manière de l'ADM](../../spatial-indexing.md) et
[Joindre sur un prédicat spatial](../../joins.md)). Le script
[`scripts/maps/bbox-estrie.sh`](../../scripts/maps/bbox-estrie.sh) trace la carte
(`sh doc/book-spatial/src/scripts/maps/bbox-estrie.sh data map.svg` à la racine du dépôt).

## Le rectangle englobant enregistré {#the-stored-bounding-box}

Une géométrie peut porter son rectangle englobant dans le membre `bbox` défini par GeoJSON (RFC 7946, section 5), qui
correspond au champ `bbox?:BBox` des types nommés (`type BBox = [float64]`, dans `geo-types.spq`). `st_addbbox` le
calcule ; aucune autre fonction de la bibliothèque ne l'écrit. Une fois la couche chargée avec ses rectangles
englobants, les fonctions suivantes les exploitent :

| Fonctions | Paires | Calcul évité grâce au rectangle englobant |
|---|---|---|
| `st_contains`, `st_within`, `st_covers`, `st_coveredby`, `st_intersects`, `st_disjoint` | un point et un polygone | un point situé hors du rectangle est hors du polygone : aucun anneau n'est lu |
| `st_dwithin` | un point et une ligne ou un polygone | un point plus éloigné du rectangle que la distance l'est aussi de la géométrie : aucune distance n'est calculée |
| `st_xmin`, `st_ymin`, `st_xmax`, `st_ymax`, `st_envelope`, `st_expand` | une géométrie | les bornes sont lues dans le rectangle, et non dans les positions |

Pour `st_dwithin`, le rectangle englobant est agrandi de la distance, avec des marges prudentes. Un degré de latitude
compte pour 110 000 m (il ne fait jamais moins de 110 574 m). La marge en longitude se calcule sur une sphère 1 % plus
petite que le rayon moyen, à la latitude du rectangle la plus éloignée de l'équateur ; au-delà de 89° de latitude, la
longitude n'est pas testée. Ces marges s'expriment en degrés : sur des coordonnées projetées (une coordonnée au-delà de
360 ; voir [Mesures](st_measures.md)), `st_dwithin` ignore le rectangle et calcule chaque distance. Un rectangle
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
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -o $HOME/municipalities.bsup -c "
  from '$HOME/municipalities.json' | values {code, name, g:st_addbbox(g)}" &&
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  from '$HOME/schools.json' | values {...this, k:0}
  | join (from '$HOME/municipalities.bsup' | values {...this, k:0}) as {S, M} on S.k = M.k
  | where st_contains(M.g, S.p)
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
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_contains({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]],bbox:[-74,45.4,-73.5,45.7]}, st_point(-71.25, 46.85)), st_xmin({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]],bbox:[-74,45.4,-73.5,45.7]})"
```
```mdtest-output
false
-74.
```

Un rectangle englobant devient erroné dans trois cas : il a été écrit manuellement ; il provient d'un fichier dont la
`bbox` ne concorde pas avec les coordonnées ; une requête a modifié les coordonnées d'une géométrie en conservant le
reste (`{...g, coordinates:…}`). Après une telle modification, recalculez le rectangle avec `st_addbbox`, ou retirez-le
avec `st_dropbbox`. Les fonctions de la bibliothèque qui construisent une géométrie (`st_translate`, `st_affine`,
`st_snaptogrid`, `st_multi`, …) la renvoient sans rectangle englobant : leurs résultats sont exacts, mais les prédicats
relisent chaque anneau tant que `st_addbbox` n'a pas été appliquée.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values {g:st_translate(st_addbbox(st_makeenvelope(-71.3, 46.8, -71.2, 46.9)), 0.5, 0.0)} | values [st_hasbbox(g), st_hasbbox(st_addbbox(g))], st_xmin(st_addbbox(g))"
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
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT id, st_xmin(g) AS xmin, st_xmax(g) AS xmax FROM '$HOME/places.json' ORDER BY id"
```
```mdtest-output
{id:1,xmin:-71.3,xmax:-71.2}
{id:2,xmin:-71.3,xmax:-71.2}
{id:3,xmin:-71.25,xmax:-71.25}
```

Le rectangle englobant du point n'a pas de largeur (`xmin` = `xmax`), et la route a les mêmes longitudes que le carré :
deux rectangles englobants égaux n'impliquent pas deux géométries égales. Une géométrie vide produit l'erreur
`st: empty geometry` dans sa ligne, et non un null ; écartez-la d'abord avec [st_isempty](st_accessors.md#st_isempty).

## Voir aussi {#see-also}

- [geo_bbox](../functions/geo_geometry.md#geo_bbox) : le même rectangle englobant pour les polygones, en un seul enregistrement
- PostGIS : [Bounding Box Functions](https://postgis.net/docs/reference.html#Bounding_Box_Functions)
