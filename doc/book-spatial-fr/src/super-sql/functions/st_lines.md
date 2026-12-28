# Lignes {#lines}

*Fonctions et une opération en plusieurs étapes*

Situer un point le long d'une ligne, segmenter, découper aux nœuds, couper, fusionner et subdiviser

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq`, `geo-lines.spq`. Les exemples
s'exécutent dans le dossier `lib/`. Les mesures le long d'une ligne sont géodésiques, en mètres sur l'ellipsoïde
WGS 84, comme pour [st_lineinterpolatepoint](st_linear_referencing.md) (et pour le type `geography` de PostGIS). Le
découpage aux nœuds, la coupe et la fusion s'effectuent dans le plan des coordonnées, comme dans GEOS. Sur des
coordonnées projetées (une coordonnée qui dépasse 360 en valeur absolue ; voir [Mesures](st_measures.md)),
`st_linelocatepoint` et `st_segmentize` calculent dans le plan, dans l'unité des coordonnées, comme avec le type
`geometry` de PostGIS.

| Fonction | Renvoie |
|---|---|
| [`st_linelocatepoint`](#st_linelocatepoint) | float64 |
| [`st_segmentize`](#st_segmentize) | geometry |
| [`st_node`](#st_node) | MultiLineString |
| [`st_split`](#st_split) | GeometryCollection |
| [`st_linemerge`](#st_linemerge) | LineString ou MultiLineString |
| [`geo-subdivide.sh`](#geo-subdividesh) (plusieurs étapes) | une ligne par morceau |

## st_linelocatepoint {#st_linelocatepoint}

```
st_linelocatepoint(line LineString, p Point) -> float64
```

PostGIS : `ST_LineLocatePoint(line, point)` (sur `geography`, PostGIS 3.4 et plus).

Renvoie la fraction de la longueur géodésique de la ligne à laquelle se trouve le point de la ligne le plus proche de
`p`. La fonction cherche l'arête la plus proche sur la sphère, comme [st_closestpoint](st_closest.md). Ainsi,
`st_lineinterpolatepoint(line, st_linelocatepoint(line, p))` restitue ce point le plus proche.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-lines.spq -s -c "values {l:st_geomfromtext('LINESTRING(-71.3 46.8,-71.2 46.8,-71.2 46.9)')} | values {at:st_linelocatepoint(l, st_point(-71.2, 46.85)), back:st_astext(st_lineinterpolatepoint(l, st_linelocatepoint(l, st_point(-71.15, 46.85))))}"
```
```mdtest-output
{at:0.7035623870409723,back:"POINT(-71.2 46.850010885571976)"}
```

### Usages courants {#common-uses}

*Performances à grande échelle : [Transformations](../../benchmarks.md#transformations) dans les Bancs d'essai.*

**Ordonner des stations d'échantillonnage de l'amont vers l'aval** le long de la rivière Saint-Charles (tracée
approximativement) : pour chaque station, la requête calcule la fraction de la longueur de la rivière à laquelle se
trouve le point le plus proche.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-lines.spq -s -c "values {s:'A', lon:-71.25, lat:46.823}, {s:'B', lon:-71.35, lat:46.851}, {s:'C', lon:-71.30, lat:46.832} | values {station:s, at:round(st_linelocatepoint({type:'LineString',coordinates:[[-71.37,46.86],[-71.33,46.84],[-71.29,46.83],[-71.25,46.82],[-71.22,46.82]]}, st_point(lon, lat)) * 1000) / 1000} | sort at"
```
```mdtest-output
{station:"B",at:0.145}
{station:"C",at:0.496}
{station:"A",at:0.809}
```

Multipliez cette fraction par le `st_length` de la rivière pour obtenir la distance en mètres depuis son extrémité
amont.

## st_segmentize {#st_segmentize}

```
st_segmentize(g geometry, max float64) -> geometry
```

PostGIS : `ST_Segmentize(geography, max_segment_length)`.

Coupe chaque arête de plus de `max` mètres en n morceaux géodésiques égaux, où n = ceil(longueur / max). Les nouvelles
positions se trouvent sur la géodésique qui relie les extrémités : une arête est-ouest s'incurve donc légèrement vers
le nord, comme la géodésique. Les points sont renvoyés tels quels.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-lines.spq -s -c "values st_astext(st_segmentize(st_geomfromtext('LINESTRING(-71.3 46.8,-71.2 46.8)'), 3000.0))"
```
```mdtest-output
"LINESTRING(-71.3 46.8,-71.2666666686651 46.80000970770316,-71.2333333313349 46.80000970770316,-71.2 46.8)"
```

### Usages courants {#common-uses-1}

*Performances à grande échelle : [Transformations](../../benchmarks.md#transformations) dans les Bancs d'essai.*

**Densifier une longue frontière rectiligne avant de la projeter.** Le 45e parallèle, entre le Québec et le Vermont,
n'est ici tracé que par ses deux extrémités. L'ajout d'une position tous les 10 km permet à sa projection de suivre
fidèlement le parallèle :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-lines.spq -s -c "values st_segmentize({type:'LineString',coordinates:[[-73.35,45.0],[-71.5,45.0]]}, 10000.0) | values {positions:len(this.coordinates)}"
```
```mdtest-output
{positions:16}
```

## st_node {#st_node}

```
st_node(lines geometry) -> MultiLineString
```

PostGIS : `ST_Node(geom)`.

Coupe les lignes à chaque nœud, c'est-à-dire partout où elles se croisent (y compris avec elles-mêmes), se touchent, ou
commencent et finissent de se chevaucher. Entre ses nœuds, chaque morceau conserve les sommets de sa ligne. Comme dans
GEOS, un morceau présent deux fois (là où des lignes se chevauchent) n'est conservé qu'une fois. La fonction compare
chaque paire de segments, en O(s²) pour s segments : elle convient donc à quelques centaines de segments tout au plus.
Elle calcule les croisements en virgule flottante et fusionne les nœuds distants de moins de 1e-9. Sur 60 ensembles
aléatoires de lignes, dont la moitié sur une grille d'entiers (afin de multiplier les contacts et les chevauchements),
elle produit les mêmes morceaux que GEOS (`geosop node`).

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-lines.spq -s -c "values st_astext(st_node(st_geomfromtext('MULTILINESTRING((0 0,10 10),(0 10,10 0),(0 5,10 5))'))), st_astext(st_node(st_geomfromtext('LINESTRING(0 0,10 10,10 0,0 10)')))"
```
```mdtest-output
"MULTILINESTRING((0 0,5 5),(5 5,10 10),(0 10,5 5),(5 5,10 0),(0 5,5 5),(5 5,10 5))"
"MULTILINESTRING((0 0,5 5),(5 5,10 10,10 0,5 5),(5 5,0 10))"
```

### Usages courants {#common-uses-2}

*Performances à grande échelle : [Transformations](../../benchmarks.md#transformations) dans les Bancs d'essai.*

**Couper deux routes à leur croisement**, pour construire un réseau dont les segments se rejoignent aux intersections :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-lines.spq -s -c "values st_astext(st_node({type:'MultiLineString',coordinates:[[[-71.30,46.80],[-71.20,46.85]],[[-71.30,46.85],[-71.20,46.80]]]}))"
```
```mdtest-output
"MULTILINESTRING((-71.3 46.8,-71.25 46.825),(-71.25 46.825,-71.2 46.85),(-71.3 46.85,-71.25 46.825),(-71.25 46.825,-71.2 46.8))"
```

## st_split {#st_split}

```
st_split(input geometry, blade geometry) -> GeometryCollection
```

PostGIS : `ST_Split(input, blade)`, pour une entrée linéaire.

Coupe une LineString ou une MultiLineString et renvoie les morceaux, dans l'ordre de l'entrée, sous la forme d'une
GeometryCollection de LineStrings. La lame peut être constituée de points (Point, MultiPoint) : la fonction coupe alors
la ligne en ceux de ces points qui s'y trouvent. Elle peut aussi être une ligne (LineString, MultiLineString) ou la
frontière d'un Polygon ou d'un MultiPolygon : la fonction coupe alors partout où la lame croise ou touche l'entrée.
Comme dans PostGIS, une lame qui longe la ligne produit une erreur. La fonction ne traite pas les entrées polygonales :
elles produisent une erreur. Sur 60 lignes et lames aléatoires, les coupes coïncident avec les points que donne GEOS
(`geosop intersection`), et les morceaux mis bout à bout reconstituent la ligne.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-lines.spq -s -c "values st_astext(st_split(st_geomfromtext('LINESTRING(0 0,10 0,10 10)'), st_geomfromtext('MULTIPOINT((5 0),(10 5),(3 3))'))), st_astext(st_split(st_geomfromtext('LINESTRING(0 0,10 0)'), st_geomfromtext('POLYGON((2 -1,4 -1,4 1,2 1,2 -1))'))), st_split(st_geomfromtext('LINESTRING(0 0,10 0)'), st_geomfromtext('LINESTRING(2 0,4 0)'))"
```
```mdtest-output
"GEOMETRYCOLLECTION(LINESTRING(0 0,5 0),LINESTRING(5 0,10 0,10 5),LINESTRING(10 5,10 10))"
"GEOMETRYCOLLECTION(LINESTRING(0 0,2 0),LINESTRING(2 0,4 0),LINESTRING(4 0,10 0))"
type Position=[float64]
type BBox=[float64]
type LineString={coordinates:[Position],bbox?:BBox,foreign?:super(all)}
error({message:"st_split: the blade runs along the input (a linear intersection)",on:{coordinates:[[2.,0.],[4.,0.]]}::LineString})
```

### Usages courants {#common-uses-3}

*Performances à grande échelle : [Transformations](../../benchmarks.md#transformations) dans les Bancs d'essai.*

**Couper une rivière à la hauteur d'un pont**, pour mesurer les tronçons en amont et en aval :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-lines.spq -s -c "values st_split({type:'LineString',coordinates:[[-71.37,46.86],[-71.33,46.84],[-71.29,46.83],[-71.25,46.82],[-71.22,46.82]]}, st_point(-71.29, 46.83)) | unnest this.geometries | values round(st_length(this))"
```
```mdtest-output
7023.
5538.
```

## st_linemerge {#st_linemerge}

```
st_linemerge(lines geometry) -> LineString | MultiLineString
```

PostGIS : `ST_LineMerge(geom)` (le LineMerger de GEOS).

Joint les lignes bout à bout aux nœuds où se rencontrent exactement deux extrémités. Un nœud où se rencontrent une seule
extrémité, ou trois extrémités ou plus, termine une chaîne. Comme dans GEOS, une chaîne suit le sens de la majorité de
ses lignes : une ligne peut donc être inversée dans le résultat. Une LineString est renvoyée telle quelle ; une seule
chaîne donne une LineString, plusieurs chaînes donnent une MultiLineString. La fonction accepte jusqu'à 2 048 lignes.

**Méthode, sans boucle.** Chaque ligne, prise dans les deux sens, donne deux arêtes orientées. Quand deux extrémités se
rencontrent à un nœud, l'arête qui suit une arête donnée est celle qui quitte le nœud où elle arrive. Le saut de
pointeurs (12 passes) attribue d'abord à chaque arête la plus petite arête de sa chaîne : c'est ainsi que la fonction
détecte les chaînes fermées et les ouvre à cet endroit. Il attribue ensuite à chaque arête la dernière arête de sa
chaîne et la distance qui l'en sépare, ce qui donne l'ordre de la chaîne. Sur 80 ensembles aléatoires de morceaux
mélangés et en partie inversés, la fonction trouve les mêmes chaînes que GEOS (`geosop lineMerge`), avec le même sens et
le même départ dans 77 cas. Les 3 autres sont des boucles rattachées à un nœud, pour lesquelles les deux sens comptent
autant de lignes.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-lines.spq -s -c "values st_astext(st_linemerge(st_geomfromtext('MULTILINESTRING((0 0,1 1),(2 2,1 1),(2 2,3 0))'))), st_astext(st_linemerge(st_geomfromtext('MULTILINESTRING((0 0,5 0),(5 0,10 0),(10 0,10 5),(10 5,5 0))')))"
```
```mdtest-output
"LINESTRING(0 0,1 1,2 2,3 0)"
"MULTILINESTRING((0 0,5 0),(5 0,10 0,10 5,5 0))"
```

### Usages courants {#common-uses-4}

*Performances à grande échelle : [Transformations](../../benchmarks.md#transformations) dans les Bancs d'essai.*

**Joindre les morceaux d'une rivière** découpée par le tuilage d'une source (trois morceaux qui se rejoignent bout
à bout) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-lines.spq -s -c "values st_astext(st_linemerge({type:'MultiLineString',coordinates:[[[-71.37,46.86],[-71.33,46.84]],[[-71.29,46.83],[-71.33,46.84]],[[-71.29,46.83],[-71.22,46.82]]]}))"
```
```mdtest-output
"LINESTRING(-71.37 46.86,-71.33 46.84,-71.29 46.83,-71.22 46.82)"
```

Le morceau du milieu était tracé dans l'autre sens : `st_linemerge` l'a inversé.

## geo-subdivide.sh {#geo-subdividesh}

*Opération en plusieurs étapes*

```
sh scripts/geo-subdivide.sh M INPUT OUTPUT
entrée:  {fid, geometry}           (tout type, degrés)
sortie:  BSUP {fid, geometry}      (une ligne par morceau ; une géométrie null ou absente, ou non valide : {fid, geometry: l'erreur})
```

PostGIS : `ST_Subdivide(geom, max_vertices)`.

Comme PostGIS, le script coupe en deux toute géométrie de plus de `M` positions (`M` ≥ 5), au milieu de son rectangle
englobant et perpendiculairement à son plus long côté. Il répète l'opération sur chaque moitié, jusqu'à ce qu'aucun
morceau ne dépasse `M` positions. Les deux moitiés du rectangle découpent les lignes
([st_clipbybox2d](st_affine.md#st_clipbybox2d)) ; pour les polygones, la [superposition
spatiale](../multi-step/geo_overlay.md) calcule leur intersection avec ces moitiés, si bien que les morceaux sont des
polygones valides sur la grille de 1e-7 degré. Un morceau formé de plusieurs parties donne un morceau par partie.
PostGIS choisit ses coupes de façon légèrement différente : les morceaux diffèrent, mais leur union reste la même. Sur
20 polygones aléatoires en étoile de 200 à 2 000 positions, avec `M` = 64, le script produit 3 165 morceaux valides d'au
plus 64 positions, dont la superficie totale égale celle de chaque polygone à 1e-7 près (en 25 s).

```mdtest-command dir=lib
echo '{fid:1,geometry:{type:"LineString",coordinates:[[0,0],[1,1],[2,0],[3,1],[4,0],[5,1],[6,0],[7,1],[8,0],[9,1],[10,0]]}}' > ~/zigzag.sup
sh ../scripts/geo-subdivide.sh 5 ~/zigzag.sup ~/pieces.bsup
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_astext(geometry)" ~/pieces.bsup
```
```mdtest-output
"LINESTRING(0 0,1 1,2 0,2.5 0.5)"
"LINESTRING(2.5 0.5,3 1,4 0,5 1)"
"LINESTRING(5 1,6 0,7 1,7.5 0.5)"
"LINESTRING(7.5 0.5,8 0,9 1,10 0)"
```

Le script a coupé la ligne de 11 positions à x = 5, puis chaque moitié à x = 2,5 et à x = 7,5, ce qui produit des
morceaux de 4 positions. Les coupes à 2,5 et à 7,5 créent de nouvelles positions, (2,5 ; 0,5) et (7,5 ; 0,5), qui
terminent un morceau et commencent le suivant. La coupe à x = 5, elle, coïncide avec le sommet (5 ; 1).

### Usages courants {#common-uses-5}

*Performances à grande échelle : [Transformations](../../benchmarks.md#transformations) dans les Bancs d'essai.*

**Couper une rivière de 8 positions en morceaux d'au plus 5 positions.** Chaque morceau a ainsi un petit rectangle
englobant, et un test « à moins de 100 m » lit peu d'arêtes :

```mdtest-command dir=lib
echo '{fid:1,geometry:{type:"LineString",coordinates:[[-71.37,46.86],[-71.35,46.852],[-71.33,46.84],[-71.31,46.836],[-71.29,46.83],[-71.27,46.823],[-71.25,46.82],[-71.22,46.82]]}}' > ~/riviere.sup
sh ../scripts/geo-subdivide.sh 5 ~/riviere.sup ~/morceaux.bsup
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values {n:len(geometry.coordinates), m:round(st_length(geometry))}" ~/morceaux.bsup
```
```mdtest-output
{n:5,m:6630.}
{n:5,m:5981.}
```

## Voir aussi {#see-also}

- [Référencement linéaire](st_linear_referencing.md) : `st_lineinterpolatepoint`, `st_linesubstring`
- PostGIS : [ST_LineLocatePoint](https://postgis.net/docs/ST_LineLocatePoint.html),
  [ST_Segmentize](https://postgis.net/docs/ST_Segmentize.html), [ST_Node](https://postgis.net/docs/ST_Node.html),
  [ST_Split](https://postgis.net/docs/ST_Split.html), [ST_LineMerge](https://postgis.net/docs/ST_LineMerge.html),
  [ST_Subdivide](https://postgis.net/docs/ST_Subdivide.html)
