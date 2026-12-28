# geo_concavehull {#geo_concavehull}

*Opération en plusieurs étapes (un script de pilotage)*

Enveloppes concaves, comme `ST_ConcaveHull(geom, R)` de PostGIS (l'algorithme de GEOS, sans trous)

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

Bibliothèque : `geo-concave.spq` (avec `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq`,
`geo-hull.spq`) ; `geo-build.sh` construit les anneaux. `$SUPER` désigne le binaire de SuperDB et `$GEO_LIB` la
bibliothèque ; `GEO_WORK=DIR` conserve les fichiers de travail et `GEO_CONCAVE_K` fixe le nombre de voisins par
position (24 par défaut).

## Description {#description}

L'opération retire, de l'extérieur vers l'intérieur, les triangles de la triangulation de Delaunay des positions de
chaque entité géographique, en commençant par l'arête de bordure la plus longue. Elle se poursuit tant que cette
arête atteint la longueur cible `R (max - min) + min` (calculée sur les arêtes de la triangulation) et que l'enveloppe
demeure un seul polygone sans trous. Un triangle n'est retiré que s'il ne possède qu'une arête de bordure et que son
troisième sommet ne se trouve pas sur la bordure. `R = 1` produit l'enveloppe convexe, `R = 0` l'enveloppe la plus
concave. Le calcul est planaire, en degrés, comme celui de PostGIS sur le type `geometry`.

La triangulation ne requiert aucune boucle. Pour chaque position, la cellule de Voronoï calculée parmi ses K plus
proches voisins fournit les triangles dont ce sommet est un coin. L'opération vérifie ensuite les triangles
incertains par rapport à chaque position. Autour d'une région vide (un anneau de positions, un cadre), les triangles
manquants relient des positions éloignées ; ils sont obtenus à partir des triangles de Delaunay des positions situées
sur la bordure des triangles déjà trouvés. L'opération n'accepte une triangulation que si celle-ci couvre exactement
l'enveloppe convexe. Dans le cas contraire, l'entité reçoit une erreur, et jamais une enveloppe erronée.

L'érosion procède par itérations, jusqu'à ce que plus rien ne change. GEOS retire un triangle à la fois ; une
itération retire simultanément tous les triangles dont l'arête de bordure est plus longue que toutes les autres
arêtes qui les entourent. L'ordre de retrait demeure donc celui de GEOS partout où il a une incidence sur le résultat.

L'opération a été comparée à GEOS sur 30 ensembles aléatoires de 20 à 600 positions (répartitions uniformes, en
grappes, en L, en anneaux, en C, en grilles). Avec `R = 0.2`, les 30 enveloppes sont identiques (`ST_Equals`). Avec
`R = 0`, 28 sont identiques. Les 2 autres sont des grilles régulières, dont la triangulation de Delaunay n'est pas
unique (quatre positions sur un même cercle) : les diagonales retenues diffèrent. **Limite actuelle :** le calcul
ralentit lorsque de nombreuses positions sont en position convexe (des milliers sur un cercle), car leurs voisins de
Delaunay sont éloignés.

---

Soit dix points et une ligne :

```mdtest-input places.json
{"fid":1,"geometry":{"type":"MultiPoint","coordinates":[[-71.30,46.80],[-71.26,46.80],[-71.26,46.84],[-71.22,46.84],[-71.22,46.80],[-71.18,46.80],[-71.18,46.88],[-71.30,46.88],[-71.24,46.87],[-71.29,46.83]]}}
{"fid":2,"geometry":{"type":"LineString","coordinates":[[-71.3,46.9],[-71.2,46.9]]}}
```

L'enveloppe la plus concave suit les encoches, et la ligne demeure une ligne :

```mdtest-command dir=lib
sh ../scripts/geo-concavehull.sh 0 ~/places.json ~/h.bsup 2> /dev/null
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values {fid, wkt:st_astext(geometry)}" ~/h.bsup
```
```mdtest-output
{fid:1,wkt:"MULTIPOLYGON(((-71.3 46.8,-71.26 46.8,-71.22 46.8,-71.18 46.8,-71.22 46.84,-71.18 46.88,-71.24 46.87,-71.26 46.84,-71.3 46.88,-71.29 46.83,-71.3 46.8)))"}
{fid:2,wkt:"LINESTRING(-71.3 46.9,-71.2 46.9)"}
```

Les dix positions deviennent toutes des sommets de l'enveloppe ; aucune ne reste à l'intérieur. Le polygone obtenu
est celui que produit `ConcaveHull` de GEOS avec 0 (le même anneau, parcouru dans le sens inverse). Même avec R = 0,
le résultat est un seul polygone sans trous, car un triangle dont le troisième sommet se trouve déjà sur la bordure
est conservé.

---

Avec `R = 1`, le résultat est l'enveloppe convexe :

```mdtest-command dir=lib
sh ../scripts/geo-concavehull.sh 1 ~/places.json ~/h.bsup 2> /dev/null
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "where fid == 1 | values {points:len(geometry.coordinates[0][0]), km2:round(st_area(geometry) / 1000.0) / 1000.0}" ~/h.bsup
```
```mdtest-output
{points:7,km2:81.419}
```

Les 7 positions comprennent les 4 coins du rectangle de 0,12 sur 0,08 degré, la position de fermeture et les deux
points situés sur son côté inférieur, (-71,26 ; 46,80) et (-71,22 ; 46,80). Contrairement à
[st_convexhull](../functions/st_hulls.md#st_convexhull), qui écarte les positions alignées, l'enveloppe les conserve,
comme GEOS.

## Voir aussi {#see-also}

- [st_convexhull](../functions/st_hulls.md), l'enveloppe convexe d'une géométrie
- [geo_voronoi, geo_delaunay](../operators/geo_voronoi.md), pour les points d'une couche
- [ST_ConcaveHull](https://postgis.net/docs/ST_ConcaveHull.html) de PostGIS
