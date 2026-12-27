# geo_dbscan, geo_cluster_within {#geo_dbscan-geo_cluster_within}

*Opérateurs*

Grappes de densité (DBSCAN) et groupes de points liés à moins d'une distance

## Synopsis {#synopsis}

```
geo_dbscan <layer>, <eps>, <minpts>
geo_cluster_within <layer>, <eps>
```
```
entrée:  {pid: any, lon: float64, lat: float64}     (points de la couche : pid est leur tid ; toute la couche ou une partie)
sortie:  {pid, cluster, core: bool}                  (cluster null : bruit)
```

Bibliothèque : `geo-knn.spq` (avec `geo-types.spq`, `geo.spq`) ; la couche est préparée par [geo_prepare_knn](geo_knn.md).  Équivalents dans
PostGIS : `ST_ClusterDBSCAN(geom, eps, minpoints) OVER ()` et `ST_ClusterWithin`.

## Description {#description}

Deux points sont **voisins** quand ils sont à moins de `<eps>` mètres l'un de l'autre (distance géodésique).  Un point est
un **point central** quand il a au moins `<minpts>` points à moins de `<eps>`, lui compris.  Les points centraux voisins, de
proche en proche, forment une **grappe** ; un point qui n'est pas central rejoint la grappe d'un point central voisin (le
plus petit numéro de grappe quand il en a plusieurs), et un point proche d'aucun point central est du **bruit** (`cluster`
null).  `cluster` est le plus petit `pid` parmi les points centraux de la grappe ; les numéros ne dépendent donc pas de
l'ordre de l'entrée.

`geo_cluster_within <layer>, <eps>` est DBSCAN avec `<minpts>` 1 : chaque point est central, et les grappes sont les
groupes de points liés par des voisins à moins de `<eps>`.

Les lignes sortent triées par `pid`, quel que soit le nombre de fils d'exécution (`SUPER_THREADS`).

Seuls les points donnés comptent : un point de la couche laissé hors de l'entrée n'est pas un voisin ; un filtre (une
catégorie de lieux, une région) donne donc les grappes de cette partie seule.

**Méthode, sans boucle.**  Les voisins viennent des cellules de `geo_knn_points` (le bloc de cellules autour de chaque
point, au niveau de `<eps>`).  Les grappes sont les composantes connexes des points centraux, trouvées par 10 tours de
passage de messages : chaque point central envoie son numéro à ses voisins et garde le plus petit qu'il reçoit ; un point
central dont le numéro a baissé le transmet au point central dont il avait le numéro (*accrochage* : des arbres entiers se
joignent, pas seulement des voisins) ; et, deux fois, chaque point central prend le numéro du point central dont il a le
numéro (*saut de pointeurs*).  La distance que parcourt un numéro double à chaque tour ; 10 tours joignent donc des chaînes
de milliers de points (8 ont suffi pour 62 253 lacs à 2 km, et pour une chaîne de 3 000 points espacés de 100 m, numérotés
au hasard).  Une dernière passe vérifie qu'aucun numéro ne change plus ; sinon, les lignes des points concernés sont des
erreurs (`not converged`), jamais une grappe fausse.

La mémoire croît avec le nombre de points et de tours : environ 3 Ko par point et par tour (1,2 Go pour 15 000
restaurants à 300 m ; voir aussi les [Bancs d'essai](../../benchmarks.md#neighbours-and-clusters)).

`validation/knn/validate.sh` compare les grappes avec un DBSCAN calculé sur toutes les paires, pour 3 000 points (tous, et
un sur trois ; `<eps>` 1,5 et 20 km ; `<minpts>` 1 et 4).

Les points sont en longitude et latitude : un point dont la `lon` n'est pas dans [-180, 180] ou dont la `lat` n'est pas
dans [-90, 90], comme des coordonnées projetées en mètres, est une erreur qui nomme sa ligne (convertissez-les d'abord
avec [st_transform](../functions/st_transform.md)).

Différences avec PostGIS :
- `<eps>` est en mètres, géodésique ; `ST_ClusterDBSCAN` travaille sur `geometry`, son `eps` est donc dans les unités des
  coordonnées (des degrés en longitude et latitude) ;
- `cluster` est le plus petit `pid` des points centraux de la grappe, pas un numéro à partir de 0 dans l'ordre des lignes ;
- un point qui n'est pas central et qui est proche des points centraux de plusieurs grappes rejoint toujours celle du plus
  petit numéro.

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

Créez une base de données et préparez les lieux comme couche `lieux` :

```mdtest-command dir=lib
super db init -q ~/lake
for t in "key geo_knn_points" "key geo_knn_counts" "tid lieux"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use lieux ~/lieux.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from lieux | values {layer:'lieux', tid, lon, lat} | geo_prepare_knn"
```
```mdtest-output
```

---

Au moins 3 lieux à moins de 1,2 km : le Château, le Parlement et la gare sont des points centraux (chacun a les deux autres
à moins de 1,2 km) ; le musée, à 1,2 km du Parlement seulement, rejoint leur grappe sans être central ; l'université et
l'aéroport sont du bruit :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -s -c "from lieux | values {pid:tid, lon, lat} | geo_dbscan 'lieux', 1200, 3 | sort pid"
```
```mdtest-output
{pid:1,cluster:1,core:true}
{pid:2,cluster:1,core:true}
{pid:3,cluster:1,core:true}
{pid:4,cluster:1,core:false}
{pid:5,cluster:null,core:false}
{pid:6,cluster:null,core:false}
```

Le musée entre de justesse, à 16 m près (1 184 m du Parlement) : avec un `<eps>` de 1 150, il est du bruit, et les trois
points centraux restent une grappe.  Laissez le Parlement hors de l'entrée (`where tid != 2`) et chaque lieu devient du
bruit : le Château et la gare n'ont que l'un l'autre à moins de 1,2 km.

---

Liés à moins de 5 km : l'université est à 4,4 km du musée, l'aéroport à 9 km de l'université :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -s -c "from lieux | values {pid:tid, lon, lat} | geo_cluster_within 'lieux', 5000 | sort pid"
```
```mdtest-output
{pid:1,cluster:1,core:true}
{pid:2,cluster:1,core:true}
{pid:3,cluster:1,core:true}
{pid:4,cluster:1,core:true}
{pid:5,cluster:1,core:true}
{pid:6,cluster:6,core:true}
```

Les liens s'enchaînent : le Château et l'université, à 6,3 km l'un de l'autre, partagent une grappe par l'intermédiaire du
musée ; la largeur d'une grappe n'est donc pas bornée par `<eps>`.  L'aéroport, seul, reçoit son propre `pid` comme numéro.

## Usages courants {#common-uses}

*La vitesse à grande échelle : [Voisins et grappes](../../benchmarks.md#neighbours-and-clusters) dans les Bancs d'essai.*

![Carte de Québec et de Lévis : 1 409 commerces d'OpenStreetMap, dont 584 dans 22 grappes trouvées par DBSCAN (200 m, 10 commerces), tracées comme enveloppes convexes ; la plus grande, 113 commerces, dans Saint-Jean-Baptiste et Montcalm, dans la haute-ville, puis le Vieux-Québec (74), Saint-Roch (44) et Limoilou (41)](../../images/maps/shops-dbscan-quebec-city.svg)

<small>Données : © les contributeurs d'OpenStreetMap, Open Database License (ODbL) 1.0 (https://www.openstreetmap.org/copyright), par l'API Overpass. Consulté le 2026-12-25. Modifié : commerces comptés par hexagone de 0,01 km² seulement.</small><br>
<small>Limites : Découpages administratifs (SDA), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25.</small><br>
<small>Hydrographie : Géobase du réseau hydrographique du Québec (GRHQ), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25.</small>

Les secteurs commerciaux de Québec, sans en choisir le nombre : avec au moins 10 commerces à moins de 200 m pour un point
central, DBSCAN trouve 22 grappes, qui regroupent 584 des 1 409 commerces ; les 825 autres sont du bruit, des commerces le
long des rues.  La plus grande, 113 commerces, couvre Saint-Jean-Baptiste et Montcalm, dans la haute-ville ; le
Vieux-Québec (74), Saint-Roch (44) et Limoilou (41) suivent, tous à moins de 2 km, puis les centres commerciaux de
Lebourgneuf (35) et de Sainte-Foy (27).  `data/` ne contient que des comptes (aucune position de commerce) : chaque
commerce est placé au centre de son hexagone de 0,01 km² (environ 60 m de large), un point par commerce ; plusieurs
commerces partagent donc un point.  La requête de la carte, sur l'extrait :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I st.spq -I st-extra.spq -I geo-hex.spq -o ~/shops.bsup -c "sort c, r | unnest k:=_st_range(n) with c, r
  | values geo_hex_center(c, r, 0.01) | aggregate a:=collect(this) | unnest i:=_st_range(len(a)) with a | values {tid:i + 1, lon:a[i][0], lat:a[i][1]}" ../../../../data/osm/quebec-city-shops-hex.jsonl
super db init -q ~/slake
for t in "key geo_knn_points" "key geo_knn_counts" "tid shops"; do super db -attach ~/slake create -q -orderby $t; done
super db -attach ~/slake load -q -use shops ~/shops.bsup
super db -attach ~/slake -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from shops | values {layer:'shops', tid, lon, lat} | geo_prepare_knn"
super db -attach ~/slake -I geo-types.spq -I geo.spq -I geo-knn.spq -s -c "from shops | values {pid:tid, lon, lat} | geo_dbscan 'shops', 200, 10
  | aggregate shops:=count() by cluster | sort -r shops | head 6"
```
```mdtest-output
{cluster:null,shops:825}
{cluster:890,shops:113}
{cluster:1125,shops:74}
{cluster:943,shops:44}
{cluster:895,shops:41}
{cluster:514,shops:35}
```

La première ligne est le bruit.  La carte est tracée par [`scripts/maps/dbscan-shops.sh`](../../scripts/maps/dbscan-shops.sh)
(`sh doc/book-spatial/src/scripts/maps/dbscan-shops.sh data map.svg` à la racine du dépôt), qui trace aussi chaque grappe
comme l'enveloppe convexe de ses commerces (`st_convexhull`), à partir de l'extrait que
[`scripts/maps/fetch-patterns.sh`](../../scripts/maps/fetch-patterns.sh) écrit dans `data/`.

Employez DBSCAN pour trouver des groupes de points sans en choisir le nombre : un point qui a au moins `minpts` points à
moins de `eps` mètres est un point central, et les points à portée d'un point central rejoignent sa grappe ; les autres
sont du bruit (`cluster` null).  `geo_cluster_within` applique la règle plus simple : des points enchaînés par des écarts
d'au plus `eps`.

Des points inventés à Québec : 20 terrains contaminés, dont 12 groupés autour de l'ancien secteur industriel de
Saint-Roch, et 20 autres bâtiments :

```mdtest-input sites.json
{"tid":1,"kind":"site","lon":-71.2271,"lat":46.8122}
{"tid":2,"kind":"site","lon":-71.2232,"lat":46.8116}
{"tid":3,"kind":"site","lon":-71.2246,"lat":46.8139}
{"tid":4,"kind":"site","lon":-71.2303,"lat":46.8151}
{"tid":5,"kind":"site","lon":-71.2306,"lat":46.8145}
{"tid":6,"kind":"site","lon":-71.2302,"lat":46.8117}
{"tid":7,"kind":"site","lon":-71.2259,"lat":46.8176}
{"tid":8,"kind":"site","lon":-71.2295,"lat":46.8128}
{"tid":9,"kind":"site","lon":-71.2235,"lat":46.8186}
{"tid":10,"kind":"site","lon":-71.2241,"lat":46.8142}
{"tid":11,"kind":"site","lon":-71.2193,"lat":46.8114}
{"tid":12,"kind":"site","lon":-71.2207,"lat":46.8133}
{"tid":13,"kind":"site","lon":-71.2784,"lat":46.7718}
{"tid":14,"kind":"site","lon":-71.2537,"lat":46.8416}
{"tid":15,"kind":"site","lon":-71.2729,"lat":46.8182}
{"tid":16,"kind":"site","lon":-71.2042,"lat":46.7972}
{"tid":17,"kind":"site","lon":-71.2178,"lat":46.7663}
{"tid":18,"kind":"site","lon":-71.2911,"lat":46.7806}
{"tid":19,"kind":"site","lon":-71.1979,"lat":46.8028}
{"tid":20,"kind":"site","lon":-71.2529,"lat":46.8186}
{"tid":21,"kind":"building","lon":-71.232,"lat":46.79}
{"tid":22,"kind":"building","lon":-71.1808,"lat":46.8299}
{"tid":23,"kind":"building","lon":-71.2634,"lat":46.8174}
{"tid":24,"kind":"building","lon":-71.2212,"lat":46.8475}
{"tid":25,"kind":"building","lon":-71.1906,"lat":46.7888}
{"tid":26,"kind":"building","lon":-71.153,"lat":46.7718}
{"tid":27,"kind":"building","lon":-71.2373,"lat":46.8357}
{"tid":28,"kind":"building","lon":-71.2772,"lat":46.8089}
{"tid":29,"kind":"building","lon":-71.2941,"lat":46.8268}
{"tid":30,"kind":"building","lon":-71.1853,"lat":46.8173}
{"tid":31,"kind":"building","lon":-71.1687,"lat":46.7914}
{"tid":32,"kind":"building","lon":-71.1957,"lat":46.8194}
{"tid":33,"kind":"building","lon":-71.213,"lat":46.8056}
{"tid":34,"kind":"building","lon":-71.174,"lat":46.8545}
{"tid":35,"kind":"building","lon":-71.2289,"lat":46.8264}
{"tid":36,"kind":"building","lon":-71.2909,"lat":46.8301}
{"tid":37,"kind":"building","lon":-71.2029,"lat":46.8593}
{"tid":38,"kind":"building","lon":-71.1767,"lat":46.7885}
{"tid":39,"kind":"building","lon":-71.2421,"lat":46.8269}
{"tid":40,"kind":"building","lon":-71.2966,"lat":46.8062}
```
```mdtest-command dir=lib
super db -attach ~/lake create -q -orderby tid sites
super db -attach ~/lake load -q -use sites ~/sites.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from sites | where kind == 'site' | values {layer:'sites', tid, lon, lat} | geo_prepare_knn"
super db -attach ~/lake -s -c "from sites | where kind == 'site' | count()"
```
```mdtest-output
20
```

---

**Les points chauds de terrains contaminés comme grappes** : au moins 4 terrains à moins de 500 m les uns des autres :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -s -c "from sites | where kind == 'site' | values {pid:tid, lon, lat} | geo_dbscan 'sites', 500, 4 | aggregate n:=count(), core:=sum(core ? 1 : 0) by cluster | sort cluster"
```
```mdtest-output
{cluster:1,n:12,core:11}
{cluster:null,n:8,core:0}
```

Une seule grappe, à Saint-Roch ; la grappe null est le bruit, les terrains dispersés.

---

**Les terrains enchaînés par des écarts d'au plus 1 km**, chaque groupe avec sa taille, le plus grand d'abord :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -s -c "from sites | where kind == 'site' | values {pid:tid, lon, lat} | geo_cluster_within 'sites', 1000 | aggregate n:=count() by cluster | sort -r n | head 3"
```
```mdtest-output
{cluster:1,n:12}
{cluster:16,n:2}
{cluster:13,n:1}
```
