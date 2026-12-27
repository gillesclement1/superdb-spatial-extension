# geo_weights_*, geo_spatial_lag {#geo_weights_-geo_spatial_lag}

*Opérateurs*

Pondérations spatiales : quelles unités sont voisines, avec quel poids, conservées dans une table ; et le décalage spatial

## Synopsis {#synopsis}

```
geo_weights_contig <wid>, <queen>
geo_weights_knn <wid>, <layer>, <k>
geo_weights_dist <wid>, <layer>, <d1>, <d2>, <alpha>
geo_weights_self <wid>
geo_weights_row
geo_spatial_lag <wid>
```
```
geo_weights_contig   entrée: {id: any, geometry: Polygon | MultiPolygon}
geo_weights_knn      entrée: {pid: any, lon: float64, lat: float64}     (points de la couche, préparés par geo_prepare_knn)
geo_weights_dist     entrée: {pid: any, lon: float64, lat: float64}     (les mêmes)
geo_weights_self     entrée: {id: any}
                     sortie: {wid: string, i, j, w: float64}            (à charger dans geo_weights)
geo_weights_row      entrée: {wid, i, j, w}  sortie: {wid, i, j, w}     (w divisé par la somme de sa ligne)
geo_spatial_lag      entrée: {id: any, v: number}  sortie: {id, v: float64, lag: float64, nn: int64}
```

Bibliothèque : `geo-stats.spq` (avec `geo-types.spq`, `geo.spq` et `geo-knn.spq`).  Équivalents dans R : `spdep::poly2nb`,
`knearneigh` + `knn2nb`, `dnearneigh`, `include.self`, `nb2listw` (styles `"B"` et `"W"`),
`nb2listwdist` (type `"idw"`), `lag.listw`.  Aucun équivalent dans PostGIS (une autojointure avec `ST_Touches` ou
`ST_DWithin` donne les paires, rien de plus).

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | `w` : 1 (binaire), ou `d^-alpha` avec `d` en mètres ; `<d1>`, `<d2>` : mètres ; `lag` : les unités de `v` ; `nn` : un nombre |
| Hypothèse sur les coordonnées | longitude et latitude : `geo_weights_contig` compare les sommets sur une grille de 1e-7 degré, `geo_weights_knn` et `geo_weights_dist` mesurent des distances géodésiques sur l'ellipsoïde |
| Cas limites | une unité sans ligne est une île (`lag` 0, `nn` 0) ; deux points au même endroit avec `<alpha>` supérieur à 0 : une ligne d'erreur (un poids infini) ; une ligne dont les poids totalisent 0 garde des poids 0 ; une valeur nulle donnée à `geo_spatial_lag` : écartée, rendue comme erreur |
| Limites | `<k>` de 1 à 100, et la relation des k plus proches n'est pas symétrique ; des polygones qui se touchent le long d'une arête sans en partager les sommets ne sont pas voisins ; les ex aequo à la k-ième distance sont départagés autrement que dans spdep ; avec `geo_weights_dist`, le nombre de paires croît comme le carré de la distance |
| Lire le résultat | avec des pondérations standardisées par ligne, `lag` est la moyenne des valeurs des voisins ; les statistiques emploient les pondérations telles qu'enregistrées : construisez-les et standardisez-les donc sur les unités analysées |
| Voir aussi | [Pondérations spatiales](../statistiques/weights.md), [geo_knn](geo_knn.md), [geo_moran, geo_lisa](geo_moran.md) |

## Description {#description}

Les pondérations résident dans une seule table, `geo_weights`, commune à toutes les matrices de la base de données et
triée par `wid` :

```
super db create -orderby wid geo_weights
```

Chaque ligne `{wid, i, j, w}` indique que `j` est un voisin de `i` avec le poids `w` dans la matrice nommée `wid`.  Les
opérateurs écrivent des lignes à charger (`| load geo_weights`), dans l'ordre de `i` et de `j` ; construisez une matrice
une fois et employez-la dans toutes les statistiques.  Une unité sans ligne est une île.  Supprimez une matrice avec
`super db delete -where "wid == '…'"`, ou donnez un autre nom à la nouvelle.

**`geo_weights_contig <wid>, <queen>`** : les polygones qui partagent au moins un sommet (`<queen>` vrai) ou au moins deux
(`<queen>` faux, contiguïté de type tour), sommets comparés sur la grille de 1e-7 degré de l'extension.  C'est le
`poly2nb` de spdep, qui compare lui aussi les sommets (avec un alignement de 9e-8 degré pour les coordonnées
géographiques) : deux polygones qui se touchent le long d'une arête sans en partager les sommets ne sont voisins ni dans
l'un ni dans l'autre.  Les couches dont les frontières communes sont les mêmes lignes (municipalités, secteurs de
recensement) ont des sommets partagés.  Poids 1.

**`geo_weights_knn <wid>, <layer>, <k>`** : les `<k>` autres points de la couche les plus proches (1 ≤ k ≤ 100), tirés de
[geo_knn_others](geo_knn.md), poids 1.  La relation n'est pas symétrique.  spdep mesure des distances sur des arcs de
grand cercle (`longlat = TRUE`), l'extension des distances géodésiques sur l'ellipsoïde : deux voisins à presque la même
distance (à quelques millimètres près) peuvent échanger leur rang, et le k-ième diffère alors.  Sur une grille régulière,
plusieurs voisins sont exactement à la même distance : savoir lequel est le k-ième est un ex aequo que spdep et
l'extension départagent autrement.

**`geo_weights_dist <wid>, <layer>, <d1>, <d2>, <alpha>`** : les autres points de la couche à une distance géodésique
comprise entre `<d1>` et `<d2>` mètres, bornes incluses (`dnearneigh(…, d1, d2)` en kilomètres, `bounds = c("GE",
"LE")`).  `<alpha>` 0 donne des poids 1 ; au-dessus de 0, l'inverse de la distance `d^-alpha`, avec `d` en mètres (deux
points au même endroit donnent alors une ligne d'erreur : un poids infini).  Le `nb2listwdist(…, type = "idw", longlat =
TRUE)` de spdep mesure en kilomètres : ses poids valent 1000^alpha fois ceux-ci, et sont les mêmes une fois standardisés
par ligne.  Le nombre de paires croît comme le carré de la distance dans les zones denses : 2,2 millions de paires pour
les 3 617 écoles du Québec à 50 km (5 s, 0,8 Go).

**`geo_weights_self <wid>`** : des lignes `{id}` donnent chaque id comme son propre voisin (`include.self`), poids 1, à
charger avec une matrice avant [geo_gi_star](geo_gi.md) sur des pondérations standardisées.

**`geo_weights_row`** : chaque poids divisé par la somme des poids de sa ligne (style `"W"`) ; une ligne qui totalise 0
garde des poids 0.  Renommez le résultat (`values {...this, wid:'…'}`) avant de le charger.  Les statistiques emploient
les pondérations telles qu'enregistrées : quand une statistique porte sur une partie des unités, les paires vers les
autres sont écartées et les lignes ne totalisent plus 1 (R standardiserait de nouveau le sous-ensemble) ; construisez et
standardisez donc la matrice sur les unités analysées, après avoir écarté les unités sans valeur.

**`geo_spatial_lag <wid>`** : pour chaque ligne `{id, v}`, `lag` est la somme de `w × v` sur ses voisins parmi les lignes,
`nn` leur nombre (0 et 0 pour une île, comme `lag.listw(…, zero.policy = TRUE)`).  Avec des pondérations standardisées par
ligne, le décalage est la moyenne des voisins.  Une valeur nulle est écartée et rendue comme erreur.

## Exemples {#examples}

---

```mdtest-input quartiers.json
{"id":1,"v":2.0,"events":2,"pop":400,"geometry":{"type":"Polygon","coordinates":[[[-71.25,46.8],[-71.24,46.8],[-71.24,46.81],[-71.25,46.81],[-71.25,46.8]]]}}
{"id":2,"v":3.0,"events":0,"pop":150,"geometry":{"type":"Polygon","coordinates":[[[-71.24,46.8],[-71.23,46.8],[-71.23,46.81],[-71.24,46.81],[-71.24,46.8]]]}}
{"id":3,"v":4.0,"events":5,"pop":900,"geometry":{"type":"Polygon","coordinates":[[[-71.23,46.8],[-71.22,46.8],[-71.22,46.81],[-71.23,46.81],[-71.23,46.8]]]}}
{"id":4,"v":3.0,"events":1,"pop":300,"geometry":{"type":"Polygon","coordinates":[[[-71.25,46.81],[-71.24,46.81],[-71.24,46.82],[-71.25,46.82],[-71.25,46.81]]]}}
{"id":5,"v":5.0,"events":8,"pop":1200,"geometry":{"type":"Polygon","coordinates":[[[-71.24,46.81],[-71.23,46.81],[-71.23,46.82],[-71.24,46.82],[-71.24,46.81]]]}}
{"id":6,"v":8.0,"events":3,"pop":250,"geometry":{"type":"Polygon","coordinates":[[[-71.23,46.81],[-71.22,46.81],[-71.22,46.82],[-71.23,46.82],[-71.23,46.81]]]}}
{"id":7,"v":4.0,"events":0,"pop":80,"geometry":{"type":"Polygon","coordinates":[[[-71.25,46.82],[-71.24,46.82],[-71.24,46.83],[-71.25,46.83],[-71.25,46.82]]]}}
{"id":8,"v":8.0,"events":6,"pop":700,"geometry":{"type":"Polygon","coordinates":[[[-71.24,46.82],[-71.23,46.82],[-71.23,46.83],[-71.24,46.83],[-71.24,46.82]]]}}
{"id":9,"v":12.0,"events":12,"pop":1500,"geometry":{"type":"Polygon","coordinates":[[[-71.23,46.82],[-71.22,46.82],[-71.22,46.83],[-71.23,46.83],[-71.23,46.82]]]}}
```

Neuf quartiers sur une grille de 3 × 3 : le nombre de voisins de chacun, en contiguïté de type reine et de type tour :

```mdtest-command dir=lib
super db init -q ~/lake
for t in "wid geo_weights" "id quartiers" "key geo_knn_points" "key geo_knn_counts"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use quartiers ~/quartiers.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from quartiers | values {id, geometry} | geo_weights_contig 'reine', true | load geo_weights"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from quartiers | values {id, geometry} | geo_weights_contig 'tour', false | load geo_weights"
super db -attach ~/lake -s -c "from geo_weights | aggregate n:=count() by wid, i | aggregate ns:=collect(n) by wid | sort wid"
```
```mdtest-output
{wid:"reine",ns:[3,5,3,5,8,5,3,5,3]}
{wid:"tour",ns:[2,3,2,3,4,3,2,3,2]}
```

Un quartier de coin a 3 voisins de type reine mais 2 de type tour ; celui du centre, 8 et 4.

---

Standardisées par ligne, puis le décalage spatial de la valeur, soit la moyenne des valeurs des voisins :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from geo_weights | where wid == 'tour' | geo_weights_row | values {...this, wid:'tour_w'} | load geo_weights"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "from quartiers | values {id, v} | geo_spatial_lag 'tour_w' | where id <= 3"
```
```mdtest-output
{id:1,v:2.,lag:3.,nn:2}
{id:2,v:3.,lag:3.6666666666666665,nn:3}
{id:3,v:4.,lag:5.5,nn:2}
```

Le quartier 1 (valeur 2) a pour voisins de type tour 2 et 4, tous deux de valeur 3 : son décalage est de 3.

---

Des pondérations entre des points : les centres des quartiers comme couche, puis les voisins à moins de 1 200 m, pondérés
par l'inverse de la distance :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from quartiers | values {layer:'centres', tid:id, lon:geometry.coordinates[0][0][0] + 0.005, lat:geometry.coordinates[0][0][1] + 0.005} | geo_prepare_knn"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "from quartiers | where id == 1 | values {pid:id, lon:geometry.coordinates[0][0][0] + 0.005, lat:geometry.coordinates[0][0][1] + 0.005} | geo_weights_dist 'd1200', 'centres', 0.0, 1200.0, 1.0 | values {i, j, w:round(w * 1e6) / 1e6}"
```
```mdtest-output
{i:1,j:2,w:0.00131}
{i:1,j:4,w:0.0009}
```

Les centres sont distants de 763 m d'est en ouest et de 1 112 m du nord au sud à cette latitude ; la diagonale, 1 348 m,
est au-delà de 1 200 m.

## Usages courants {#common-uses}

*La vitesse à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

Seize municipalités de la Beauce, tracées en carrés de 0,1° sur une grille de 4 × 4 (numérotés à partir du sud-ouest),
avec une population et un nombre de terrains contaminés inventés.  Le taux de terrains pour 1 000 habitants est élevé
dans le coin nord-ouest (Sainte-Marie, Vallée-Jonction, Saint-Joseph-de-Beauce, Saint-Frédéric) :

```mdtest-input munis.json
{"id":1,"name":"Saint-Georges","pop":32000,"sites":32,"geometry":{"type":"Polygon","coordinates":[[[-71.0,46.1],[-70.9,46.1],[-70.9,46.2],[-71.0,46.2],[-71.0,46.1]]]}}
{"id":2,"name":"Saint-Benoît-Labre","pop":1800,"sites":1,"geometry":{"type":"Polygon","coordinates":[[[-70.9,46.1],[-70.8,46.1],[-70.8,46.2],[-70.9,46.2],[-70.9,46.1]]]}}
{"id":3,"name":"Saint-Théophile","pop":700,"sites":1,"geometry":{"type":"Polygon","coordinates":[[[-70.8,46.1],[-70.7,46.1],[-70.7,46.2],[-70.8,46.2],[-70.8,46.1]]]}}
{"id":4,"name":"Saint-Gédéon-de-Beauce","pop":2300,"sites":2,"geometry":{"type":"Polygon","coordinates":[[[-70.7,46.1],[-70.6,46.1],[-70.6,46.2],[-70.7,46.2],[-70.7,46.1]]]}}
{"id":5,"name":"Beauceville","pop":10000,"sites":11,"geometry":{"type":"Polygon","coordinates":[[[-71.0,46.2],[-70.9,46.2],[-70.9,46.3],[-71.0,46.3],[-71.0,46.2]]]}}
{"id":6,"name":"Saint-Odilon-de-Cranbourne","pop":1500,"sites":2,"geometry":{"type":"Polygon","coordinates":[[[-70.9,46.2],[-70.8,46.2],[-70.8,46.3],[-70.9,46.3],[-70.9,46.2]]]}}
{"id":7,"name":"Saint-Côme–Linière","pop":3200,"sites":3,"geometry":{"type":"Polygon","coordinates":[[[-70.8,46.2],[-70.7,46.2],[-70.7,46.3],[-70.8,46.3],[-70.8,46.2]]]}}
{"id":8,"name":"Saint-Martin","pop":2500,"sites":2,"geometry":{"type":"Polygon","coordinates":[[[-70.7,46.2],[-70.6,46.2],[-70.6,46.3],[-70.7,46.3],[-70.7,46.2]]]}}
{"id":9,"name":"Saint-Joseph-de-Beauce","pop":4800,"sites":15,"geometry":{"type":"Polygon","coordinates":[[[-71.0,46.3],[-70.9,46.3],[-70.9,46.4],[-71.0,46.4],[-71.0,46.3]]]}}
{"id":10,"name":"Saint-Frédéric","pop":1000,"sites":3,"geometry":{"type":"Polygon","coordinates":[[[-70.9,46.3],[-70.8,46.3],[-70.8,46.4],[-70.9,46.4],[-70.9,46.3]]]}}
{"id":11,"name":"Tring-Jonction","pop":1400,"sites":2,"geometry":{"type":"Polygon","coordinates":[[[-70.8,46.3],[-70.7,46.3],[-70.7,46.4],[-70.8,46.4],[-70.8,46.3]]]}}
{"id":12,"name":"Saint-Évariste-de-Forsyth","pop":1900,"sites":2,"geometry":{"type":"Polygon","coordinates":[[[-70.7,46.3],[-70.6,46.3],[-70.6,46.4],[-70.7,46.4],[-70.7,46.3]]]}}
{"id":13,"name":"Sainte-Marie","pop":13000,"sites":49,"geometry":{"type":"Polygon","coordinates":[[[-71.0,46.4],[-70.9,46.4],[-70.9,46.5],[-71.0,46.5],[-71.0,46.4]]]}}
{"id":14,"name":"Vallée-Jonction","pop":1900,"sites":6,"geometry":{"type":"Polygon","coordinates":[[[-70.9,46.4],[-70.8,46.4],[-70.8,46.5],[-70.9,46.5],[-70.9,46.4]]]}}
{"id":15,"name":"Saint-Elzéar","pop":2400,"sites":4,"geometry":{"type":"Polygon","coordinates":[[[-70.8,46.4],[-70.7,46.4],[-70.7,46.5],[-70.8,46.5],[-70.8,46.4]]]}}
{"id":16,"name":"Lac-Poulin","pop":600,"sites":1,"geometry":{"type":"Polygon","coordinates":[[[-70.7,46.4],[-70.6,46.4],[-70.6,46.5],[-70.7,46.5],[-70.7,46.4]]]}}
```

Chargez-les et construisez les deux matrices qu'emploient les pages de statistique :

```mdtest-command dir=lib
super db -attach ~/lake create -q -orderby id munis
super db -attach ~/lake load -q -use munis ~/munis.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from munis | values {id, geometry} | geo_weights_contig 'mq', true | load geo_weights"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from geo_weights | where wid == 'mq' | geo_weights_row | values {...this, wid:'mq_w'} | load geo_weights"
super db -attach ~/lake -s -c "from geo_weights | where wid == 'mq_w' | count()"
```
```mdtest-output
84
```

`mq` contient les voisins par contiguïté de type reine (poids 1), `mq_w` les mêmes, standardisés par ligne.

---

**Quelles municipalités bordent Sainte-Marie (13)?**  Les lignes de la matrice, jointes aux noms :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from geo_weights | where wid == 'mq' and i == 13
  | join (from munis) as {w, m} on w.j == m.id | values m.name | sort this"
```
```mdtest-output
"Saint-Frédéric"
"Saint-Joseph-de-Beauce"
"Vallée-Jonction"
```

---

**Une municipalité est-elle au-dessus ou au-dessous de ses voisines?**  `geo_spatial_lag` sur les pondérations
standardisées donne le taux moyen des voisines, à côté du taux de la municipalité :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from munis | values {id, v:1000.0 * sites / pop} | geo_spatial_lag 'mq_w'
  | where id in [1, 13] | values {id, rate:round(v * 100) / 100, neighbours:round(lag * 100) / 100, nn}"
```
```mdtest-output
{id:1,rate:1.,neighbours:1.,nn:3}
{id:13,rate:3.77,neighbours:3.09,nn:3}
```

Sainte-Marie (13) et ses voisines sont toutes élevées ; Saint-Georges (1) est proche de ses voisines.  Le décalage est la
colonne « voisins » d'un diagramme de dispersion de Moran ([geo_moran, geo_lisa](geo_moran.md)).

---

**Contiguïté de type tour ou de type reine?**  En contiguïté de type tour (`false`), des carrés qui ne se rencontrent qu'à
un coin ne sont pas voisins : les municipalités du centre ont 4 voisines au lieu de 8.

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from munis | values {id, geometry} | geo_weights_contig 'mr', false
  | aggregate nn:=count() by i | aggregate municipalities:=count() by nn | sort nn"
```
```mdtest-output
{nn:2,municipalities:4}
{nn:3,municipalities:8}
{nn:4,municipalities:4}
```

---

**Les 3 stations météo les plus proches de chaque station.**  Les points emploient `geo_weights_knn` sur une couche
préparée pour [geo_knn](geo_knn.md) ; ici, une station au centre de chaque municipalité :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from munis | values {layer:'stations', tid:id, lon:geometry.coordinates[0][0][0] + 0.05, lat:geometry.coordinates[0][0][1] + 0.05} | geo_prepare_knn"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from munis | where id == 6 | values {pid:id, lon:geometry.coordinates[0][0][0] + 0.05, lat:geometry.coordinates[0][0][1] + 0.05}
  | geo_weights_knn 'k3', 'stations', 3 | values j | sort this"
```
```mdtest-output
2
5
7
```

Les stations 5 et 7 sont à 7,7 km, les stations 2 et 10 toutes deux à 11,1 km : la troisième est un ex aequo, départagé ici
en faveur de 2.  La relation n'est pas symétrique : une station peut être parmi les 3 plus proches d'une autre sans que
l'inverse soit vrai.

---

**Toutes les stations à moins de 12 km, pondérées par l'inverse de la distance**, la matrice habituelle pour des valeurs
mesurées en des points (précipitations, température) :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from munis | where id == 6 | values {pid:id, lon:geometry.coordinates[0][0][0] + 0.05, lat:geometry.coordinates[0][0][1] + 0.05}
  | geo_weights_dist 'd12', 'stations', 0.0, 12000.0, 1.0 | values {j, w:round(w * 1e7) / 1e7}"
```
```mdtest-output
{j:2,w:9e-05}
{j:5,w:0.0001297}
{j:7,w:0.0001297}
{j:10,w:9e-05}
```

La station 6 est à 7,7 km de ses voisines de l'est et de l'ouest et à 11,1 km de celles du nord et du sud : les
diagonales, à 13,5 km, sont au-delà de 12 km.  Un poids de 1 / d donne plus de poids aux plus proches.

---

**Une matrice qui compte chaque unité avec ses voisines**, pour [geo_gi_star](geo_gi.md) sur des pondérations
standardisées : `geo_weights_self` ajoute les paires `(i, i)` avant `geo_weights_row`.

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "
  fork
    (from munis | values {id} | geo_weights_self 'mq_self')
    (from geo_weights | where wid == 'mq' | values {...this, wid:'mq_self'})
  | geo_weights_row | values {...this, wid:'mq_self_w'} | load geo_weights"
super db -attach ~/lake -s -c "from geo_weights | where wid == 'mq_self_w' and i == 1 | values {j, w:round(w * 1000) / 1000} | sort j"
```
```mdtest-output
{j:1,w:0.25}
{j:2,w:0.25}
{j:5,w:0.25}
{j:6,w:0.25}
```

Saint-Georges (1), dans un coin, a trois voisines et elle-même : quatre poids de 0,25.
