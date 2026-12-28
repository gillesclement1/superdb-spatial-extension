# geo_variogram, geo_variogram_fit {#geo_variogram-geo_variogram_fit}

*Opérateurs*

Calculent le semi-variogramme empirique d'une variable mesurée en des points, et l'ajustent à un modèle sphérique,
exponentiel ou gaussien

## Synopsis {#synopsis}

```
geo_variogram <epsg>, <cutoff>, <width>
geo_variogram_fit <model>
```
```
geo_variogram      entrée: {lon: number, lat: number, v: number}   sortie: {bin, np, dist, gamma}   (une ligne par classe)
geo_variogram_fit  entrée: {np, dist, gamma}                        sortie: {model, nugget, psill, range, sse, at_limit}
```

Bibliothèque : `geo-interp.spq` (avec `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`,
`st-extra.spq`, `geo-stats.spq`, `geo-points.spq` et `geo-pattern.spq`). Équivalents R :
`gstat::variogram(v ~ 1, points, cutoff, width)` et `gstat::fit.variogram(v, vgm(psill, model, range, nugget))`.
PostGIS n'a pas d'équivalent.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | `<cutoff>`, `<width>`, `dist`, `range` : mètres ; `gamma`, `nugget`, `psill` : le carré de l'unité de `v` ; `np` : un nombre de paires |
| Hypothèse sur les coordonnées | points en longitude et en latitude, projetés en mètres dans `<epsg>` ; les codes en degrés et Web Mercator sont refusés |
| Cas limites | classes vides : omises ; coordonnée ou valeur nulle, NaN ou non numérique : omise et renvoyée comme une erreur ; pour l'ajustement, moins de 3 classes, ou une classe dont `np` vaut 0, dont `dist` vaut 0 ou dont `gamma` est négatif : erreur |
| Limites | au-delà de 20 000 000 de paires à examiner, ou de 10 000 classes : erreur ; `at_limit` vrai : la meilleure portée se situe à une extrémité de l'intervalle de recherche, et le modèle ne convient pas à ces classes |
| Lire le résultat | la portée est la distance jusqu'à laquelle une mesure apporte de l'information sur son voisinage ; l'effet de pépite est la variabilité résiduelle entre des points très proches, erreur de mesure comprise |
| Voir aussi | [geo_krige_points](geo_krige.md), [geo_idw](geo_idw.md), [Interpolation](../statistiques/interpolation.md) |

## Description {#description}

Le graphique ci-dessous illustre le concept. Il porte sur les 81 stations météorologiques du sud du Québec en
juillet 2026. Pour chaque paire de stations, on relève la distance qui les sépare et l'écart entre leurs températures
moyennes. Les paires sont ensuite regroupées en classes de distance de 40 km, et chaque classe fournit un point du
graphique.

![Graphique du semi-variogramme des températures moyennes de juillet 2026 de 81 stations : dix points, un par classe de 40 km, qui montent de 1,26 °C² à 22 km jusqu'à environ 4,5 °C² à 381 km ; le modèle exponentiel ajusté à ces points part d'un effet de pépite de 0,78 °C², monte, puis se stabilise vers un palier de 4,66 °C² ; son paramètre de portée, 163 km, est indiqué](../../images/maps/variogram-july-stations.svg)

<small>Source des données : Environnement et Changement climatique Canada (API GeoMet du SMC, climate-monthly). Contient de l'information sous la licence d'utilisation finale du serveur de données d'Environnement et Changement climatique Canada (https://github.com/ECCC-MSC/open-data/blob/master/docs/licence/readme_fr.md). Consulté le 2026-12-25. Environnement et Changement climatique Canada n'approuve pas ce produit.</small>

Le graphique se lit ainsi : les stations proches les unes des autres ont des températures semblables (les points
bas, à gauche) ; l'écart augmente avec la distance, puis se stabilise. La courbe ajustée se résume par trois
paramètres :
- l'**effet de pépite** (0,78 °C²), là où la courbe rencontre la distance 0 : l'écart qui subsiste entre des stations
  même très proches, erreur de mesure comprise ;
- le **palier** (4,66 °C²), le niveau vers lequel la courbe tend : des stations éloignées ne se ressemblent pas plus
  que deux stations quelconques ;
- la **portée** : pour le modèle exponentiel, le paramètre de 163 km, distance à laquelle la courbe a franchi 63 %
  de l'écart entre l'effet de pépite et le palier ; elle approche le palier vers trois fois cette distance.

Le script [variogram-stations.sh](../../scripts/maps/variogram-stations.sh) produit le graphique à partir des données.

Le semi-variogramme donne l'écart moyen entre deux mesures en fonction de la distance qui les sépare :
`gamma(h) = Σ (v_i - v_j)² / (2 np)` sur les `np` paires distantes d'environ h. Il croît depuis l'effet de pépite
(l'écart entre des points très proches, erreur de mesure comprise) jusqu'à un palier, atteint à la portée ; au-delà,
les mesures ne sont plus corrélées. Le variogramme sert d'entrée au krigeage, mais il s'interprète aussi de façon
autonome : il indique jusqu'à quelle distance une mesure apporte de l'information sur son voisinage.

**geo_variogram** projette les points dans `<epsg>`, une projection en mètres comme la conique conforme de Lambert du
Québec (32198). Comme les autres opérateurs planaires, il refuse les codes en degrés et Web Mercator. Il retient
chaque paire distante de moins de `<cutoff>` mètres et l'affecte, comme gstat, à des classes de largeur `<width>` :
la classe 0 contient les distances de 0 à `<width>` (bornes incluses), et la classe k, les distances au-delà de
k × width jusqu'à (k + 1) × width. `dist` est la distance moyenne des paires de la classe ; les classes vides sont
omises. Une grille de cellules de `<cutoff>` de côté permet de repérer les paires. Au-delà de 20 000 000 de paires à
examiner, ou de 10 000 classes, l'opérateur renvoie une erreur. Une coordonnée ou une valeur nulle, NaN ou non
numérique est omise et renvoyée comme une erreur.

**geo_variogram_fit** ajuste aux classes le modèle `gamma(h) = nugget + psill × f(h / range)`, avec les modèles de
gstat (`vgm`) :
- `"Sph"` : f(t) = 1,5 t - 0,5 t³ jusqu'à t = 1, puis 1 ;
- `"Exp"` : f(t) = 1 - exp(-t) ;
- `"Gau"` : f(t) = 1 - exp(-t²).

L'ajustement reproduit la méthode par défaut de gstat : les moindres carrés pondérés, avec les poids `np / dist²`
(`fit.method = 7`), et `nugget` et `psill` positifs ou nuls. `sse` est la somme pondérée des carrés des résidus
(`attr(fit, "SSErr")` de gstat). Pour une portée donnée, `nugget` et `psill` se calculent par moindres carrés linéaires.
L'opérateur recherche la portée sur une grille de 241 valeurs, de 1/1000 à 100 fois la plus grande distance, puis
l'affine par la méthode du nombre d'or. gstat procède au contraire par itérations à partir des valeurs de départ données
à vgm() et peut s'arrêter prématurément (il émet alors l'avertissement « No convergence ») ; la recherche de l'extension
atteint le minimum, et son `sse` ne dépasse donc jamais celui de gstat. `at_limit` est vrai lorsque la meilleure portée
se situe à une extrémité de la grille : le modèle ne convient pas à ces classes (aucun palier dans les distances, ou
aucune structure). Moins de 3 classes, ou une classe dont `np` vaut 0, dont `dist` vaut 0 ou dont `gamma` est négatif,
produisent une erreur. L'entrée peut être la sortie de geo_variogram, ou des classes choisies autrement (seulement les
premières, par exemple).

Mesures effectuées sur les 1 281 municipalités (logarithme de la densité, en un point intérieur à chacune), avec une
distance de coupure de 300 km et une largeur de 20 km : le variogramme prend 0,14 s et 130 Mo (gstat : 0,015 s) et donne
les mêmes 15 classes à 1e-14 près ; l'ajustement sphérique prend 0,07 s, avec un sse au plus égal au meilleur de gstat
sur six départs. Sur les 400 points d'essai, l'ajustement sphérique retrouve les paramètres de gstat à 1e-6 près, et
l'ajustement gaussien obtient un sse plus petit que celui de gstat, qui s'était arrêté prématurément.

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

Calculons le variogramme des quarante stations, jusqu'à 20 km, en classes de 2 km :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -s -c "values {lon, lat, v:z} | geo_variogram 32198, 20000.0, 2000.0 | values {bin, np, dist:round(dist), gamma:round(gamma * 1e4) / 1e4}" ~/stations.json
```
```mdtest-output
{bin:0,np:3,dist:1171.,gamma:7.57}
{bin:1,np:23,dist:2976.,gamma:216.3528}
{bin:2,np:30,dist:5237.,gamma:347.7792}
{bin:3,np:31,dist:7155.,gamma:305.9752}
{bin:4,np:50,dist:8981.,gamma:271.1925}
{bin:5,np:51,dist:10921.,gamma:198.5979}
{bin:6,np:54,dist:12953.,gamma:197.7287}
{bin:7,np:51,dist:15015.,gamma:244.5063}
{bin:8,np:67,dist:16971.,gamma:373.4798}
{bin:9,np:61,dist:18990.,gamma:288.4022}
```

Le résultat est identique à celui de `variogram(z ~ 1, s, cutoff = 20000, width = 2000)` de gstat : `np` 3, 23,
30…, `gamma` 7,57, 216,3528, 347,7792…

---

Ajustons un modèle sphérique sur les cinq premières classes (jusqu'à 10 km), puis un modèle gaussien :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -s -c "values {lon, lat, v:z} | geo_variogram 32198, 20000.0, 2000.0 | where bin < 5 | fork (geo_variogram_fit 'Sph') (geo_variogram_fit 'Gau') | values {model, nugget:round(nugget * 1e3) / 1e3, psill:round(psill * 1e3) / 1e3, range:round(range), sse:round(sse * 1e7) / 1e7, at_limit} | sort model" ~/stations.json
```
```mdtest-output
{model:"Gau",nugget:0.,psill:321.423,range:2904.,sse:0.0071014,at_limit:false}
{model:"Sph",nugget:0.,psill:314.159,range:6475.,sse:0.0173586,at_limit:false}
```

À partir de la meilleure de six valeurs de départ, gstat donne, pour le modèle sphérique, psill 314,0254, portée
6 468 m et sse 0,0173587 (le même minimum, à sa tolérance près). Pour le modèle gaussien, il donne psill 335,6951,
portée 3 180 m et sse 0,0080980, que l'extension améliore à 0,0071014. Les deux placent l'effet de pépite à 0 : les
stations proches les unes des autres mesurent presque la même valeur.

## Usages courants {#common-uses}

*Performances à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

Avant le krigeage, employez le variogramme pour évaluer à quel rythme une mesure varie avec la distance. `gamma`
vaut la moitié de l'écart quadratique moyen des paires distantes d'environ `dist` : une valeur basse aux courtes
distances signifie que les stations voisines concordent. Un modèle ajusté donne le `nugget` (l'écart à la distance 0,
soit le bruit de mesure), le `psill` et le `range` (la distance au-delà de laquelle les stations ne se ressemblent
plus).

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

**Comment l'écart de température augmente-t-il avec la distance ?** Formons des classes de 5 km, jusqu'à 30 km :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -s -c "values {lon, lat, v:t} | geo_variogram 32198, 30000.0, 5000.0 | values {bin, np, dist:round(dist), gamma:round(gamma * 1000) / 1000}" ~/meteo.json
```
```mdtest-output
{bin:0,np:2,dist:4696.,gamma:0.073}
{bin:1,np:8,dist:7689.,gamma:0.03}
{bin:2,np:13,dist:12428.,gamma:0.123}
{bin:3,np:15,dist:17618.,gamma:0.1}
{bin:4,np:18,dist:22438.,gamma:0.185}
{bin:5,np:18,dist:27161.,gamma:0.241}
```

Gamma croît continûment : plus les stations sont éloignées, plus elles diffèrent. Ce comportement révèle une tendance (le
nord plus froid que le sud) plutôt que d'une portée fixe.

---

**Ajustement d'un modèle.** La portée d'un modèle sphérique atteint la limite de l'intervalle de recherche
(`at_limit`) ; un modèle gaussien convient :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -s -c "values {lon, lat, v:t} | geo_variogram 32198, 30000.0, 5000.0 | fork (geo_variogram_fit 'Sph') (geo_variogram_fit 'Gau') | values {model, nugget:round(nugget * 1000) / 1000, psill:round(psill * 1000) / 1000, range:round(range), at_limit} | sort model" ~/meteo.json
```
```mdtest-output
{model:"Gau",nugget:0.044,psill:4.097,range:122694.,at_limit:false}
{model:"Sph",nugget:0.002,psill:14.05,range:2716122.,at_limit:true}
```

C'est ce modèle gaussien, avec sa portée de 123 km, que reçoit [geo_krige_points](geo_krige.md#common-uses).
