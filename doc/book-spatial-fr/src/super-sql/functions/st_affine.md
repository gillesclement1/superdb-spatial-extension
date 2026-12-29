# Affinités, grille et découpage st_* {#st_-affine-transformations-grid-clip}

*Fonctions*

Déplacer, mettre à l'échelle, faire pivoter, aligner sur une grille, découper selon un rectangle

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq` (incluez les cinq). Les exemples
s'exécutent dans le dossier `lib/`.

Ces fonctions opèrent dans le plan des coordonnées, et dans leurs unités : des degrés pour la longitude et la
latitude (comme PostGIS sur le type `geometry` en 4326), des mètres pour une projection comme la conique conforme de
Lambert du Québec. Un degré ne correspond pas à une distance fixe : un degré de latitude mesure environ 111 km, un
degré de longitude environ 76 km à 46,8° N, et moins encore plus au nord. Chaque fonction réécrit toutes les positions
(voir les mesures dans les [Bancs d'essai](../../benchmarks.md#transformations)) et renvoie la géométrie sans rectangle
englobant. Pour en enregistrer un nouveau, appliquez [spatial.addbbox](st_bbox.md#spatialaddbbox) au résultat (voir
[Le rectangle englobant fait foi](st_bbox.md#the-box-is-trusted)).

| Fonction | Renvoie |
|---|---|
| [`spatial.snaptogrid`](#spatialsnaptogrid) | geometry |
| [`spatial.translate`](#spatialtranslate) | geometry |
| [`spatial.scale`](#spatialscale) | geometry |
| [`spatial.rotate`](#spatialrotate) | geometry |
| [`spatial.affine`](#spatialaffine) | geometry |
| [`spatial.clipbybox2d`](#spatialclipbybox2d) | geometry |

## spatial.snaptogrid {#spatialsnaptogrid}

```
spatial.snaptogrid(g geometry, size float64) -> geometry
spatial.snaptogrid_xy(g geometry, sizex float64, sizey float64) -> geometry
spatial.snaptogrid_origin(g geometry, originx float64, originy float64, sizex float64, sizey float64) -> geometry
```

PostGIS : `ST_SnapToGrid` (ses trois formes).

Chaque position est arrondie à la grille (à la valeur paire la plus proche, comme dans PostGIS), puis les positions
répétées sont retirées. `size` s'exprime dans les unités des coordonnées (0,0001 degré correspond à environ 11 m du nord
au sud). Cette opération réduit la précision de la géométrie : elle peut déplacer des arêtes, fusionner des sommets et
effacer de petites entités (voir l'exemple ci-dessous). Une ligne réduite à moins de 2 positions est supprimée, de
même qu'un anneau réduit à moins de 4 positions (la suppression d'un anneau extérieur entraîne celle de son
polygone) ; un résultat vide conserve son type. Une taille de 0 laisse l'axe concerné inchangé.

```mdtest-command dir=lib
super -s -c "import spatial values spatial.snaptogrid({type:'LineString',coordinates:[[1.1,1.1],[1.2,1.2],[2.5,2.5],[3.5,3.5]]}, 1.0), spatial.snaptogrid({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, 1.0)"
```
```mdtest-output
{type:"LineString",coordinates:[[1.,1.],[2.,2.],[4.,4.]]}
{type:"Polygon",coordinates:[]}
```

1,1 et 1,2 s'arrondissent tous deux à 1 ; la position répétée est donc retirée. 2,5 s'arrondit à 2 et 3,5 à 4 (à la
valeur paire la plus proche). Chaque position du carré de 0,1 degré s'arrondit à (-71 ; 47) : son anneau dégénère
et le polygone est retiré. Une grille plus grossière qu'une entité géographique efface cette entité.

## spatial.translate {#spatialtranslate}

```
spatial.translate(g geometry, dx float64, dy float64) -> geometry
```

PostGIS : `ST_Translate(geom, deltax, deltay)`.

Chaque position est déplacée de (dx ; dy), dans les unités des coordonnées. En longitude et en latitude, il s'agit de
degrés : 0,01 correspond donc à environ 760 m d'est en ouest et à 1,1 km du nord au sud à 46,8° N. Pour un déplacement
en mètres, employez [spatial.project](st_azimuth.md) sur un point, ou projetez d'abord la géométrie
([spatial.transform](st_transform.md)).

```mdtest-command dir=lib
super -s -c "import spatial values spatial.translate(spatial.point(-71.2, 46.8), 0.5, -0.25)"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Point"={coordinates:"spatial.Position",bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[-70.7,46.55]}::spatial.Point
```

## spatial.scale {#spatialscale}

```
spatial.scale(g geometry, sx float64, sy float64) -> geometry
```

PostGIS : `ST_Scale(geom, XFactor, YFactor)`.

Chaque position est multipliée par (sx ; sy), par rapport à l'origine (0 ; 0).

```mdtest-command dir=lib
super -s -c "import spatial values spatial.scale({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, 2.0, 0.5)"
```
```mdtest-output
{type:"LineString",coordinates:[[-142.6,23.4],[-142.5,23.425],[-142.4,23.4]]}
```

## spatial.rotate {#spatialrotate}

```
spatial.rotate(g geometry, angle float64) -> geometry
spatial.rotate_origin(g geometry, angle float64, x0 float64, y0 float64) -> geometry
```

PostGIS : `ST_Rotate(geom, rotRadians)`, `ST_Rotate(geom, rotRadians, x0, y0)`.

Fait pivoter la géométrie de `angle` radians dans le sens antihoraire, autour de (0 ; 0) ou de (x0 ; y0).
[spatial.azimuth et spatial.project](st_azimuth.md) mesurent les angles dans le sens horaire à partir du nord ; `spatial.rotate`, au
contraire, pivote dans le sens antihoraire, comme `ST_Rotate` de PostGIS. Pour une rotation dans le sens horaire,
passez un angle négatif.

```mdtest-command dir=lib
super -s -c "import spatial values spatial.rotate_origin(spatial.point(-71.2, 46.8), pi() / 2.0, -71.3, 46.8)"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Point"={coordinates:"spatial.Position",bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[-71.30000000000001,46.89999999999999]}::spatial.Point
```

La réponse exacte est (-71,3 ; 46,9) ; les derniers chiffres résultent du calcul en virgule flottante (cos(π/2) vaut
6e-17, et non 0, et -71,2 − (-71,3) ne vaut pas exactement 0,1). Arrondissez les positions, ou alignez-les avec
`spatial.snaptogrid`, avant de les comparer.

## spatial.affine {#spatialaffine}

```
spatial.affine(g geometry, a, b, d, e, xoff, yoff float64) -> geometry
```

PostGIS : `ST_Affine(geom, a, b, d, e, xoff, yoff)`.

Applique x' = a x + b y + xoff et y' = d x + e y + yoff à chaque position (la forme 2D ; une altitude est conservée).

```mdtest-command dir=lib
super -s -c "import spatial values spatial.affine(spatial.point(1, 2), 2.0, 0.0, 0.0, 3.0, 10.0, 20.0)"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Point"={coordinates:"spatial.Position",bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[12.,26.]}::spatial.Point
```

## spatial.clipbybox2d {#spatialclipbybox2d}

```
spatial.clipbybox2d(g geometry, box {xmin, ymin, xmax, ymax} | geometry) -> geometry
```

PostGIS : `ST_ClipByBox2D(geom, box)`.

Renvoie la partie de `g` située dans le rectangle, fourni sous forme d'enregistrement ou au moyen d'une
géométrie dont la fonction prend le rectangle englobant.
- Polygones : l'algorithme de Sutherland–Hodgman découpe chaque anneau. Comme dans PostGIS, le résultat peut être
  non valide (des arêtes longent le rectangle là où un polygone concave en sort puis y revient), mais sa superficie est
exacte.
- Lignes : les morceaux situés à l'intérieur (une `MultiLineString` s'il y en a plusieurs).
- Points : ceux qui se trouvent dans le rectangle, bords compris.

```mdtest-command dir=lib
super -s -c "import spatial values spatial.clipbybox2d({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, {xmin:-71.25, ymin:46.85, xmax:-71.0, ymax:47.0})"
```
```mdtest-output
{type:"Polygon",coordinates:[[[-71.2,46.9],[-71.25,46.9],[-71.25,46.85],[-71.2,46.85],[-71.2,46.9]]]}
```

```mdtest-command dir=lib
super -s -c "import spatial values spatial.clipbybox2d({type:'LineString',coordinates:[[-71.3,46.85],[-71.1,46.85],[-71.1,46.86],[-71.3,46.86]]}, spatial.makeenvelope(-71.25, 46.8, -71.2, 46.9))"
```
```mdtest-output
{type:"MultiLineString",coordinates:[[[-71.25,46.85],[-71.2,46.85]],[[-71.2,46.86],[-71.25,46.86]]]}
```
