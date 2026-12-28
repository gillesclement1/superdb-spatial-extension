# geo_scan {#geo_scan}

*Opérateur*

Convertit des polygones en mode matriciel par lignes de balayage : renvoie, pour chaque polygone, les cellules d'une grille dont le centre s'y trouve

## Synopsis {#synopsis}

```
geo_scan <x0>, <y0>, <w>, <h>, <off>, <nc>, <nr>
```
```
entrée:  {id: any, geometry: Polygon | MultiPolygon}   (coordonnées planaires)
sortie:  {id, r: int64, c: int64, n: int64}             (une suite de cellules)
```

Bibliothèque : `geo-scan.spq` (avec `geo-types.spq`, `geo.spq` et `geo-rel.spq`). Équivalents : `gdal_rasterize` de
GDAL ; dans PostGIS, `ST_AsRaster` ou `ST_Intersects(raster, geometry)` sur une grille matricielle.

## Description {#description}

La grille est planaire : employez des coordonnées dans un système de référence projeté (en mètres), et non la
longitude et la latitude. [st_transform](../functions/st_transform.md#supported-projections) effectue la conversion ;
d'autres projections seront ajoutées progressivement. La cellule de la colonne `c` et de la ligne `r` a son centre en

- x = `<x0>` + `c` × `<w>` (+ `<off>` quand `r` est impair),
- y = `<y0>` + `r` × `<h>`.

Avec `<off>` = 0 et `<h>` = `<w>`, les cellules sont carrées ; avec `<off>` = `<w>`/2 et `<h>` = `<w>`·√3/2, ce sont des
hexagones orientés pointe vers le haut. Les colonnes vont de 0 à `<nc>` − 1 et les lignes, de 0 à `<nr>` − 1 ;
l'opérateur écarte les cellules situées hors de ces bornes.

Une cellule appartient à un polygone lorsque son centre se trouve à l'intérieur, comme avec `gdal_rasterize` (centres
des pixels). Un centre situé sur une arête n'est attribué qu'à un seul côté, car les lignes sont prises en compte sur
`[ymin, ymax)` et les intervalles sur `[xa, xb)`. Des polygones qui pavent le plan reçoivent donc chaque cellule une
seule fois.

L'opérateur n'effectue aucun test de point dans un polygone :
1. chaque arête non horizontale produit son intersection avec chaque ligne de la grille dont elle franchit l'axe des
   centres ;
2. pour chaque polygone et chaque ligne, l'opérateur trie les intersections par x et les apparie deux à deux. Chaque
   paire forme un intervalle, et les cellules dont le centre s'y trouve forment une suite `{id, r, c, n}` (les cellules
   `c` à `c + n − 1`).

Les trous sont exclus sans traitement particulier (règle pair-impair). Le coût du calcul croît avec le nombre d'arêtes
et de lignes, et non avec le nombre de cellules : il reste donc bien inférieur à celui d'un test de chaque centre avec
`geo_locate`. Les
cellules sont celles de `gdal_rasterize`, sauf dans le rare cas d'un centre situé exactement sur une frontière.

Différences avec GDAL :
- la sortie se compose de suites, et non d'un fichier matriciel : agrégez-les, joignez-les ou écrivez-les là où vous en
  avez besoin ;
- là où des polygones se chevauchent, chacun reçoit ses suites, si bien qu'une cellule peut être comptée deux fois. Trier
  par `id` ne fait que les ordonner. Pour inscrire les valeurs comme GDAL (la valeur de la dernière entité est
  retenue), développez les suites en cellules (`c` à `c + n - 1` sur la ligne `r`) et conservez, pour chaque cellule,
  le plus grand `id` ;
- l'option `ALL_TOUCHED` (toutes les cellules que touche une arête) n'est pas offerte.

## Exemples {#examples}

---

Considérons un triangle et un carré de 10 × 10 percé d'un trou de 4 × 4, sur une grille de carrés unitaires centrés sur
les demi-unités :

```mdtest-input polys.json
{"id":1,"geometry":{"type":"Polygon","coordinates":[[[0,0],[4,0],[0,4],[0,0]]]}}
{"id":2,"geometry":{"type":"Polygon","coordinates":[[[0,0],[10,0],[10,10],[0,10],[0,0]],[[3,3],[3,7],[7,7],[7,3],[3,3]]]}}
```

Affichons les suites du triangle. Le centre (3,5 ; 0,5) se trouve sur l'arête : l'opérateur l'écarte.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-scan.spq -s -c "
  where id == 1 | geo_scan 0.5, 0.5, 1.0, 1.0, 0.0, 100, 100 | sort r" ~/polys.json
```
```mdtest-output
{id:1,r:0,c:0,n:3}
{id:1,r:1,c:0,n:2}
{id:1,r:2,c:0,n:1}
```

Les autres centres situés sur cette arête, (2,5 ; 1,5), (1,5 ; 2,5) et (0,5 ; 3,5), sont écartés eux aussi ; c'est
pourquoi la ligne 3 n'a aucune suite. Un polygone placé de l'autre côté de l'arête les recevrait.

---

Dénombrons les cellules de chaque polygone (pour le carré : 100 − 16) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-scan.spq -s -c "
  geo_scan 0.5, 0.5, 1.0, 1.0, 0.0, 100, 100 | aggregate cells:=sum(n) by id | sort id" ~/polys.json
```
```mdtest-output
{id:1,cells:6}
{id:2,cells:84}
```

Le triangle, d'aire 8, reçoit 6 cellules. Une cellule est comptée entièrement ou pas du tout, selon la position de son
centre : le décompte ne fait donc qu'approcher l'aire, et d'autant plus grossièrement que les polygones sont petits ou
minces. Le 84 du carré est exact parce que ses arêtes passent entre les centres.

---

Employons maintenant des hexagones de 2 unités de largeur (lignes espacées de √3, lignes impaires décalées de 1). Le
carré troué, d'aire 84, en contient 24, de 3,46 d'aire chacun.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-scan.spq -s -c "
  where id == 2 | geo_scan 0.0, 0.0, 2.0, 1.7320508075688772, 1.0, 100, 100 | aggregate cells:=sum(n)" ~/polys.json
```
```mdtest-output
{cells:24}
```

## Voir aussi {#see-also}

- GDAL [gdal_rasterize](https://gdal.org/programs/gdal_rasterize.html)
- [geo_locate](geo_locate.md) : le polygone de chaque point, quand les points ne suivent pas une grille
