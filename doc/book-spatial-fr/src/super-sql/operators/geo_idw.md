# geo_idw {#geo_idw}

*Opérateur*

Pondération par l'inverse de la distance : la valeur en un lieu tirée des valeurs des points qui l'entourent

## Synopsis {#synopsis}

```
geo_idw <p>, <nmax>, <maxdist>
geo_idw_points <epsg>, <p>, <nmax>, <maxdist>
```
```
geo_idw:         {cid: any, tid: any, d: number, v: number}   (une cible, un point, leur distance, la valeur du point)
geo_idw_points:  {tid: any, lon: number, lat: number, v: number}   (un point)
                 {cid: any, lon: number, lat: number}              (une cible)
sortie:          {cid, n, pred}                                    (une ligne par cible, dans l'ordre de cid)
```

Bibliothèque : `geo-interp.spq` (avec `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`, `st-extra.spq`, `geo-stats.spq`,
`geo-points.spq` et `geo-pattern.spq`).  Équivalent dans R : `gstat::idw(v ~ 1, points, targets, idp = p, nmax,
maxdist)`.  PostGIS n'interpole que vers une image matricielle (`ST_InterpolateRaster`, avec `invdist` de GDAL) ; ici, les
cibles sont des lieux quelconques : centroïdes de municipalités, hexagones, adresses.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | `pred` : les unités de `v` ; `d` et `<maxdist>` : l'unité choisie par l'appelant pour `geo_idw`, des mètres pour `geo_idw_points` ; `n` : un nombre de points |
| Hypothèse sur les coordonnées | `geo_idw` : les distances telles quelles (planaires dans une projection, ou géodésiques tirées de [geo_knn](geo_knn.md)) ; `geo_idw_points` : points et cibles en longitude et latitude, projetés dans `<epsg>` en mètres ; les degrés et Web Mercator sont refusés |
| Cas limites | un point à distance 0 donne sa valeur (s'il y en a plusieurs, celle du plus petit `tid`) ; les ex aequo à la `<nmax>`-ième distance vont au plus petit `tid` ; une cible sans aucun point retenu : un `pred` null ; avec `geo_idw`, une cible sans aucune ligne ne donne aucune ligne ; une distance nulle, négative ou NaN, ou une valeur qui n'est pas un nombre : écartée, rendue comme erreur |
| Limites | plus de 20 000 000 de paires est refusé, avec une seule erreur et aucune prédiction (donnez `<maxdist>`, ou abaissez-le) |
| Voir aussi | [geo_krige_points](geo_krige.md), [geo_tps_points](geo_tps.md), [Interpolation](../statistiques/interpolation.md) |

## Description {#description}

`pred = Σ w_i v_i / Σ w_i`, avec `w_i = d_i^-p` : plus un point est proche, plus il pèse ; `p = 2` est la valeur par
défaut de gstat, `p = 0` donne la moyenne simple.  Les poids sont calculés par rapport au point le plus proche,
`(d_min / d_i)^p` (la même prédiction) : au plus 1, et 1 pour le plus proche, si bien que leur somme ne s'annule jamais par
dépassement inférieur, quels que soient `p` et l'unité (avec `p = 110` sur des points distants de 1 km, `d^-p` vaudrait 0
pour chaque point).  Seuls les `<nmax>` points les plus proches comptent (null : tous), et seulement ceux à moins de
`<maxdist>` (null : aucune limite ; un point à exactement `<maxdist>` compte).  Un point à distance 0 donne sa valeur ;
s'il y en a plusieurs à distance 0, celle du plus petit `tid`.  Les ex aequo à la `<nmax>`-ième distance vont au plus
petit `tid`.  `n` est le nombre de points retenus ; une cible qui n'en a aucun reçoit un `pred` null.

L'opérateur prend les distances telles quelles, pour que l'appelant les choisisse : planaires dans une projection, comme
gstat (ci-dessous), ou géodésiques, tirées de [geo_knn](geo_knn.md) pour les points les plus proches d'une grande couche.
Une cible sans aucune ligne ne donne aucune ligne.  Une distance nulle, négative ou NaN, ou une valeur qui n'est pas un
nombre, est écartée et rendue comme erreur.

**geo_idw_points** forme lui-même les paires, à partir des points et des cibles : il les projette dans `<epsg>` (en
mètres, comme [geo_kest](geo_kest.md) : les degrés et Web Mercator sont refusés) et, avec `<maxdist>`, n'apparie une cible
qu'aux points des 9 cellules qui l'entourent sur une grille de `<maxdist>` mètres (un peu plus : 1 + 1e-9, pour que
l'arrondi ne place jamais un point situé à `<maxdist>` deux cellules plus loin).  Les autres sont au-delà de `<maxdist>` :
les prédictions sont donc identiques, au bit près, à celles de geo_idw sur toutes les paires ; chaque cible obtient une
ligne, avec `n` à 0 et un `pred` null quand aucun point n'est proche.

**Taille.**  Une paire occupe environ 150 octets pendant que les cibles sont rassemblées : geo_idw refuse plus de
20 000 000 de paires (environ 3 Go), avec une seule erreur et aucune prédiction, et geo_idw_points refuse plus de
20 000 000 de paires à examiner (donnez `<maxdist>`, ou abaissez-le).  Mesuré : 1 281 municipalités (le logarithme de
leur densité) vers 3 617 écoles, `nmax` 12, chaque prédiction à moins de 2e-12 de celle de gstat (gstat : 0,09 s) :

| Paires | Temps | Mémoire |
|---|---|---|
| un produit cartésien (4,6 millions de paires) et geo_idw | 2,9 s | 1,1 Go |
| geo_idw_points, `<maxdist>` 50 km | 0,36 s | 190 Mo |
| geo_idw_points, `<maxdist>` 5 km | 0,09 s | 53 Mo |

Pour une grande couche sans limite de distance, donnez à geo_idw les points les plus proches tirés de [geo_knn](geo_knn.md).

## Exemples {#examples}

---

```mdtest-input stations.json
{"sid": 1, "lon": -71.18855, "lat": 46.88545, "z": 51.3}
{"sid": 2, "lon": -71.13005, "lat": 46.93058, "z": 17.6}
{"sid": 3, "lon": -71.4855, "lat": 46.81641, "z": 54.5}
{"sid": 4, "lon": -71.04955, "lat": 46.7283, "z": 38.6}
{"sid": 5, "lon": -71.26547, "lat": 46.76164, "z": 44.0}
{"sid": 6, "lon": -71.49344, "lat": 46.75418, "z": 44.2}
{"sid": 7, "lon": -71.36026, "lat": 46.92909, "z": 68.8}
{"sid": 8, "lon": -71.10143, "lat": 46.73469, "z": 46.4}
{"sid": 9, "lon": -71.19127, "lat": 46.73167, "z": 56.2}
{"sid": 10, "lon": -71.39527, "lat": 46.75387, "z": 64.4}
{"sid": 11, "lon": -71.00879, "lat": 46.9181, "z": 31.1}
{"sid": 12, "lon": -71.23039, "lat": 46.86946, "z": 34.1}
{"sid": 13, "lon": -71.39761, "lat": 46.93524, "z": 70.7}
{"sid": 14, "lon": -71.05313, "lat": 46.7747, "z": 64.8}
{"sid": 15, "lon": -71.31941, "lat": 46.74149, "z": 48.7}
{"sid": 16, "lon": -71.34932, "lat": 46.85078, "z": 43.8}
{"sid": 17, "lon": -71.49831, "lat": 46.86948, "z": 50.0}
{"sid": 18, "lon": -71.09074, "lat": 46.82019, "z": 51.2}
{"sid": 19, "lon": -71.3421, "lat": 46.8203, "z": 49.7}
{"sid": 20, "lon": -71.01245, "lat": 46.70572, "z": 66.4}
{"sid": 21, "lon": -71.1251, "lat": 46.91122, "z": 46.0}
{"sid": 22, "lon": -71.31691, "lat": 46.84463, "z": 73.5}
{"sid": 23, "lon": -71.49546, "lat": 46.71168, "z": 59.0}
{"sid": 24, "lon": -71.40174, "lat": 46.88893, "z": 52.8}
{"sid": 25, "lon": -71.03517, "lat": 46.93551, "z": 55.5}
{"sid": 26, "lon": -71.23765, "lat": 46.8939, "z": 50.5}
{"sid": 27, "lon": -71.44597, "lat": 46.8871, "z": 61.3}
{"sid": 28, "lon": -71.48168, "lat": 46.93645, "z": 22.4}
{"sid": 29, "lon": -71.45441, "lat": 46.78519, "z": 15.1}
{"sid": 30, "lon": -71.33002, "lat": 46.93105, "z": 29.7}
{"sid": 31, "lon": -71.22743, "lat": 46.77811, "z": 78.8}
{"sid": 32, "lon": -71.4609, "lat": 46.73722, "z": 54.7}
{"sid": 33, "lon": -71.15541, "lat": 46.94918, "z": 26.6}
{"sid": 34, "lon": -71.00665, "lat": 46.83338, "z": 64.6}
{"sid": 35, "lon": -71.29706, "lat": 46.75933, "z": 23.0}
{"sid": 36, "lon": -71.27217, "lat": 46.80544, "z": 41.5}
{"sid": 37, "lon": -71.47215, "lat": 46.92902, "z": 28.6}
{"sid": 38, "lon": -71.08079, "lat": 46.73264, "z": 44.1}
{"sid": 39, "lon": -71.13417, "lat": 46.93745, "z": 18.9}
{"sid": 40, "lon": -71.44668, "lat": 46.80864, "z": 35.7}
```

```mdtest-input targets.json
{"cid":1,"lon":-71.3,"lat":46.8}
{"cid":2,"lon":-71.1,"lat":46.9}
```

Quarante stations près de Québec avec une mesure `z`, et deux lieux à estimer ; chaque paire station-lieu, avec des
distances planaires dans la conique conforme de Lambert du Québec (EPSG:32198), comme gstat :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -s -c "fork (where has(this, 'sid') | values {k:0, tid:sid, xy:_gp_fwd(32198, lon, lat), v:z}) (where has(this, 'cid') | values {k:0, cid, xy:_gp_fwd(32198, lon, lat)}) | join as {P, C} on P.k = C.k | values {cid:C.cid, tid:P.tid, v:P.v, d:sqrt(pow(P.xy[0] - C.xy[0], 2.0) + pow(P.xy[1] - C.xy[1], 2.0))} | geo_idw 2.0, null, null | values {cid, n, pred:round(pred * 1e5) / 1e5}" ~/stations.json ~/targets.json
```
```mdtest-output
{cid:1,n:40,pred:46.31542}
{cid:2,n:40,pred:40.44926}
```

gstat donne le même résultat : `idw(z ~ 1, s, t, idp = 2)`, 46,31542 et 40,44926.

---

Les cinq stations les plus proches seulement, puis celles à moins de 3 km :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -s -c "fork (where has(this, 'sid') | values {k:0, tid:sid, xy:_gp_fwd(32198, lon, lat), v:z}) (where has(this, 'cid') | values {k:0, cid, xy:_gp_fwd(32198, lon, lat)}) | join as {P, C} on P.k = C.k | values {cid:C.cid, tid:P.tid, v:P.v, d:sqrt(pow(P.xy[0] - C.xy[0], 2.0) + pow(P.xy[1] - C.xy[1], 2.0))} | fork (geo_idw 2.0, 5, null | values {nmax:5, cid, n, pred:round(pred * 1e5) / 1e5}) (geo_idw 2.0, null, 3000.0 | values {maxdist:3000, cid, n, pred:pred is null ? null : round(pred * 1e5) / 1e5}) | sort this" ~/stations.json ~/targets.json
```
```mdtest-output
{maxdist:3000,cid:1,n:1,pred:41.5}
{maxdist:3000,cid:2,n:1,pred:46.}
{nmax:5,cid:1,n:5,pred:43.88683}
{nmax:5,cid:2,n:5,pred:37.19315}
```

gstat : `nmax = 5`, 43,88683 et 37,19315 ; `maxdist = 3000`, 41,5 et 46 (une seule station à moins de 3 km de chaque
lieu).

---

Le même calcul, à partir des points, sans écrire les paires (les stations deviennent des points `{tid, lon, lat, v}`) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -s -c "values has(this, 'sid') ? {tid:sid, lon, lat, v:z} : {cid, lon, lat} | geo_idw_points 32198, 2.0, null, 3000.0 | values {cid, n, pred:round(pred * 1e5) / 1e5}" ~/stations.json ~/targets.json
```
```mdtest-output
{cid:1,n:1,pred:41.5}
{cid:2,n:1,pred:46.}
```

## Usages courants {#common-uses}

*La vitesse à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

Employez la pondération par l'inverse de la distance pour une estimation rapide entre des points de mesure : la valeur en
un lieu est une moyenne des stations voisines, d'autant plus lourde qu'elles sont proches.  Elle ne sort jamais de
l'étendue des valeurs mesurées : elle aplatit donc les tendances et ne peut pas extrapoler.  Loin de toute station, les
distances deviennent presque égales et l'estimation tend vers la moyenne simple des stations retenues ; l'IDW ne donne
aucune mesure de l'incertitude.  Donnez `<maxdist>` pour laisser ces lieux sans estimation.

Quinze stations météo autour de Québec, situées aux municipalités dont elles portent le nom, avec une température annuelle
moyenne `t` (°C) inventée qui baisse vers le nord, et trois lieux à estimer :

```mdtest-input meteo.json
{"sid":1,"place":"L'Ancienne-Lorette","lon":-71.39,"lat":46.79,"t":3.8}
{"sid":2,"place":"Lévis","lon":-71.18,"lat":46.8,"t":3.9}
{"sid":3,"place":"Stoneham","lon":-71.37,"lat":47.0,"t":3.0}
{"sid":4,"place":"Lac-Beauport","lon":-71.29,"lat":46.96,"t":3.2}
{"sid":5,"place":"Château-Richer","lon":-71.03,"lat":46.97,"t":3.1}
{"sid":6,"place":"Saint-Augustin-de-Desmaures","lon":-71.46,"lat":46.74,"t":4.0}
{"sid":7,"place":"Sainte-Catherine-de-la-Jacques-Cartier","lon":-71.62,"lat":46.85,"t":3.6}
{"sid":8,"place":"Shannon","lon":-71.51,"lat":46.88,"t":3.8}
{"sid":9,"place":"Sainte-Brigitte-de-Laval","lon":-71.2,"lat":47.0,"t":2.8}
{"sid":10,"place":"L'Ange-Gardien","lon":-71.1,"lat":46.92,"t":3.1}
{"sid":11,"place":"Boischatel","lon":-71.15,"lat":46.9,"t":3.6}
{"sid":12,"place":"Saint-Lambert-de-Lauzon","lon":-71.21,"lat":46.59,"t":4.8}
{"sid":13,"place":"Pont-Rouge","lon":-71.7,"lat":46.76,"t":4.4}
{"sid":14,"place":"Lac-Delage","lon":-71.4,"lat":46.96,"t":3.2}
{"sid":15,"place":"Saint-Gabriel-de-Valcartier","lon":-71.47,"lat":46.94,"t":3.4}
```
```mdtest-input cibles.json
{"cid":"Québec, Parliament Hill","lon":-71.214,"lat":46.809}
{"cid":"Wendake","lon":-71.36,"lat":46.87}
{"cid":"Saint-Ferréol-les-Neiges","lon":-70.85,"lat":47.12}
```

---

**Quelle est la température moyenne en trois lieux sans station?**  Toutes les stations, puissance 2 :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -s -c "values has(this, 'sid') ? {tid:sid, lon, lat, v:t} : {cid, lon, lat} | geo_idw_points 32198, 2.0, null, null | values {cid, n, t:round(pred * 10) / 10}" ~/meteo.json ~/cibles.json
```
```mdtest-output
{cid:"Québec, Parliament Hill",n:15,t:3.8}
{cid:"Saint-Ferréol-les-Neiges",n:15,t:3.3}
{cid:"Wendake",n:15,t:3.5}
```

Saint-Ferréol-les-Neiges, au nord-est de toutes les stations, reçoit une moyenne des stations (3,3 °C), alors qu'il y fait
sans doute plus froid : voir le [krigeage](geo_krige.md#common-uses) et les [splines de plaque mince](geo_tps.md#common-uses).

---

**Seulement les stations voisines** : au plus 4 à moins de 15 km.  Un lieu qui n'en a aucune reçoit un null, pas une
supposition :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -s -c "values has(this, 'sid') ? {tid:sid, lon, lat, v:t} : {cid, lon, lat} | geo_idw_points 32198, 2.0, 4, 15000.0 | values {cid, n, t:round(pred * 10) / 10}" ~/meteo.json ~/cibles.json
```
```mdtest-output
{cid:"Québec, Parliament Hill",n:3,t:3.9}
{cid:"Saint-Ferréol-les-Neiges",n:0,t:null}
{cid:"Wendake",n:4,t:3.4}
```
