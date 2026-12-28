# geo_knn {#geo_knn}

*Opérateurs*

Détermine, pour chaque point, les N points les plus proches d'une couche, de façon exacte, sur l'ellipsoïde WGS 84

## Synopsis {#synopsis}

```
geo_prepare_knn
geo_knn <layer>, <N>
geo_knn_others <layer>, <N>
```
```
geo_prepare_knn   entrée: {layer: string, tid: any, lon: float64, lat: float64}
                  sortie: lignes des tables geo_knn_points et geo_knn_counts (à charger)
geo_knn           entrée: {pid: any, lon: float64, lat: float64}
                  sortie: {pid, tid, rang: int64, d: float64}    (N lignes par point)
```

Bibliothèque : `geo-knn.spq` (avec `geo-types.spq`, `geo.spq`). Équivalent PostGIS : `ORDER BY geom <-> point LIMIT N`
sur un index GiST (KNN), ou une jointure `LATERAL` pour chaque point.

## Description {#description}

`geo_prepare_knn` place chaque point d'une couche dans sa cellule de la grille de geo.spq, à chacun des 16 niveaux (des
cellules de 32° jusqu'à environ 0,001°), puis dénombre les points de chaque cellule. Toutes les couches partagent les
deux tables, et chaque ligne indique sa couche. Créez ces tables une seule fois, triées par `key`.

Pour chaque point d'entrée, `geo_knn <layer>, <N>` renvoie les `<N>` points de la couche les plus proches (1 ≤ N ≤ 100).
Le `rang` 1 désigne le plus proche, et `d` donne la distance géodésique en mètres (`geo_geodesic`) ; `tid` départage les
égalités. Si la couche compte moins de N points, ils sont tous renvoyés. `geo_knn_others` traite les points de la couche
elle-même (`pid` = `tid`) : un point n'y est jamais son propre voisin.

Les lignes sont produites triées par `pid`, puis par `rang`, quel que soit le nombre de fils d'exécution
(`SUPER_THREADS`). L'opérateur fait en effet appel à des opérateurs fork et à des agrégations, dont l'ordre de sortie
dépend de l'ordonnancement des fils ; il trie donc son résultat.

Le calcul s'effectue en deux passes, sans boucle :
1. pour chaque point, l'opérateur cherche le niveau le plus fin où le bloc de 3 × 3 cellules qui entoure le point
   contient au moins N points (d'après les dénombrements). La N-ième distance parmi ces points majore la distance du
   vrai N-ième voisin ;
2. il examine ensuite les points du bloc, au niveau le plus fin dont les cellules contiennent le disque de ce rayon.
   Tout point plus proche que la borne s'y trouve forcément : le tri de leurs distances donne les N plus proches.

Si même le bloc le plus grossier (3 × 3 cellules de 32°, soit 96° de large) contient moins de N points, ou s'il est trop
petit pour le disque, chaque point de la couche devient candidat. Le traitement d'une couche clairsemée, ou d'un point
éloigné de la couche, est donc plus coûteux, mais fournit tout de même les N plus proches voisins.

Le résultat est exact, et non approché : les tests le comparent à un calcul exhaustif sur toutes les paires.

Les points s'expriment en longitude et en latitude, la grille en degrés, et `d` en mètres géodésiques. Un point dont la
`lon` n'appartient pas à [-180, 180] ou dont la `lat` n'appartient pas à [-90, 90], comme des coordonnées projetées en
mètres, produit une erreur qui nomme sa ligne. Cette erreur apparaît dans la sortie de `geo_prepare_knn`, qui écarte
alors le point des tables, et dans celle de `geo_knn`. Convertissez donc d'abord une couche projetée avec
`st_transform(g, srid, 4326)` (voir [st_transform](../functions/st_transform.md)).

## Exemples {#examples}

---

```mdtest-input lieux.json
{"tid":1,"nom":"Château Frontenac","lon":-71.2056,"lat":46.8118}
{"tid":2,"nom":"Parlement","lon":-71.2141,"lat":46.8087}
{"tid":3,"nom":"Gare du Palais","lon":-71.2140,"lat":46.8173}
{"tid":4,"nom":"Musée des beaux-arts","lon":-71.2245,"lat":46.8008}
{"tid":5,"nom":"Université Laval","lon":-71.2757,"lat":46.7818}
{"tid":6,"nom":"Aéroport","lon":-71.3933,"lat":46.7911}
```
```mdtest-input ecoles.json
{"pid":1,"lon":-71.2100,"lat":46.8130}
{"pid":2,"lon":-71.3000,"lat":46.7800}
```

Créez une base de données et préparez les lieux comme couche `lieux` :

```mdtest-command dir=lib
super db init -q ~/lake
for t in "key geo_knn_points" "key geo_knn_counts" "tid lieux" "pid ecoles"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use lieux ~/lieux.json
super db -attach ~/lake load -q -use ecoles ~/ecoles.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from lieux | values {layer:'lieux', tid, lon, lat} | geo_prepare_knn"
super db -attach ~/lake -s -c "from geo_knn_counts | count()"
```
```mdtest-output
50
```

`geo_knn_points` contient 96 lignes, une par lieu et par niveau (6 × 16). Les 50 dénombrements correspondent aux
cellules qui contiennent au moins un lieu ; il y en a moins de 96, car des lieux proches partagent leurs cellules aux
niveaux les plus grossiers.

---

Cherchons les deux lieux les plus proches de chaque école, avec leur distance en mètres :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -s -c "from ecoles | geo_knn 'lieux', 2 | values {pid, tid, rang, d:round(d)}"
```
```mdtest-output
{pid:1,tid:1,rang:1,d:361.}
{pid:1,tid:3,rang:2,d:567.}
{pid:2,tid:5,rang:1,d:1866.}
{pid:2,tid:4,rang:2,d:6211.}
```

Les distances concordent au mètre près avec `geod` de PROJ (361,3 ; 567,2 ; 1 866,5 et 6 211,1 m). L'opérateur n'impose
aucune distance maximale : chaque école obtient ses N lignes, si loin que soient les lieux. Filtrez sur `d` pour ne
conserver que les lieux proches.

---

Cherchons, pour chaque lieu, l'autre lieu le plus proche :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -s -c "from lieux | values {pid:tid, lon, lat} | geo_knn_others 'lieux', 1 | values {pid, tid, d:round(d)}"
```
```mdtest-output
{pid:1,tid:2,d:735.}
{pid:2,tid:1,d:735.}
{pid:3,tid:1,d:886.}
{pid:4,tid:2,d:1184.}
{pid:5,tid:4,d:4443.}
{pid:6,tid:5,d:9039.}
```

La relation de plus proche voisin n'est pas symétrique : le Parlement (2) est le lieu le plus proche du musée (4), mais
son propre plus proche voisin est le Château (1). Le plus proche voisin n'est pas nécessairement proche : le lieu le
plus proche de l'aéroport se trouve à 9 km.

## Usages courants {#common-uses}

*Performances à grande échelle : [Voisins et grappes](../../benchmarks.md#neighbours-and-clusters) dans les Bancs
d'essai.*

Prenons huit bornes de recharge et trois écoles à Québec (positions fictives) :

```mdtest-input bornes.json
{"tid":1,"lon":-71.29,"lat":46.81}
{"tid":2,"lon":-71.23,"lat":46.82}
{"tid":3,"lon":-71.21,"lat":46.84}
{"tid":4,"lon":-71.33,"lat":46.78}
{"tid":5,"lon":-71.25,"lat":46.86}
{"tid":6,"lon":-71.18,"lat":46.80}
{"tid":7,"lon":-71.17,"lat":46.76}
{"tid":8,"lon":-71.24,"lat":46.74}
```
```mdtest-input ecoles-q.json
{"pid":101,"lon":-71.30,"lat":46.835}
{"pid":102,"lon":-71.28,"lat":46.85}
{"pid":103,"lon":-71.20,"lat":46.79}
```

Chargez les bornes et préparez-les comme couche `bornes` :

```mdtest-command dir=lib
for t in "tid bornes" "pid ecoles_q"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use bornes ~/bornes.json
super db -attach ~/lake load -q -use ecoles_q ~/ecoles-q.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from bornes | values {layer:'bornes', tid, lon, lat} | geo_prepare_knn"
super db -attach ~/lake -s -c "from bornes | count()"
```
```mdtest-output
8
```

---

**La borne de recharge la plus proche de chaque école**, et sa distance :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -s -c "from ecoles_q | geo_knn 'bornes', 1 | values {school:pid, station:tid, m:round(d)} | sort school"
```
```mdtest-output
{school:101,station:1,m:2882.}
{school:102,station:5,m:2544.}
{school:103,station:6,m:1889.}
```

---

**Combien de bornes se trouvent à moins de 5 km de chaque école ?** Demandez un nombre suffisant de voisins, puis
conservez ceux qui se trouvent à moins de cette distance :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -s -c "from ecoles_q | geo_knn 'bornes', 8 | where d <= 5000.0 | aggregate stations:=count() by school:=pid | sort school"
```
```mdtest-output
{school:101,stations:2}
{school:102,stations:2}
{school:103,stations:3}
```

---

**Quel est le degré d'isolement de chaque borne ?** Calculons la distance à l'autre borne la plus proche, en commençant
par la plus grande (là où une nouvelle borne serait le plus utile) :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -s -c "from bornes | values {pid:tid, lon, lat} | geo_knn_others 'bornes', 1 | values {station:pid, km:round(d / 100) / 10} | sort -r km | head 3"
```
```mdtest-output
{station:8,km:5.8}
{station:1,km:4.5}
{station:4,km:4.5}
```
