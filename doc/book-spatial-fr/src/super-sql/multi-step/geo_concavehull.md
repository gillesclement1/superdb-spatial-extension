# geo_concavehull {#geo_concavehull}

*Opération en plusieurs étapes (un script pilote)*

les enveloppes concaves, comme `ST_ConcaveHull(geom, R)` de PostGIS (l'algorithme de GEOS, sans trous)

## Synopsis {#synopsis}

```
sh scripts/geo-concavehull.sh R INPUT OUTPUT
```
```
INPUT   {fid, geometry (de Point à MultiPolygon, degrés)}, tout format que super lit ; une GeometryCollection, ou une
        géométrie null ou absente, vide ou non valide (qui n'est pas une géométrie, une erreur enregistrée dans une
        couche typée), donne une valeur d'erreur comme géométrie, dans l'ordre des fid avec les enveloppes
OUTPUT  BSUP {fid, geometry} : un MultiPolygon sur la grille de 1e-7 degré ; une LineString ou un Point quand les
        positions de l'entité sont alignées ou moins de 3
```

Bibliothèque : `geo-concave.spq` (avec `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq`, `geo-hull.spq`) ; les anneaux sont
construits par `geo-build.sh`.  `$SUPER` nomme le binaire de SuperDB, `$GEO_LIB` la bibliothèque, `GEO_WORK=DIR` conserve les
fichiers de travail, `GEO_CONCAVE_K` fixe le nombre de voisins par position (24 par défaut).

## Description {#description}

Les triangles de Delaunay des positions de chaque entité sont retirés depuis l'extérieur, l'arête de bordure la plus longue
d'abord, tant que cette arête atteint au moins la longueur cible `R (max - min) + min` (sur les arêtes de la triangulation),
et tant que l'enveloppe reste un seul polygone sans trous : un triangle part quand il n'a qu'une arête de bordure et que son
troisième sommet n'est pas sur la bordure.  `R = 1` donne l'enveloppe convexe, `R = 0` l'enveloppe la plus concave.
Planaire en degrés, comme PostGIS sur `geometry`.

La triangulation ne demande aucune boucle.  Pour chaque position, la cellule de Voronoï parmi ses K plus proches voisins
donne les triangles à ce coin.  Les triangles qui ne sont pas certains sont vérifiés par rapport à chaque position.  Autour
d'une région vide (un anneau de positions, un cadre), les triangles manquants relient des positions éloignées : ils
viennent des triangles de Delaunay des positions situées sur la bordure des triangles trouvés.  Une triangulation n'est
acceptée que si elle couvre exactement l'enveloppe convexe ; sinon, l'entité est une erreur, jamais une enveloppe fausse.

L'érosion s'exécute par tours jusqu'à ce que plus rien ne change.  GEOS retire un triangle à la fois ; un tour retire d'un
coup les triangles dont l'arête de bordure est plus longue que toutes les autres arêtes qui les entourent : l'ordre est donc
celui de GEOS partout où il compte.

Par rapport à GEOS sur 30 ensembles aléatoires de 20 à 600 positions (uniformes, en grappes, un L, des anneaux, des formes en
C, des grilles) : avec `R = 0.2`, les 30 enveloppes sont identiques (`ST_Equals`).  Avec `R = 0`, 28 sont identiques ; les
2 autres sont des grilles régulières, dont la triangulation de Delaunay n'est pas unique (quatre positions sur un cercle) :
les diagonales choisies diffèrent.  Beaucoup de positions en position convexe (des milliers sur un cercle) sont lentes :
leurs voisins de Delaunay sont éloignés.

---

Dix lieux, et une ligne :

```mdtest-input places.json
{"fid":1,"geometry":{"type":"MultiPoint","coordinates":[[-71.30,46.80],[-71.26,46.80],[-71.26,46.84],[-71.22,46.84],[-71.22,46.80],[-71.18,46.80],[-71.18,46.88],[-71.30,46.88],[-71.24,46.87],[-71.29,46.83]]}}
{"fid":2,"geometry":{"type":"LineString","coordinates":[[-71.3,46.9],[-71.2,46.9]]}}
```

L'enveloppe la plus concave suit les encoches ; la ligne reste une ligne :

```mdtest-command dir=lib
sh ../scripts/geo-concavehull.sh 0 ~/places.json ~/h.bsup 2> /dev/null
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values {fid, wkt:st_astext(geometry)}" ~/h.bsup
```
```mdtest-output
{fid:1,wkt:"MULTIPOLYGON(((-71.3 46.8,-71.26 46.8,-71.22 46.8,-71.18 46.8,-71.22 46.84,-71.18 46.88,-71.24 46.87,-71.26 46.84,-71.3 46.88,-71.29 46.83,-71.3 46.8)))"}
{fid:2,wkt:"LINESTRING(-71.3 46.9,-71.2 46.9)"}
```

Les dix positions sont toutes des sommets de l'enveloppe, aucune ne reste à l'intérieur ; le polygone est le `ConcaveHull`
de GEOS à 0 (le même anneau, parcouru dans l'autre sens).  R = 0 donne quand même un seul polygone sans trous : un triangle
dont le troisième sommet est déjà sur la bordure reste.

---

Avec `R = 1`, l'enveloppe convexe :

```mdtest-command dir=lib
sh ../scripts/geo-concavehull.sh 1 ~/places.json ~/h.bsup 2> /dev/null
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "where fid == 1 | values {points:len(geometry.coordinates[0][0]), km2:round(st_area(geometry) / 1000.0) / 1000.0}" ~/h.bsup
```
```mdtest-output
{points:7,km2:81.419}
```

Les 7 positions sont les 4 coins du rectangle de 0,12 sur 0,08 degré, celle de fermeture, et les deux lieux de son côté
inférieur, (-71,26 ; 46,80) et (-71,22 ; 46,80) : contrairement à [st_convexhull](../functions/st_hulls.md#st_convexhull),
qui écarte les positions alignées, l'enveloppe les garde, comme le fait GEOS.

## Voir aussi {#see-also}

- [st_convexhull](../functions/st_hulls.md), l'enveloppe convexe d'une géométrie
- [geo_voronoi, geo_delaunay](../operators/geo_voronoi.md), pour les points d'une couche
- [ST_ConcaveHull](https://postgis.net/docs/ST_ConcaveHull.html) de PostGIS
