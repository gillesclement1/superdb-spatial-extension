# geo_components, geo_cluster_intersecting, geo-kmeans.sh {#geo_components-geo_cluster_intersecting-geo-kmeanssh}

*Opérateurs et une opération en plusieurs étapes*

Calculent les composantes connexes d'un graphe, les grappes de polygones qui s'intersectent et les k-moyennes

## Synopsis {#synopsis}

```
geo_components                       entrée {pid, nb: [pid]}       sortie {pid, cluster}
geo_cluster_intersecting <layer>     (aucune entrée)               sortie {pid, cluster}
sh scripts/geo-kmeans.sh K INPUT OUTPUT                            entrée {pid, x, y}   sortie {pid, x, y, c}
```

Bibliothèque : `geo-cluster.spq` (avec `geo-types.spq`, `geo.spq`, `geo-rel.spq` et `geo-knn.spq`). Équivalents
PostGIS : `ST_ClusterIntersectingWin(geom) OVER ()` (les groupes de l'agrégat `ST_ClusterIntersecting`) et
`ST_ClusterKMeans(geom, k) OVER ()`. Pour des grappes fondées sur la densité, voir
[geo_dbscan, geo_cluster_within](geo_dbscan.md).

## geo_components {#geo_components}

*Opérateur*

Calcule les composantes connexes d'un graphe décrit par des lignes `{pid, nb}`. `nb` énumère les `pid` liés à `pid`,
dans un sens ou dans l'autre (il suffit de déclarer un lien une fois), et peut être vide. `cluster` reçoit le plus
petit `pid` de la composante. L'opérateur procède par itérations, comme [geo_dbscan](geo_dbscan.md) : passage
de messages, accrochage, saut de pointeurs, avec 10 itérations au plus. Une ligne dont le numéro changerait encore
après la dernière itération produit une erreur (« geo_components : not converged after 10 rounds »).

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

Le point 5 rejoint la grappe 3, même si chaque lien n'est déclaré qu'une fois, dans un seul sens. Un `pid` qui
figure seulement dans une liste de voisins obtient tout de même une ligne de sortie : les lignes d'entrée de 2 et de 5
pourraient donc être omises. Seul un point isolé, comme 9, exige sa propre ligne d'entrée, avec un `nb` vide.

## geo_cluster_intersecting {#geo_cluster_intersecting}

*Opérateur*

Regroupe en grappes les polygones d'une couche qui s'intersectent de proche en proche. `pid` reçoit le `fid` du
polygone, et `cluster`, le plus petit `fid` de sa grappe ; un polygone qui n'en rencontre aucun autre forme une grappe à
lui seul. Préparez d'abord la couche avec [geo_prepare](geo_prepare.md), puis chargez ses contacts avec elle-même dans
`geo_contacts` (`geo_contacts L, L`). Les paires dont les rectangles englobants se rencontrent sont examinées par
[geo_relate](geo_relate.md), puis regroupées par `geo_components`. Comme `geo_relate`, l'opérateur ne traite que des
polygones. Nous l'avons comparé à GEOS (`ST_Intersects` sur chaque paire, puis calcul des composantes) sur 300 polygones
aléatoires formant 202 grappes : les grappes sont identiques.

```mdtest-input blobs.json
{"fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]]}}
{"fid":2,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.2,46.85],[-71.1,46.85],[-71.1,46.95],[-71.2,46.95],[-71.2,46.85]]]]}}
{"fid":3,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.12,46.9],[-71.0,46.9],[-71.0,47.0],[-71.12,47.0],[-71.12,46.9]]]]}}
{"fid":4,"geometry":{"type":"MultiPolygon","coordinates":[[[[-70.8,46.8],[-70.7,46.8],[-70.7,46.9],[-70.8,46.9],[-70.8,46.8]]]]}}
{"fid":5,"geometry":{"type":"MultiPolygon","coordinates":[[[[-70.78,46.82],[-70.76,46.82],[-70.76,46.84],[-70.78,46.84],[-70.78,46.82]]]]}}
```

Les carrés 1 et 2 se touchent le long d'un côté, les carrés 2 et 3 se chevauchent, et le carré 5 se trouve à l'intérieur du carré 4 :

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

Les carrés 1 et 3 ne s'intersectent pas : le carré 3 commence à -71,12°, à l'est du côté du carré 1, situé à
-71,2°. Ils appartiennent pourtant tous deux à la grappe 1, par l'intermédiaire du carré 2 : comme avec
[geo_cluster_within](geo_dbscan.md), l'appartenance à une grappe est transitive. Comme avec `ST_Intersects`, il
suffit que deux polygones se touchent le long d'un côté pour appartenir à la même grappe.

## geo-kmeans.sh {#geo-kmeanssh}

*Opération en plusieurs étapes*

```
sh scripts/geo-kmeans.sh K INPUT OUTPUT
entrée:  points {pid, x, y}
sortie:  BSUP {pid, x, y, c}         (c de 0 à K - 1)
```

Calcule les k-moyennes dans le plan des coordonnées données, comme PostGIS avec le type `geometry`. En longitude et
en latitude, un degré de longitude compte donc autant qu'un degré de latitude. Pour des distances en mètres, projetez
d'abord les points, par exemple avec [st_transform](../functions/st_transform.md) vers la conique conforme de Lambert
du Québec (`32198`). D'autres projections sont prévues : voir
[Projections prises en charge](../functions/st_transform.md#supported-projections). Pour des polygones, prenez un
point par polygone (`st_centroid`, `st_pointonsurface`).

**Méthode.** Le script choisit les germes (centres initiaux) selon la règle du point le plus éloigné : le premier germe
est le point le plus éloigné du centroïde, et chaque germe suivant, le point le plus éloigné des germes déjà choisis (en
cas d'égalité, le plus petit `pid`), à raison de 8 germes par passe. Il applique ensuite l'algorithme de Lloyd : chaque
centre devient la moyenne de ses points, et chaque point rejoint le centre le plus proche (en cas d'égalité, la plus
petite grappe). Il effectue ainsi 10 itérations par passe, jusqu'à ce qu'aucun point ne change de grappe. Les grappes
sont numérotées dans l'ordre de leurs germes ; une grappe restée vide disparaît. PostGIS choisit ses germes autrement :
ses numéros peuvent donc différer et, sur de rares données, son optimum local aussi. Nous avons comparé le script au
même algorithme en Python, sur 4 532 points répartis en 9 groupes, avec K = 8 : il donne les mêmes grappes et la même
inertie (somme des carrés des distances aux centres) que la meilleure de 20 initialisations aléatoires.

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

La grappe 0 contient le point 1, le plus éloigné du centroïde (5,05 ; 1,72), qui a donc servi de premier germe.
La grappe 1 contient la paire située à x = 10, choisie ensuite. Les numéros suivent l'ordre des germes, et non la
position ni la taille des grappes : ils peuvent donc changer quand les données changent. Comparez deux exécutions par
les membres des grappes, et non par leurs numéros.

## Usages courants {#common-uses}

*Performances à grande échelle : [Voisins et grappes](../../benchmarks.md#neighbours-and-clusters) dans les Bancs d'essai.*

Ces outils regroupent des entités qui se touchent ou qui sont reliées : des milieux humides qui forment un seul
complexe, des lacs reliés par des rivières, des bornes réunies en zones de service.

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

**Quels lacs forment un même réseau ?** Chaque lac énumère dans `nb` les lacs dans lesquels se déverse son exutoire ;
`geo_components` attribue à chaque réseau son plus petit identifiant :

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

**Quels milieux humides forment un même complexe ?** Prenons quatre milieux humides fictifs près du lac
Saint-Charles ; les trois premiers se touchent de proche en proche :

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

Les milieux humides 1, 2 et 3 forment un seul complexe (grappe 1) ; le milieu humide 4 reste isolé.

---

**Trois zones de service pour huit bornes de recharge.** Appliquons les k-moyennes à leurs coordonnées projetées
dans la conique conforme de Lambert du Québec (en mètres) :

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

- [geo_dbscan, geo_cluster_within](geo_dbscan.md) : des grappes fondées sur la densité
- [geo_overlay](../multi-step/geo_overlay.md) : `union` appliquée à une seule couche, l'équivalent de l'agrégat `ST_Union(geom)`
- PostGIS [ST_ClusterIntersectingWin](https://postgis.net/docs/ST_ClusterIntersectingWin.html),
  [ST_ClusterKMeans](https://postgis.net/docs/ST_ClusterKMeans.html)
