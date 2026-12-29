# st_* éditeurs {#st_-editors}

*Fonctions*

Modifier les positions d'une géométrie

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` (incluez les quatre). Les exemples s'exécutent
dans le dossier `lib/`. Les arguments acceptent une géométrie sous forme GeoJSON ou typée (voir [Types](../types.md)
et [Requêtes sur les géométries typées](../typed-geometries.md)). Les noms s'écrivent en minuscules seulement
(`spatial.area`, et non `ST_Area`), car les fonctions définies par l'utilisateur sont sensibles à la casse en SuperSQL.

Ces fonctions renvoient une nouvelle géométrie du même type.

| Fonction | Renvoie |
|---|---|
| [`spatial.force2d`](#spatialforce2d) | geometry |
| [`spatial.flipcoordinates`](#spatialflipcoordinates) | geometry |
| [`spatial.reverse_geom`](#spatialreverse_geom) | geometry |

## spatial.force2d {#spatialforce2d}

```
spatial.force2d(g geometry) -> geometry
```

PostGIS : `ST_Force2D(geom)`.

Retire la troisième valeur (l'altitude) de chaque position qui en comporte une. Une GeometryCollection est traitée
membre par membre.

Exemple :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.force2d({type:'LineString',coordinates:[[-71.3,46.8,120.],[-71.2,46.9,80.]]})"
```
```mdtest-output
{type:"LineString",coordinates:[[-71.3,46.8],[-71.2,46.9]]}
```

## spatial.flipcoordinates {#spatialflipcoordinates}

```
spatial.flipcoordinates(g geometry) -> geometry
```

PostGIS : `ST_FlipCoordinates(geom)`.

Permute x et y dans chaque position : (latitude, longitude) devient (longitude, latitude). Une GeometryCollection est
traitée membre par membre. Employez cette fonction pour corriger des données écrites dans l'ordre inverse. Elle ne
change pas de système de référence de coordonnées : les deux nombres sont permutés, sans aucune projection (pour
projeter, voir [spatial.transform](st_transform.md)).

Exemple :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.flipcoordinates(spatial.point(46.8, -71.2))"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Point"={coordinates:"spatial.Position",bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[-71.2,46.8]}::spatial.Point
```

## spatial.reverse_geom {#spatialreverse_geom}

```
spatial.reverse_geom(g geometry) -> geometry
```

PostGIS : `ST_Reverse(geom)`.

Inverse l'ordre des positions de chaque ligne et de chaque anneau. Les points sont renvoyés tels quels, et une
GeometryCollection est traitée membre par membre.

Exemple :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.reverse_geom({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
{type:"LineString",coordinates:[[-71.2,46.8],[-71.25,46.85],[-71.3,46.8]]}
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
  SELECT id, spatial.reverse_geom(g).coordinates AS reversed FROM '$HOME/places.json' WHERE id = 2"
```
```mdtest-output
{id:2,reversed:[[-71.2,46.8],[-71.25,46.85],[-71.3,46.8]]}
```

Seul l'ordre des positions change : la longueur et le tracé restent les mêmes. Appliquée au carré (id 1), la
fonction orienterait l'anneau dans le sens horaire, à l'encontre du sens de parcours que prescrit la RFC 7946 (anneaux
extérieurs dans le sens antihoraire).

## Voir aussi {#see-also}

- PostGIS : [Geometry Editors](https://postgis.net/docs/reference.html#Geometry_Editors)
