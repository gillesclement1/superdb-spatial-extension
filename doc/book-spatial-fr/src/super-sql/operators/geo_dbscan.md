# geo_dbscan, geo_cluster_within {#geo_dbscan-geo_cluster_within}

*Opérateurs*

Forment des grappes fondées sur la densité (DBSCAN) et des groupes de points reliés à moins d'une distance donnée

## Synopsis {#synopsis}

```
geo_dbscan <layer>, <eps>, <minpts>
geo_cluster_within <layer>, <eps>
```
```
entrée:  {pid: any, lon: float64, lat: float64}     (points de la couche : pid est leur tid ; toute la couche ou une partie)
sortie:  {pid, cluster, core: bool}                  (cluster null : bruit)
```

Bibliothèque : `geo-knn.spq` (avec `geo-types.spq`, `geo.spq`) ; préparez la couche avec
[geo_prepare_knn](geo_knn.md). Équivalents PostGIS : `ST_ClusterDBSCAN(geom, eps, minpoints) OVER ()` et
`ST_ClusterWithin`.

## Description {#description}

Deux points sont **voisins** quand moins de `<eps>` mètres les séparent (distance géodésique). Un point est un
**point central** quand il compte au moins `<minpts>` points à moins de `<eps>`, lui compris. De proche en proche, les
points centraux voisins forment une **grappe**. Un point qui n'est pas central rejoint la grappe d'un point central
voisin (celle de plus petit numéro s'il en a plusieurs). Un point éloigné de tout point central constitue du
**bruit** (`cluster` null). `cluster` reçoit le plus petit `pid` des points centraux de la grappe : les numéros ne
dépendent donc pas de l'ordre de l'entrée.

`geo_cluster_within <layer>, <eps>` applique DBSCAN avec `<minpts>` égal à 1 : chaque point est alors central, et les
grappes réunissent les points reliés par une chaîne de voisins à moins de `<eps>`.

Les lignes sortent triées par `pid`, quel que soit le nombre de fils d'exécution (`SUPER_THREADS`).

Seuls les points fournis en entrée comptent : un point de la couche absent de l'entrée n'est pas pris comme voisin. Un
filtre (sur une catégorie de lieux ou une région, par exemple) donne donc les grappes de cette seule partie.

**Méthode, sans boucle.** Les voisins proviennent des cellules de `geo_knn_points`, soit le bloc de cellules autour de
chaque point, au niveau correspondant à `<eps>`. Les grappes sont les composantes connexes des points centraux, que
l'opérateur détermine en 10 itérations de passage de messages. Chaque point central envoie son numéro à ses voisins et
garde le plus petit qu'il reçoit. Un point central dont le numéro a baissé transmet ce numéro au point central dont il
portait l'ancien numéro (*accrochage*) : des arbres entiers fusionnent ainsi, et non seulement des voisins. Enfin, à
deux reprises, chaque point central prend le numéro du point central dont il porte le numéro (*saut de pointeurs*). La
distance que parcourt un numéro double à chaque itération : 10 itérations suffisent donc à relier des chaînes de
milliers de points. Il en a fallu 8 pour 62 253 lacs à 2 km, comme pour une chaîne de 3 000 points espacés de 100 m et
numérotés au hasard. Une dernière passe vérifie qu'aucun numéro ne change plus. Sinon, les lignes des points concernés
deviennent des erreurs (`not converged`) : l'opérateur ne produit jamais de grappe erronée.

La mémoire croît avec le nombre de points et d'itérations : environ 3 Ko par point et par itération, soit 1,2 Go pour
15 000 restaurants à 300 m (voir aussi les [Bancs d'essai](../../benchmarks.md#neighbours-and-clusters)).

`validation/knn/validate.sh` compare les grappes à celles d'un DBSCAN calculé sur toutes les paires, pour 3 000 points
(tous les points, puis un sur trois ; `<eps>` de 1,5 et de 20 km ; `<minpts>` de 1 et de 4).

Les points s'expriment en longitude et en latitude. Un point dont la `lon` sort de [-180, 180] ou dont la `lat` sort
de [-90, 90], comme des coordonnées projetées en mètres, produit une erreur qui désigne sa ligne. Convertissez d'abord
ces coordonnées avec [st_transform](../functions/st_transform.md).

Différences avec PostGIS :
- `<eps>` s'exprime en mètres, en distance géodésique. `ST_ClusterDBSCAN` travaille sur le type `geometry` : son
  `eps` s'exprime donc dans l'unité des coordonnées (en degrés pour la longitude et la latitude) ;
- `cluster` reçoit le plus petit `pid` des points centraux de la grappe, et non un numéro compté à partir de 0 dans
  l'ordre des lignes ;
- un point non central, proche des points centraux de plusieurs grappes, rejoint toujours la grappe de plus petit
  numéro.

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

Créez une base de données et préparez les lieux sous forme de couche `lieux` :

```mdtest-command dir=lib
super db init -q ~/lake
for t in "key geo_knn_points" "key geo_knn_counts" "tid lieux"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use lieux ~/lieux.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from lieux | values {layer:'lieux', tid, lon, lat} | geo_prepare_knn"
```
```mdtest-output
```

---

Exigeons au moins 3 lieux à moins de 1,2 km. Le Château, le Parlement et la gare deviennent des points centraux,
car chacun a les deux autres à moins de 1,2 km. Le musée, à moins de 1,2 km du seul Parlement, rejoint leur grappe
sans être central. L'université et l'aéroport constituent du bruit :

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

Le musée est inclus de justesse, avec une marge de 16 m (1 184 m du Parlement) : avec un `<eps>` de 1 150, il devient du
bruit, et les trois points centraux forment toujours une grappe. Si le Parlement est exclu de l'entrée
(`where tid != 2`), chaque lieu devient du bruit : le Château et la gare n'ont plus que l'un l'autre à moins de 1,2 km.

---

Regroupons maintenant les lieux reliés par des distances inférieures à 5 km. L'université se trouve à 4,4 km du musée, et l'aéroport, à 9 km de l'université :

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

Les liens sont transitifs : le Château et l'université, à 6,3 km l'un de l'autre, partagent une grappe par
l'intermédiaire du musée. La largeur d'une grappe n'est donc pas bornée par `<eps>`. L'aéroport, isolé, reçoit son
propre `pid` comme numéro.

## Usages courants {#common-uses}

*Performances à grande échelle : [Voisins et grappes](../../benchmarks.md#neighbours-and-clusters) dans les Bancs d'essai.*

![Carte de Québec et de Lévis : 1 409 commerces d'OpenStreetMap, dont 584 dans 22 grappes trouvées par DBSCAN (200 m, 10 commerces), tracées comme enveloppes convexes ; la plus grande, 113 commerces, dans Saint-Jean-Baptiste et Montcalm, dans la haute-ville, puis le Vieux-Québec (74), Saint-Roch (44) et Limoilou (41)](../../images/maps/shops-dbscan-quebec-city.svg)

<small>Données : © les contributeurs d'OpenStreetMap, Open Database License (ODbL) 1.0 (https://www.openstreetmap.org/copyright), par l'API Overpass. Consulté le 2026-12-25. Modifié : commerces comptés par hexagone de 0,01 km² seulement.</small><br>
<small>Limites : Découpages administratifs (SDA), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25.</small><br>
<small>Hydrographie : Géobase du réseau hydrographique du Québec (GRHQ), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25.</small>

DBSCAN détermine les secteurs commerciaux de Québec sans que leur nombre soit fixé à l'avance. Avec au moins 10
commerces à moins de 200 m pour définir un point central, il trouve 22 grappes, qui réunissent 584 des 1 409 commerces.
Les 825 autres constituent du bruit : ce sont des commerces dispersés le long des rues. La plus grande grappe, 113
commerces, couvre Saint-Jean-Baptiste et Montcalm, dans la haute-ville. Suivent le Vieux-Québec (74), Saint-Roch (44) et
Limoilou (41), tous à moins de 2 km, puis les centres commerciaux de Lebourgneuf (35) et de Sainte-Foy (27). `data/` ne
contient que des comptes, sans la position des commerces : chaque commerce est donc placé au centre de son hexagone de
0,01 km² (environ 60 m de large), à raison d'un point par commerce, si bien que plusieurs commerces partagent un même
point. Voici la requête de la carte, appliquée à l'extrait :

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

La première ligne correspond au bruit. Le script
[`scripts/maps/dbscan-shops.sh`](../../scripts/maps/dbscan-shops.sh) trace la carte
(`sh doc/book-spatial/src/scripts/maps/dbscan-shops.sh data map.svg` à la racine du dépôt), à partir de l'extrait que
[`scripts/maps/fetch-patterns.sh`](../../scripts/maps/fetch-patterns.sh) écrit dans `data/`. Il dessine aussi chaque
grappe sous forme d'enveloppe convexe de ses commerces (`st_convexhull`).

DBSCAN forme des groupes de points sans que leur nombre soit fixé à l'avance. Un point qui compte au moins `minpts`
points à moins de `eps` mètres devient un point central, et les points situés à cette distance de lui rejoignent sa
grappe ; les autres constituent du bruit (`cluster` null). `geo_cluster_within` applique une règle plus simple : il
réunit les points reliés par une chaîne de distances d'au plus `eps`.

Prenons des points fictifs à Québec : 20 terrains contaminés, dont 12 groupés autour de l'ancien secteur industriel
de Saint-Roch, et 20 autres bâtiments :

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

**Les points chauds de terrains contaminés, sous forme de grappes.** Exigeons au moins 4 terrains à moins de 500 m les uns des autres :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -s -c "from sites | where kind == 'site' | values {pid:tid, lon, lat} | geo_dbscan 'sites', 500, 4 | aggregate n:=count(), core:=sum(core ? 1 : 0) by cluster | sort cluster"
```
```mdtest-output
{cluster:1,n:12,core:11}
{cluster:null,n:8,core:0}
```

Une seule grappe se forme, à Saint-Roch. La grappe null regroupe le bruit, c'est-à-dire les terrains dispersés.

---

**Les terrains reliés par une chaîne de distances d'au plus 1 km.** Comptons les terrains de chaque groupe, du plus grand au plus petit :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -s -c "from sites | where kind == 'site' | values {pid:tid, lon, lat} | geo_cluster_within 'sites', 1000 | aggregate n:=count() by cluster | sort -r n | head 3"
```
```mdtest-output
{cluster:1,n:12}
{cluster:16,n:2}
{cluster:13,n:1}
```
