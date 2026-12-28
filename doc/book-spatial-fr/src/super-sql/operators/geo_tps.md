# geo_tps_points {#geo_tps_points}

*Opérateur*

Évalue en des cibles la spline de plaque mince d'une variable mesurée en des points, c'est-à-dire la surface la plus
lisse qui passe par les points ou à proximité de ceux-ci

## Synopsis {#synopsis}

```
geo_tps_points <epsg>, <lambda>
```
```
geo_tps_points  entrée: {tid: any, lon: number, lat: number, v: number}   (un point)
                        {cid: any, lon: number, lat: number}              (une cible)
                sortie: {cid, pred}                                       (une ligne par cible, dans l'ordre de cid)
```

Bibliothèque : `geo-tps.spq` (avec `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`,
`st-extra.spq`, `geo-stats.spq`, `geo-points.spq`, `geo-pattern.spq`, `geo-interp.spq` et `geo-krige.spq`).
Équivalent R : `fields::Tps(x, v, lambda = lambda, scale.type = "unscaled")` et son `predict` aux cibles, où `x`
contient les points dans la même projection. PostGIS n'a pas d'équivalent.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | `pred` : l'unité de `v` ; `<lambda>` : l'unité du noyau K, avec r en mètres, de 0 à 1e300 |
| Hypothèse sur les coordonnées | points et cibles en longitude et en latitude, projetés en mètres dans `<epsg>` ; les codes en degrés et Web Mercator sont refusés |
| Cas limites | moins de 3 points, ou des points alignés : erreur ; deux points au même endroit : système singulier lorsque `<lambda>` vaut 0, sinon des points lissés ensemble ; une cible sur un point de données : la valeur ajustée à cet endroit |
| Limites | la spline est globale : au-delà de 500 points, ou de 20 000 000 de paires formées d'une cible et d'un point, l'opérateur refuse le calcul ; `<lambda>` est un paramètre, et non une valeur choisie par validation croisée comme dans fields |
| Lire le résultat | avec `<lambda>` à 0, la surface passe par chaque point ; plus `<lambda>` est grand, plus elle est lisse, jusqu'au plan des moindres carrés des points |
| Voir aussi | [geo_krige_points](geo_krige.md), [geo_idw](geo_idw.md), [Interpolation](../statistiques/interpolation.md) |

## Description {#description}

La spline de plaque mince est la surface f de courbure minimale qui s'ajuste aux points. Elle minimise
`sum (v_i - f(p_i))² + <lambda> J(f)`, où J est l'énergie de flexion (l'intégrale des carrés des dérivées secondes).
Avec `<lambda>` à 0, elle passe par chaque point : c'est une interpolation, comme [geo_idw](geo_idw.md) et
[geo_krige_points](geo_krige.md), mais lisse et sans variogramme. Plus `<lambda>` est grand, plus la surface est
lisse, jusqu'à devenir le plan des moindres carrés des points.

La surface s'écrit `f(p) = sum_i c_i K(|p - p_i|) + d0 + d1 x + d2 y`, avec `K(r) = r² log(r) / (8 pi)` (le noyau de
fields) et r en mètres. `<lambda>` s'exprime donc dans l'unité de K, et une même valeur produit un lissage plus fort
lorsque les points sont plus rapprochés. Elle varie de 0 à 1e300 : l'opérateur divise le système par son plus grand
élément diagonal avant de le résoudre, et à 1e200 la spline se confond avec le plan des moindres carrés des points.
Lorsque lambda n'est pas fourni, `Tps` de fields le détermine par validation croisée généralisée ; l'extension en fait
un paramètre explicite.

L'opérateur projette les points et les cibles en mètres dans `<epsg>`, comme [geo_kest](geo_kest.md) : les codes en
degrés et Web Mercator sont refusés. Le système contient tous les points, car la spline est globale. L'opérateur le
résout une seule fois, en environ 1 s à 150 points, 2 s à 300 points, et 4,6 s et 560 Mo à 500 points. Au-delà de
500 points, il renvoie une erreur et aucune prédiction ; il refuse de même plus de 20 000 000 de paires formées d'une
cible et d'un point. Il exige au moins 3 points non alignés, sans quoi le plan serait indéterminé. Deux points au
même endroit rendent le système singulier lorsque `<lambda>` vaut 0 (deux valeurs en un seul endroit) ; sinon, la
spline les lisse ensemble. Une cible située sur un point de données reçoit la valeur ajustée à cet endroit (sa
valeur lorsque `<lambda>` vaut 0).

**Concordance avec fields.** `validation/geostat/validate3.sh` compare à la spline de `Tps` de fields les
valeurs aux cibles et aux points (2 222 nombres), sur deux couches : les 155 échantillons de meuse (logarithme du
zinc, en fuseau UTM 31N) avec `<lambda>` à 0, 10, 1 000 et 100 000, et 400 points en conique conforme de Lambert du
Québec avec 0, 10 000 et 10 000 000. Les nombres concordent à 2e-10 près en valeur relative, et à 2e-11 près sur
meuse. `Tps` refuse `lambda = 0` ; pour ce cas, la référence résout les mêmes équations dans R. Sur les 400 points
avec `<lambda>` à 0, le système est mal conditionné : des points distants de 42 m dans une couche de 85 km donnent un
conditionnement de 1e7, et des termes un million de fois plus grands que les valeurs. La surface de R passe alors par les
points à 2e-9 près, celle de l'extension à 8e-10 près, et les deux concordent à 2,2e-9 près.

Voici les mesures sur des sous-ensembles des 1 334 centroïdes municipaux du Québec (un champ synthétique), avec
1 600 cibles et `<lambda>` à 1 000 000 :

| Points | Temps | Mémoire | fields |
|---|---|---|---|
| 150 | 1,1 s | 164 Mo | |
| 300 | 2,1 s | 303 Mo | |
| 500 | 4,6 s | 557 Mo | 0,13 s |

## Exemples {#examples}

---

```mdtest-input tps-stations.json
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
{"cid":1,"lon":-71.3,"lat":46.8}
{"cid":2,"lon":-71.1,"lat":46.9}
```

Reprenons les quarante stations de [geo_krige_points](geo_krige.md) et ses deux lieux. Calculons la spline qui passe
par les stations (`<lambda>` à 0), puis une spline lisse (10 000 000) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -I geo-krige.spq -I geo-tps.spq -s -c "values has(this, 'sid') ? {tid:sid, lon, lat, v:z} : {cid, lon, lat} | fork (geo_tps_points 32198, 0.0 | values {lambda:0.0, cid, pred:round(pred * 1e4) / 1e4}) (geo_tps_points 32198, 1e7 | values {lambda:1e7, cid, pred:round(pred * 1e4) / 1e4}) | sort lambda, cid" ~/tps-stations.json
```
```mdtest-output
{lambda:0.,cid:1,pred:37.3616}
{lambda:0.,cid:2,pred:52.7222}
{lambda:10000000.,cid:1,pred:49.0751}
{lambda:10000000.,cid:2,pred:40.8026}
```

fields donne les mêmes valeurs : `predict(Tps(x, z, lambda = 1e7, scale.type = "unscaled"), t)` renvoie 49,0751 et
40,8026, où `x` et `t` contiennent les stations et les lieux en EPSG:32198. Le krigeage donnait 46,6408 et 49,8395 :
la spline lisse suit la tendance générale, alors que la spline d'interpolation suit les stations les plus proches.

## Usages courants {#common-uses}

*Performances à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

Employez une spline de plaque mince pour obtenir une surface lisse qui passe par les stations, sans avoir à choisir
de variogramme. Avec `lambda` à 0, la surface passe exactement par chaque station ; une valeur de `lambda` plus grande
accentue le lissage, ce qui convient à des mesures bruitées.

Considérons quinze stations météorologiques autour de Québec, placées aux emplacements des municipalités dont elles
portent le nom. Leur température annuelle moyenne `t` (°C), fictive, baisse vers le nord. La température doit être
estimée en trois lieux :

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

**La température en trois lieux**, avec la spline exacte :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -I geo-krige.spq -I geo-tps.spq -s -c "values has(this, 'sid') ? {tid:sid, lon, lat, v:t} : {cid, lon, lat} | geo_tps_points 32198, 0.0 | values {cid, t:round(pred * 10) / 10}" ~/meteo.json ~/cibles.json
```
```mdtest-output
{cid:"Québec, Parliament Hill",t:3.9}
{cid:"Saint-Ferréol-les-Neiges",t:2.6}
{cid:"Wendake",t:3.7}
```

Comme le krigeage, la spline prolonge la tendance au-delà des stations (2,6 °C à Saint-Ferréol-les-Neiges).

---

**Lissage.** Un grand `lambda` fait tendre la surface vers un plan, c'est-à-dire vers la tendance seule :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -I geo-krige.spq -I geo-tps.spq -s -c "values has(this, 'sid') ? {tid:sid, lon, lat, v:t} : {cid, lon, lat} | geo_tps_points 32198, 1e9 | values {cid, t:round(pred * 10) / 10}" ~/meteo.json ~/cibles.json
```
```mdtest-output
{cid:"Québec, Parliament Hill",t:3.8}
{cid:"Saint-Ferréol-les-Neiges",t:2.3}
{cid:"Wendake",t:3.6}
```
