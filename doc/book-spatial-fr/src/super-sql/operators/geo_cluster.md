# geo_components, geo_cluster_intersecting, geo-kmeans.sh {#geo_components-geo_cluster_intersecting-geo-kmeanssh}

*Opérateurs et une opération en plusieurs étapes*

composantes connexes, grappes de polygones qui s'intersectent, et k-moyennes

## Synopsis {#synopsis}

```
geo_components                       entrée {pid, nb: [pid]}       sortie {pid, cluster}
geo_cluster_intersecting <layer>     (aucune entrée)               sortie {pid, cluster}
sh scripts/geo-kmeans.sh K INPUT OUTPUT                            entrée {pid, x, y}   sortie {pid, x, y, c}
```

Bibliothèque : `geo-cluster.spq` (avec `geo-types.spq`, `geo.spq`, `geo-rel.spq` et `geo-knn.spq`).  Équivalents PostGIS :
`ST_ClusterIntersectingWin(geom) OVER ()` (les groupes de l'agrégat `ST_ClusterIntersecting`) et
`ST_ClusterKMeans(geom, k) OVER ()`.  Pour des grappes de densité, voir [geo_dbscan, geo_cluster_within](geo_dbscan.md).

## geo_components {#geo_components}

*Opérateur*

Les composantes connexes d'un graphe donné en lignes `{pid, nb}` : `nb` énumère les `pid` liés à `pid`, dans un sens ou
dans l'autre (un lien donné une fois suffit), et peut être vide.  `cluster` est le plus petit `pid` de la composante.  Les
tours sont ceux de [geo_dbscan](geo_dbscan.md) (passage de messages, accrochage, saut de pointeurs, 10 tours) ; une ligne
dont le numéro changerait encore après eux est une erreur (« geo_components: not converged after 10 rounds »).

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I geo-cluster.spq -s -c "values {pid:1,nb:[2]}, {pid:2,nb:[]}, {pid:3,nb:[4]}, {pid:4,nb:[5]}, {pid:5,nb:[]}, {pid:9,nb:[]} | geo_components | sort pid"
```
```mdtest-output
{pid:1,cluster:1}
{pid:2,cluster:1}
{pid:3,cluster:3}
{pid:4,cluster:3}
{pid:5,cluster:3}
{pid:9,cluster:9}
```

5 rejoint la grappe 3 même si chaque lien n'est donné qu'une fois, dans un seul sens.  Un `pid` nommé seulement dans une
liste obtient tout de même sa ligne (les lignes de 2 et de 5 pourraient être omises) ; seul un point isolé comme 9 a besoin
d'une ligne à lui, avec un `nb` vide.

## geo_cluster_intersecting {#geo_cluster_intersecting}

*Opérateur*

Les polygones d'une couche qui s'intersectent, de proche en proche, forment une grappe ; `pid` est le `fid` du polygone,
`cluster` le plus petit `fid` de sa grappe, et un polygone qui n'en rencontre aucun autre est seul dans la sienne.  La
couche est préparée avec [geo_prepare](geo_prepare.md), et ses contacts avec elle-même sont chargés dans `geo_contacts`
(`geo_contacts L, L`) ; les paires dont les boîtes se rencontrent passent par [geo_relate](geo_relate.md), puis par
`geo_components`.  Des polygones seulement, comme pour `geo_relate`.  Comparé à GEOS (`ST_Intersects` sur chaque paire,
puis les composantes), sur 300 polygones aléatoires (202 grappes) : les mêmes grappes.

```mdtest-input blobs.json
{"fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]]}}
{"fid":2,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.2,46.85],[-71.1,46.85],[-71.1,46.95],[-71.2,46.95],[-71.2,46.85]]]]}}
{"fid":3,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.12,46.9],[-71.0,46.9],[-71.0,47.0],[-71.12,47.0],[-71.12,46.9]]]]}}
{"fid":4,"geometry":{"type":"MultiPolygon","coordinates":[[[[-70.8,46.8],[-70.7,46.8],[-70.7,46.9],[-70.8,46.9],[-70.8,46.8]]]]}}
{"fid":5,"geometry":{"type":"MultiPolygon","coordinates":[[[[-70.78,46.82],[-70.76,46.82],[-70.76,46.84],[-70.78,46.84],[-70.78,46.82]]]]}}
```

Les carrés 1 et 2 se touchent le long d'un côté, 2 et 3 se chevauchent ; 5 est à l'intérieur de 4 :

```mdtest-command dir=lib
super db init -q ~/lake
for t in "fid geo_rings" "eid geo_edges" "key geo_cells" "key geo_bands" "fid geo_boxes" "a geo_contacts" "fid blobs"; do
  super db -attach ~/lake create -q -orderby $t
done
super db -attach ~/lake load -q -use blobs ~/blobs.json
super db -attach ~/lake -I geo-rel.spq -o /dev/null -c "from blobs | values {layer:'b', fid, geometry} | geo_prepare"
super db -attach ~/lake -I geo-rel.spq -o /dev/null -c "geo_contacts 'b', 'b' | load geo_contacts"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I geo-cluster.spq -s -c "geo_cluster_intersecting 'b' | sort pid"
```
```mdtest-output
{pid:1,cluster:1}
{pid:2,cluster:1}
{pid:3,cluster:1}
{pid:4,cluster:4}
{pid:5,cluster:4}
```

Les carrés 1 et 3 ne se rencontrent pas (3 commence à -71,12°, à l'est du côté du carré 1 à -71,2°), et pourtant ils
partagent la grappe 1 par l'intermédiaire de 2 : comme avec [geo_cluster_within](geo_dbscan.md), les grappes s'enchaînent.
Se toucher le long d'un côté suffit pour se joindre, comme avec `ST_Intersects`.

## geo-kmeans.sh {#geo-kmeanssh}

*Opération en plusieurs étapes*

```
sh scripts/geo-kmeans.sh K INPUT OUTPUT
entrée:  points {pid, x, y}
sortie:  BSUP {pid, x, y, c}         (c de 0 à K - 1)
```

Les k-moyennes, planaires sur les coordonnées données, comme PostGIS sur `geometry` : en longitude et latitude, un degré de
longitude compte autant qu'un degré de latitude ; pour des distances en mètres, projetez d'abord (par exemple avec
[st_transform](../functions/st_transform.md) vers la conique conforme de Lambert du Québec, `32198` ; d'autres projections
s'ajouteront peu à peu, voir [Projections prises en charge](../functions/st_transform.md#supported-projections)).  Pour
des polygones, prenez un point par polygone (`st_centroid`, `st_pointonsurface`).

**Méthode.**  Les graines par parcours du plus éloigné d'abord : la première est le point le plus éloigné du centroïde,
chaque suivante le point le plus éloigné des graines déjà choisies (en cas d'égalité, le plus petit `pid`), 8 graines par
passe.  Puis l'algorithme de Lloyd : chaque centre est la moyenne de ses points, chaque point rejoint le centre le plus
proche (en cas d'égalité, la plus petite grappe), 10 tours par passe, jusqu'à ce qu'aucun point ne change de grappe.  Les
grappes sont numérotées dans l'ordre de leurs graines ; une grappe laissée vide disparaît.  PostGIS choisit ses graines
autrement : ses numéros, et sur de rares données son optimum local, peuvent différer.  Comparé au même algorithme en Python
sur 4 532 points en 9 groupes avec K = 8 : les mêmes grappes, et la même inertie (somme des carrés des distances aux
centres) que la meilleure de 20 initialisations aléatoires.

```mdtest-command dir=lib
echo '{pid:1,x:0,y:0} {pid:2,x:0.1,y:0} {pid:3,x:5,y:5} {pid:4,x:5.2,y:5} {pid:5,x:10,y:0} {pid:6,x:10,y:0.3}' > ~/pts.sup
sh ../scripts/geo-kmeans.sh 3 ~/pts.sup ~/k.bsup
super -s -c "values {pid, c} | sort pid" ~/k.bsup
```
```mdtest-output
{pid:1,c:0}
{pid:2,c:0}
{pid:3,c:2}
{pid:4,c:2}
{pid:5,c:1}
{pid:6,c:1}
```

La grappe 0 contient le point 1, le plus éloigné du centroïde (5,05 ; 1,72), donc la première graine ; la grappe 1, la paire
à x = 10, choisie ensuite.  Les numéros suivent les graines, non la position ni la taille ; ils peuvent donc changer quand
les données changent : comparez deux exécutions par leurs membres, pas par leurs numéros.

## Usages courants {#common-uses}

*La vitesse à grande échelle : [Voisins et grappes](../../benchmarks.md#neighbours-and-clusters) dans les Bancs d'essai.*

Regroupez ce qui se touche ou est lié : des milieux humides qui forment un seul complexe, des lacs reliés par des rivières,
des bornes regroupées en zones de service.

```mdtest-input milieux.json
{"fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.40,46.90],[-71.38,46.90],[-71.38,46.91],[-71.40,46.91],[-71.40,46.90]]]]}}
{"fid":2,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.38,46.905],[-71.36,46.905],[-71.36,46.92],[-71.38,46.92],[-71.38,46.905]]]]}}
{"fid":3,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.37,46.915],[-71.35,46.915],[-71.35,46.93],[-71.37,46.93],[-71.37,46.915]]]]}}
{"fid":4,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.30,46.95],[-71.28,46.95],[-71.28,46.96],[-71.30,46.96],[-71.30,46.95]]]]}}
```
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

---

**Quels lacs forment un même réseau?**  Chaque lac énumère les lacs où se jette sa décharge (`nb`) ; `geo_components` donne à chaque réseau le plus petit identifiant :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I geo-cluster.spq -s -c "
  values {pid:'Lac Delage', nb:['Lac Saint-Charles']}, {pid:'Lac Saint-Charles', nb:[]}, {pid:'Lac-Beauport', nb:[]}, {pid:'Lac Bonhomme', nb:['Lac-Beauport']}
  | geo_components | sort pid"
```
```mdtest-output
{pid:"Lac Bonhomme",cluster:"Lac Bonhomme"}
{pid:"Lac Delage",cluster:"Lac Delage"}
{pid:"Lac Saint-Charles",cluster:"Lac Delage"}
{pid:"Lac-Beauport",cluster:"Lac Bonhomme"}
```

---

**Quels milieux humides forment un même complexe?**  Quatre milieux humides inventés près du lac Saint-Charles ; les trois premiers se touchent de proche en proche :

```mdtest-command dir=lib
for t in "fid milieux"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use milieux ~/milieux.json
super db -attach ~/lake -I geo-rel.spq -o /dev/null -c "from milieux | values {layer:'mh', fid, geometry} | geo_prepare"
super db -attach ~/lake -I geo-rel.spq -o /dev/null -c "geo_contacts 'mh', 'mh' | load geo_contacts"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I geo-cluster.spq -s -c "geo_cluster_intersecting 'mh' | sort pid"
```
```mdtest-output
{pid:1,cluster:1}
{pid:2,cluster:1}
{pid:3,cluster:1}
{pid:4,cluster:4}
```

Les milieux humides 1, 2 et 3 forment un seul complexe (grappe 1) ; le milieu humide 4 est seul.

---

**Trois zones de service pour huit bornes de recharge**, par les k-moyennes sur leurs coordonnées projetées dans la conique conforme de Lambert du Québec (mètres) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values {pid:tid, p:st_transform(st_point(lon, lat), 4326, 32198)} | values {pid, x:p.coordinates[0], y:p.coordinates[1]}" ~/bornes.json > ~/bornes.sup
sh ../scripts/geo-kmeans.sh 3 ~/bornes.sup ~/zones.bsup
super -s -c "aggregate stations:=collect(pid) by c | sort c" ~/zones.bsup
```
```mdtest-output
{c:0,stations:[4,1]}
{c:1,stations:[7,6,8]}
{c:2,stations:[5,2,3]}
```

## Voir aussi {#see-also}

- [geo_dbscan, geo_cluster_within](geo_dbscan.md), des grappes de densité
- [geo_overlay](../multi-step/geo_overlay.md) : `union` avec une seule couche, l'agrégat `ST_Union(geom)`
- PostGIS [ST_ClusterIntersectingWin](https://postgis.net/docs/ST_ClusterIntersectingWin.html),
  [ST_ClusterKMeans](https://postgis.net/docs/ST_ClusterKMeans.html)
