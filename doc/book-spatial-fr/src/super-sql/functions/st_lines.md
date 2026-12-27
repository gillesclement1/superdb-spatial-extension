# Lignes {#lines}

*Fonctions et une opération en plusieurs étapes*

situer un point le long d'une ligne, segmenter, découper aux nœuds, couper, fusionner et subdiviser

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq`, `geo-lines.spq`.  Les exemples
s'exécutent dans le dossier `lib/`.  Les mesures le long d'une ligne sont géodésiques, en mètres sur l'ellipsoïde WGS 84,
comme [st_lineinterpolatepoint](st_linear_referencing.md) (PostGIS sur `geography`) ; le découpage aux nœuds, la coupe et
la fusion sont planaires sur les coordonnées, comme dans GEOS.  Sur des coordonnées projetées (une coordonnée au-delà de
360 en valeur absolue, voir [Mesures](st_measures.md)), `st_linelocatepoint` et `st_segmentize` sont planaires, dans
les unités des coordonnées, comme PostGIS sur `geometry`.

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

La fraction de la longueur géodésique de la ligne au point de la ligne le plus proche de `p` (l'arête la plus proche est
trouvée sur la sphère, comme pour [st_closestpoint](st_closest.md)) : `st_lineinterpolatepoint(line, st_linelocatepoint(line,
p))` est donc ce point le plus proche.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-lines.spq -s -c "values {l:st_geomfromtext('LINESTRING(-71.3 46.8,-71.2 46.8,-71.2 46.9)')} | values {at:st_linelocatepoint(l, st_point(-71.2, 46.85)), back:st_astext(st_lineinterpolatepoint(l, st_linelocatepoint(l, st_point(-71.15, 46.85))))}"
```
```mdtest-output
{at:0.7035623870409723,back:"POINT(-71.2 46.850010885571976)"}
```

### Usages courants {#common-uses}

*La vitesse à grande échelle : [Transformations](../../benchmarks.md#transformations) dans les Bancs d'essai.*

**Ordonner des stations d'échantillonnage de l'amont vers l'aval** le long de la rivière Saint-Charles (tracée à peu près) : la fraction de la longueur de la rivière au point le plus proche de chaque station.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-lines.spq -s -c "values {s:'A', lon:-71.25, lat:46.823}, {s:'B', lon:-71.35, lat:46.851}, {s:'C', lon:-71.30, lat:46.832} | values {station:s, at:round(st_linelocatepoint({type:'LineString',coordinates:[[-71.37,46.86],[-71.33,46.84],[-71.29,46.83],[-71.25,46.82],[-71.22,46.82]]}, st_point(lon, lat)) * 1000) / 1000} | sort at"
```
```mdtest-output
{station:"B",at:0.145}
{station:"C",at:0.496}
{station:"A",at:0.809}
```

Multipliez par le `st_length` de la rivière pour obtenir la distance en mètres depuis son extrémité amont.

## st_segmentize {#st_segmentize}

```
st_segmentize(g geometry, max float64) -> geometry
```

PostGIS : `ST_Segmentize(geography, max_segment_length)`.

Chaque arête de plus de `max` mètres est coupée en n morceaux géodésiques égaux, n = ceil(longueur / max) ; les nouvelles
positions se trouvent sur la géodésique entre les extrémités : une arête est-ouest s'incurve donc légèrement vers le nord,
comme la géodésique.  Les points restent tels quels.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-lines.spq -s -c "values st_astext(st_segmentize(st_geomfromtext('LINESTRING(-71.3 46.8,-71.2 46.8)'), 3000.0))"
```
```mdtest-output
"LINESTRING(-71.3 46.8,-71.2666666686651 46.80000970770316,-71.2333333313349 46.80000970770316,-71.2 46.8)"
```

### Usages courants {#common-uses-1}

*La vitesse à grande échelle : [Transformations](../../benchmarks.md#transformations) dans les Bancs d'essai.*

**Densifier une longue limite droite avant de la projeter** : le 45e parallèle entre le Québec et le Vermont, tracé avec ses deux extrémités seulement, reçoit une position tous les 10 km pour que sa projection suive le parallèle.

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

Les lignes coupées à chaque nœud : là où elles se croisent (elles-mêmes comprises), se touchent, ou commencent et finissent
un chevauchement.  Les morceaux de chaque ligne entre ses nœuds gardent les sommets de la ligne ; un morceau présent deux
fois (des lignes qui se chevauchent) est gardé une fois, comme dans GEOS.  Chaque paire de segments est comparée (O(s²)
pour s segments : jusqu'à quelques centaines) ; les croisements sont calculés en virgule flottante, et des nœuds à moins
de 1e-9 l'un de l'autre sont pris pour un seul.  Comparée à GEOS (`geosop node`) sur 60 ensembles aléatoires de lignes,
dont la moitié sur une grille d'entiers (contacts, chevauchements) : les mêmes morceaux.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-lines.spq -s -c "values st_astext(st_node(st_geomfromtext('MULTILINESTRING((0 0,10 10),(0 10,10 0),(0 5,10 5))'))), st_astext(st_node(st_geomfromtext('LINESTRING(0 0,10 10,10 0,0 10)')))"
```
```mdtest-output
"MULTILINESTRING((0 0,5 5),(5 5,10 10),(0 10,5 5),(5 5,10 0),(0 5,5 5),(5 5,10 5))"
"MULTILINESTRING((0 0,5 5),(5 5,10 10,10 0,5 5),(5 5,0 10))"
```

### Usages courants {#common-uses-2}

*La vitesse à grande échelle : [Transformations](../../benchmarks.md#transformations) dans les Bancs d'essai.*

**Couper deux routes là où elles se croisent**, pour construire un réseau dont les segments se rejoignent aux croisements :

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

Une LineString ou une MultiLineString coupée par des points (Point, MultiPoint : ceux qui se trouvent sur la ligne) ou par
une ligne (LineString, MultiLineString, ou la frontière d'un Polygon ou d'un MultiPolygon : partout où ils se croisent ou se
touchent), sous la forme d'une GeometryCollection de LineStrings dans l'ordre de l'entrée.  Une lame qui longe la ligne est
une erreur, comme dans PostGIS.  Une entrée polygonale n'est pas traitée : elle donne une erreur.  Comparée à GEOS sur 60
lignes et lames aléatoires : les coupes sont les points de `geosop intersection`, et les morceaux mis bout à bout redonnent
la ligne.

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

*La vitesse à grande échelle : [Transformations](../../benchmarks.md#transformations) dans les Bancs d'essai.*

**Couper une rivière à un pont**, pour mesurer les tronçons en amont et en aval :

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

Des lignes jointes bout à bout aux nœuds où se rencontrent exactement deux extrémités de lignes ; un nœud où il s'en
rencontre une, trois ou plus termine une chaîne.  Comme dans GEOS, une chaîne suit le sens de la plupart de ses lignes :
une ligne peut donc ressortir inversée.  Une LineString revient telle quelle ; une chaîne donne une LineString, plusieurs
chaînes une MultiLineString.  Jusqu'à 2 048 lignes.

**La méthode, sans boucle.**  Chaque ligne prise dans les deux sens donne deux arêtes orientées ; l'arête suivante de
chacune est celle qui quitte le nœud où elle arrive, quand deux extrémités s'y rencontrent.  Le saut de pointeurs (12
passes) donne à chaque arête la plus petite arête de sa chaîne, ce qui trouve les chaînes fermées et les coupe à cet
endroit, puis la dernière arête de sa chaîne et sa distance jusqu'à elle : la chaîne dans l'ordre.  Comparée à GEOS
(`geosop lineMerge`) sur 80 ensembles aléatoires de morceaux mélangés et en partie inversés : les mêmes chaînes ; le même
sens et le même départ dans 77 cas (les 3 autres sont des boucles accrochées à un nœud, où les deux sens comptent autant
de lignes).

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-lines.spq -s -c "values st_astext(st_linemerge(st_geomfromtext('MULTILINESTRING((0 0,1 1),(2 2,1 1),(2 2,3 0))'))), st_astext(st_linemerge(st_geomfromtext('MULTILINESTRING((0 0,5 0),(5 0,10 0),(10 0,10 5),(10 5,5 0))')))"
```
```mdtest-output
"LINESTRING(0 0,1 1,2 2,3 0)"
"MULTILINESTRING((0 0,5 0),(5 0,10 0,10 5,5 0))"
```

### Usages courants {#common-uses-4}

*La vitesse à grande échelle : [Transformations](../../benchmarks.md#transformations) dans les Bancs d'essai.*

**Joindre les morceaux d'une rivière** coupée par les tuiles d'une source (trois morceaux qui se rejoignent bout à bout) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-lines.spq -s -c "values st_astext(st_linemerge({type:'MultiLineString',coordinates:[[[-71.37,46.86],[-71.33,46.84]],[[-71.29,46.83],[-71.33,46.84]],[[-71.29,46.83],[-71.22,46.82]]]}))"
```
```mdtest-output
"LINESTRING(-71.37 46.86,-71.33 46.84,-71.29 46.83,-71.22 46.82)"
```

Le morceau du milieu était tracé dans l'autre sens : `st_linemerge` le retourne.

## geo-subdivide.sh {#geo-subdividesh}

*Opération en plusieurs étapes*

```
sh scripts/geo-subdivide.sh M INPUT OUTPUT
entrée:  {fid, geometry}           (tout type, degrés)
sortie:  BSUP {fid, geometry}      (une ligne par morceau ; une géométrie null ou absente, ou non valide : {fid, geometry: l'erreur})
```

PostGIS : `ST_Subdivide(geom, max_vertices)`.

Une géométrie de plus de `M` positions (`M` ≥ 5) est coupée en deux au milieu de sa boîte, en travers de son plus long
côté, puis chaque moitié à son tour, jusqu'à ce que chaque morceau ait au plus `M` positions, comme le fait PostGIS.  Les
lignes sont découpées par les demi-boîtes ([st_clipbybox2d](st_editors.md)) ; les polygones sont intersectés avec elles par la
[superposition](../multi-step/geo_overlay.md) : les morceaux sont donc des polygones valides sur la grille de 1e-7 degré.
Un morceau fait de plusieurs parties donne un morceau par partie.  PostGIS choisit ses coupes un peu autrement : les
morceaux diffèrent, mais pas leur union.  Sur 20 polygones aléatoires en étoile de 200 à 2 000 positions, avec `M` = 64 :
3 165 morceaux valides d'au plus 64 positions, dont les superficies totalisent celle de chaque polygone à 1e-7 près (25 s).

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

La ligne de 11 positions a été coupée à x = 5, puis chaque moitié à x = 2,5 et x = 7,5, ce qui laisse des morceaux de 4
positions.  Les coupes à 2,5 et à 7,5 ajoutent de nouvelles positions, (2,5 ; 0,5) et (7,5 ; 0,5), répétées à la fin d'un
morceau et au début du suivant ; la coupe à x = 5 est tombée sur le sommet (5 ; 1).

### Usages courants {#common-uses-5}

*La vitesse à grande échelle : [Transformations](../../benchmarks.md#transformations) dans les Bancs d'essai.*

**Couper une rivière de 8 positions en morceaux d'au plus 5**, pour que la boîte de chaque morceau soit petite et qu'un test « à moins de 100 m » lise peu d'arêtes :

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
- PostGIS [ST_LineLocatePoint](https://postgis.net/docs/ST_LineLocatePoint.html),
  [ST_Segmentize](https://postgis.net/docs/ST_Segmentize.html), [ST_Node](https://postgis.net/docs/ST_Node.html),
  [ST_Split](https://postgis.net/docs/ST_Split.html), [ST_LineMerge](https://postgis.net/docs/ST_LineMerge.html),
  [ST_Subdivide](https://postgis.net/docs/ST_Subdivide.html)
