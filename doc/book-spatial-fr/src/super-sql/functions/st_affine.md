# Affinités, grille et découpage st_* {#st_-affine-transformations-grid-clip}

*Fonctions*

Déplacer, mettre à l'échelle, faire pivoter, aligner sur une grille, découper par une boîte

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq` (incluez les cinq). Les exemples
s'exécutent dans le dossier `lib/`.

Ces fonctions travaillent dans le plan des coordonnées, et dans leurs unités : des degrés pour la longitude et la
latitude (comme PostGIS sur le type `geometry` en 4326), des mètres pour une projection comme la conique conforme de
Lambert du Québec. Un degré ne correspond pas à une distance fixe : un degré de latitude fait environ 111 km, un degré
de longitude environ 76 km à 46,8° N, et moins encore plus au nord. Chaque fonction réécrit toutes les positions
(voir les mesures dans les [Bancs d'essai](../../benchmarks.md#transformations)) et renvoie la géométrie sans boîte
englobante. Pour en enregistrer une nouvelle, appliquez [st_addbbox](st_bbox.md#st_addbbox) au résultat (voir
[La boîte fait foi](st_bbox.md#the-box-is-trusted)).

| Fonction | Renvoie |
|---|---|
| [`st_snaptogrid`](#st_snaptogrid) | geometry |
| [`st_translate`](#st_translate) | geometry |
| [`st_scale`](#st_scale) | geometry |
| [`st_rotate`](#st_rotate) | geometry |
| [`st_affine`](#st_affine) | geometry |
| [`st_clipbybox2d`](#st_clipbybox2d) | geometry |

## st_snaptogrid {#st_snaptogrid}

```
st_snaptogrid(g geometry, size float64) -> geometry
st_snaptogrid_xy(g geometry, sizex float64, sizey float64) -> geometry
st_snaptogrid_origin(g geometry, originx float64, originy float64, sizex float64, sizey float64) -> geometry
```

PostGIS : `ST_SnapToGrid` (ses trois formes).

Chaque position est arrondie à la grille (à la valeur paire la plus proche, comme dans PostGIS), puis les positions
répétées sont retirées. `size` s'exprime dans les unités des coordonnées (0,0001 degré fait environ 11 m du nord au
sud). Cette opération réduit la précision de la géométrie : elle peut déplacer des arêtes, fusionner des sommets et
effacer de petites entités (voir l'exemple ci-dessous). Une ligne réduite à moins de 2 positions disparaît, de même
qu'un anneau réduit à moins de 4 positions (un anneau extérieur emporte son polygone) ; un résultat vide garde son
type. Une taille de 0 laisse l'axe concerné intact.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_snaptogrid({type:'LineString',coordinates:[[1.1,1.1],[1.2,1.2],[2.5,2.5],[3.5,3.5]]}, 1.0), st_snaptogrid({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, 1.0)"
```
```mdtest-output
{type:"LineString",coordinates:[[1.,1.],[2.,2.],[4.,4.]]}
{type:"Polygon",coordinates:[]}
```

1,1 et 1,2 s'arrondissent tous deux à 1 ; la position répétée est donc retirée. 2,5 s'arrondit à 2 et 3,5 à 4 (à la
valeur paire la plus proche). Chaque position du carré de 0,1 degré s'arrondit à (-71 ; 47) : son anneau s'effondre
et le polygone est retiré. Une grille plus grossière qu'une entité efface cette entité.

## st_translate {#st_translate}

```
st_translate(g geometry, dx float64, dy float64) -> geometry
```

PostGIS : `ST_Translate(geom, deltax, deltay)`.

Chaque position est déplacée de (dx ; dy), dans les unités des coordonnées. En longitude et en latitude, ce sont des
degrés : 0,01 fait donc environ 760 m d'est en ouest et 1,1 km du nord au sud à 46,8° N. Pour un déplacement en
mètres, employez [st_project](st_azimuth.md) sur un point, ou projetez d'abord la géométrie
([st_transform](st_transform.md)).

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_translate(st_point(-71.2, 46.8), 0.5, -0.25)"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[-70.7,46.55]}::Point
```

## st_scale {#st_scale}

```
st_scale(g geometry, sx float64, sy float64) -> geometry
```

PostGIS : `ST_Scale(geom, XFactor, YFactor)`.

Chaque position est multipliée par (sx ; sy), par rapport à l'origine (0 ; 0).

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_scale({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, 2.0, 0.5)"
```
```mdtest-output
{type:"LineString",coordinates:[[-142.6,23.4],[-142.5,23.425],[-142.4,23.4]]}
```

## st_rotate {#st_rotate}

```
st_rotate(g geometry, angle float64) -> geometry
st_rotate_origin(g geometry, angle float64, x0 float64, y0 float64) -> geometry
```

PostGIS : `ST_Rotate(geom, rotRadians)`, `ST_Rotate(geom, rotRadians, x0, y0)`.

Fait tourner la géométrie de `angle` radians dans le sens antihoraire, autour de (0 ; 0) ou de (x0 ; y0).
[st_azimuth et st_project](st_azimuth.md) mesurent les angles dans le sens horaire à partir du nord ; `st_rotate`, au
contraire, tourne dans le sens antihoraire, comme `ST_Rotate` de PostGIS. Pour tourner dans le sens horaire, passez
un angle négatif.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_rotate_origin(st_point(-71.2, 46.8), pi() / 2.0, -71.3, 46.8)"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[-71.30000000000001,46.89999999999999]}::Point
```

La réponse exacte est (-71,3 ; 46,9) ; les derniers chiffres viennent du calcul en virgule flottante (cos(π/2) vaut
6e-17, et non 0, et -71,2 − (-71,3) ne vaut pas exactement 0,1). Arrondissez les positions, ou alignez-les avec
`st_snaptogrid`, avant de les comparer.

## st_affine {#st_affine}

```
st_affine(g geometry, a, b, d, e, xoff, yoff float64) -> geometry
```

PostGIS : `ST_Affine(geom, a, b, d, e, xoff, yoff)`.

Applique x' = a x + b y + xoff et y' = d x + e y + yoff à chaque position (la forme 2D ; une altitude est conservée).

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_affine(st_point(1, 2), 2.0, 0.0, 0.0, 3.0, 10.0, 20.0)"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[12.,26.]}::Point
```

## st_clipbybox2d {#st_clipbybox2d}

```
st_clipbybox2d(g geometry, box {xmin, ymin, xmax, ymax} | geometry) -> geometry
```

PostGIS : `ST_ClipByBox2D(geom, box)`.

Renvoie la partie de `g` située dans la boîte, donnée sous forme d'enregistrement ou par une géométrie dont la
fonction prend la boîte englobante.
- Polygones : l'algorithme de Sutherland–Hodgman découpe chaque anneau. Comme dans PostGIS, le résultat peut être
  non valide (des arêtes longent la boîte là où un polygone concave sort puis revient), mais sa superficie est juste.
- Lignes : les morceaux situés à l'intérieur (une `MultiLineString` s'il y en a plusieurs).
- Points : ceux qui se trouvent dans la boîte, bords compris.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_clipbybox2d({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, {xmin:-71.25, ymin:46.85, xmax:-71.0, ymax:47.0})"
```
```mdtest-output
{type:"Polygon",coordinates:[[[-71.2,46.9],[-71.25,46.9],[-71.25,46.85],[-71.2,46.85],[-71.2,46.9]]]}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_clipbybox2d({type:'LineString',coordinates:[[-71.3,46.85],[-71.1,46.85],[-71.1,46.86],[-71.3,46.86]]}, st_makeenvelope(-71.25, 46.8, -71.2, 46.9))"
```
```mdtest-output
{type:"MultiLineString",coordinates:[[[-71.25,46.85],[-71.2,46.85]],[[-71.2,46.86],[-71.25,46.86]]]}
```
