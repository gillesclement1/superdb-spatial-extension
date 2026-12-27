# geo_scan {#geo_scan}

*Opérateur*

Conversion en mode matriciel par lignes de balayage : les cellules d'une grille dont le centre est dans chaque polygone

## Synopsis {#synopsis}

```
geo_scan <x0>, <y0>, <w>, <h>, <off>, <nc>, <nr>
```
```
entrée:  {id: any, geometry: Polygon | MultiPolygon}   (coordonnées planaires)
sortie:  {id, r: int64, c: int64, n: int64}             (une suite de cellules)
```

Bibliothèque : `geo-scan.spq` (avec `geo-types.spq`, `geo.spq` et `geo-rel.spq`).  Équivalents : `gdal_rasterize` de GDAL ; dans PostGIS,
`ST_AsRaster` ou `ST_Intersects(raster, geometry)` sur une grille matricielle.

## Description {#description}

La grille est planaire : utilisez des coordonnées dans un système de référence projeté (en mètres), pas la longitude et
la latitude ([st_transform](../functions/st_transform.md#supported-projections) les convertit ; d'autres projections
s'ajouteront progressivement).  La cellule de la colonne `c` et de la ligne `r` a son centre en

- x = `<x0>` + `c` × `<w>` (+ `<off>` quand `r` est impair),
- y = `<y0>` + `r` × `<h>`.

`<off>` 0 et `<h>` = `<w>` donnent des cellules carrées ; `<off>` = `<w>`/2 et `<h>` = `<w>`·√3/2 donnent des hexagones
pointe en haut.  Les colonnes vont de 0 à `<nc>` − 1 et les lignes de 0 à `<nr>` − 1 ; les cellules hors de ces bornes
sont retranchées.

Une cellule appartient à un polygone quand son centre est à l'intérieur, comme avec `gdal_rasterize` (centres des
pixels).  Un centre sur une arête va d'un seul côté : les lignes comptent sur `[ymin, ymax)` et les intervalles sur
`[xa, xb)` ; des polygones qui pavent le plan donnent donc chaque cellule une seule fois.

Il n'y a aucun test de point dans un polygone :
1. chaque arête qui n'est pas horizontale donne son croisement avec chaque ligne dont elle couvre l'axe des centres ;
2. par polygone et par ligne, les croisements sont triés par x et pris deux à deux : chaque paire est un intervalle, et
   les cellules dont le centre s'y trouve forment une suite `{id, r, c, n}` (cellules `c` à `c + n − 1`).

Les trous sortent d'eux-mêmes (règle pair-impair), et le travail croît avec les arêtes et les lignes, pas avec les
cellules : bien moins que de tester chaque centre avec `geo_locate`.  Les cellules sont celles de `gdal_rasterize`, sauf
pour un rare centre situé exactement sur une frontière.

Différences avec GDAL :
- la sortie est faite de suites, pas d'un fichier matriciel : agrégez-les, joignez-les ou écrivez-les là où vous en
  avez besoin ;
- là où des polygones se chevauchent, chacun reçoit ses suites ; une cellule peut donc être comptée deux fois.  Trier
  par `id` ne fait que les ordonner ; pour inscrire les valeurs comme GDAL (la dernière entité l'emporte), développez
  les suites en cellules (`c` à `c + n - 1` sur la ligne `r`) et gardez, pour chaque cellule, le plus grand `id` ;
- `ALL_TOUCHED` (chaque cellule que touche une arête) n'est pas offert.

## Exemples {#examples}

---

Un triangle et un carré de 10 × 10 percé d'un trou de 4 × 4, sur une grille de carrés unitaires centrés sur les
demi-unités :

```mdtest-input polys.json
{"id":1,"geometry":{"type":"Polygon","coordinates":[[[0,0],[4,0],[0,4],[0,0]]]}}
{"id":2,"geometry":{"type":"Polygon","coordinates":[[[0,0],[10,0],[10,10],[0,10],[0,0]],[[3,3],[3,7],[7,7],[7,3],[3,3]]]}}
```

Les suites du triangle : le centre (3,5 ; 0,5) est sur l'arête et il est écarté.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-scan.spq -s -c "
  where id == 1 | geo_scan 0.5, 0.5, 1.0, 1.0, 0.0, 100, 100 | sort r" ~/polys.json
```
```mdtest-output
{id:1,r:0,c:0,n:3}
{id:1,r:1,c:0,n:2}
{id:1,r:2,c:0,n:1}
```

Les autres centres sur cette arête, (2,5 ; 1,5), (1,5 ; 2,5) et (0,5 ; 3,5), sont aussi écartés ; c'est pourquoi la
ligne 3 n'a aucune suite.  Un polygone de l'autre côté de l'arête les recevrait.

---

Le nombre de cellules de chaque polygone (le carré : 100 − 16) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-scan.spq -s -c "
  geo_scan 0.5, 0.5, 1.0, 1.0, 0.0, 100, 100 | aggregate cells:=sum(n) by id | sort id" ~/polys.json
```
```mdtest-output
{id:1,cells:6}
{id:2,cells:84}
```

Le triangle, d'aire 8, reçoit 6 cellules : une cellule compte entière ou pas du tout, selon son centre ; le compte ne
fait donc qu'approcher l'aire, d'autant moins bien que les polygones sont petits ou minces.  Le 84 du carré est exact
parce que ses arêtes passent entre les centres.

---

Des hexagones de 2 unités de large (lignes espacées de √3, lignes impaires décalées de 1) : le carré troué, d'aire 84,
en contient 24, de 3,46 d'aire chacun.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-scan.spq -s -c "
  where id == 2 | geo_scan 0.0, 0.0, 2.0, 1.7320508075688772, 1.0, 100, 100 | aggregate cells:=sum(n)" ~/polys.json
```
```mdtest-output
{cells:24}
```

## Voir aussi {#see-also}

- GDAL [gdal_rasterize](https://gdal.org/programs/gdal_rasterize.html)
- [geo_locate](geo_locate.md) : le polygone de chaque point, quand les points ne sont pas sur une grille
