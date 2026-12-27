# geo_knn {#geo_knn}

*Opérateurs*

Plus proches voisins : les N points d'une couche les plus proches de chaque point, exacts, sur l'ellipsoïde WGS 84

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

Bibliothèque : `geo-knn.spq` (avec `geo-types.spq`, `geo.spq`).  Équivalent dans PostGIS : `ORDER BY geom <-> point LIMIT N` sur un index
GiST (KNN), ou une jointure `LATERAL` pour chaque point.

## Description {#description}

`geo_prepare_knn` place chaque point d'une couche dans sa cellule de la grille de geo.spq à chacun des 16 niveaux (des
cellules de 32° jusqu'à environ 0,001°), et compte les points de chaque cellule.  Les deux tables sont communes à toutes
les couches (chaque ligne porte sa couche) ; créez-les une fois, triées par `key`.

`geo_knn <layer>, <N>` donne, pour chaque point d'entrée, les `<N>` points de la couche les plus proches (1 ≤ N ≤ 100) :
`rang` 1 est le plus proche, `d` la distance géodésique en mètres (`geo_geodesic`), les égalités départagées par `tid`.
Une couche de moins de N points les donne tous.  `geo_knn_others` sert pour les points de la couche elle-même
(`pid` = `tid`) : un point n'est pas son propre voisin.

Les lignes sortent triées par `pid`, puis par `rang`, quel que soit le nombre de fils d'exécution (`SUPER_THREADS`) :
l'opérateur passe par des opérateurs fork et des agrégations, dont l'ordre de sortie dépend du minutage des fils ; il trie
donc son résultat.

Deux passes, sans boucle :
1. pour chaque point, le niveau le plus fin dont le bloc de 3 × 3 cellules autour du point contient au moins N points
   (d'après les comptes) ; la N-ième distance parmi eux borne la distance du vrai N-ième voisin ;
2. les points du bloc, au niveau le plus fin dont les cellules contiennent le disque de ce rayon : chaque point plus
   proche que la borne s'y trouve, et leurs distances, triées, donnent les N plus proches.

Quand même le bloc le plus grossier (3 × 3 cellules de 32°, 96° de large) contient moins de N points, ou est trop petit
pour le disque, chaque point de la couche est un candidat : une couche clairsemée, ou un point éloigné de la couche, coûte
plus cher, mais obtient tout de même ses N plus proches.

Le résultat est exact, pas approché : les tests le comparent à toutes les paires.

Les points sont en longitude et latitude, la grille en degrés et `d` en mètres géodésiques.  Un point dont la `lon` n'est
pas dans [-180, 180] ou dont la `lat` n'est pas dans [-90, 90], comme des coordonnées projetées en mètres, est une erreur
qui nomme sa ligne, dans la sortie de `geo_prepare_knn` (le point est alors écarté des tables) et dans celle de
`geo_knn` : convertissez d'abord une couche projetée, avec `st_transform(g, srid, 4326)` (voir
[st_transform](../functions/st_transform.md)).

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

`geo_knn_points` contient 96 lignes, une par lieu et par niveau (6 × 16) ; les 50 comptes sont les cellules qui contiennent
au moins un lieu, moins de 96 parce que des lieux proches partagent leurs cellules aux niveaux les plus grossiers.

---

Les deux lieux les plus proches de chaque école, avec la distance en mètres :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -s -c "from ecoles | geo_knn 'lieux', 2 | values {pid, tid, rang, d:round(d)}"
```
```mdtest-output
{pid:1,tid:1,rang:1,d:361.}
{pid:1,tid:3,rang:2,d:567.}
{pid:2,tid:5,rang:1,d:1866.}
{pid:2,tid:4,rang:2,d:6211.}
```

Les distances concordent au mètre près avec `geod` de PROJ (361,3 ; 567,2 ; 1 866,5 et 6 211,1 m).  Il n'y a pas de distance
maximale : chaque école obtient ses N lignes, si loin que soient les lieux ; filtrez sur `d` pour ne garder que les lieux
proches.

---

L'autre lieu le plus proche de chaque lieu :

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

La relation n'est pas réciproque : le Parlement (2) est le lieu le plus proche du musée (4), mais son propre plus proche est
le Château (1).  Être le plus proche ne dit rien de la proximité : le lieu le plus proche de l'aéroport est à 9 km.

## Usages courants {#common-uses}

*La vitesse à grande échelle : [Voisins et grappes](../../benchmarks.md#neighbours-and-clusters) dans les Bancs d'essai.*

Huit bornes de recharge et trois écoles à Québec (positions fictives) :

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

**La borne de recharge la plus proche de chaque école**, et à quelle distance :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -s -c "from ecoles_q | geo_knn 'bornes', 1 | values {school:pid, station:tid, m:round(d)} | sort school"
```
```mdtest-output
{school:101,station:1,m:2882.}
{school:102,station:5,m:2544.}
{school:103,station:6,m:1889.}
```

---

**Combien de bornes à moins de 5 km de chaque école?**  Prenez assez de voisins, puis gardez ceux qui sont à moins de cette distance :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -s -c "from ecoles_q | geo_knn 'bornes', 8 | where d <= 5000.0 | aggregate stations:=count() by school:=pid | sort school"
```
```mdtest-output
{school:101,stations:2}
{school:102,stations:2}
{school:103,stations:3}
```

---

**À quel point chaque borne est-elle isolée?**  La distance à l'autre borne la plus proche, la plus grande d'abord (là où une nouvelle borne aiderait le plus) :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -s -c "from bornes | values {pid:tid, lon, lat} | geo_knn_others 'bornes', 1 | values {station:pid, km:round(d / 100) / 10} | sort -r km | head 3"
```
```mdtest-output
{station:8,km:5.8}
{station:1,km:4.5}
{station:4,km:4.5}
```
