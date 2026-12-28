# geo_krige_points, geo_krige_cv, geo_idw_cv {#geo_krige_points-geo_krige_cv-geo_idw_cv}

*Opérateurs*

Estime par krigeage ordinaire, avec sa variance, une valeur mesurée en des points, et évalue par validation croisée avec
exclusion d'un point (*leave-one-out*) le krigeage et la pondération inverse de la distance

## Synopsis {#synopsis}

```
geo_krige_points <epsg>, <model>, <nmax>, <maxdist>
geo_krige_cv <epsg>, <model>, <nmax>, <maxdist>
geo_idw_cv <epsg>, <p>, <nmax>, <maxdist>
```
```
geo_krige_points  entrée: {tid: any, lon: number, lat: number, v: number}   (un point)
                          {cid: any, lon: number, lat: number}              (une cible)
                  sortie: {cid, n, pred, var}                               (une ligne par cible, dans l'ordre de cid)
geo_krige_cv      entrée: {tid, lon, lat, v}   sortie: {tid, n, observed, pred, var, residual, zscore}
geo_idw_cv        entrée: {tid, lon, lat, v}   sortie: {tid, n, observed, pred, residual}
<model>: {model: "Sph" | "Exp" | "Gau", nugget: number, psill: number, range: number}   (la sortie de geo_variogram_fit)
```

Bibliothèque : `geo-krige.spq` (avec `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`, `st-extra.spq`, `geo-stats.spq`,
`geo-points.spq`, `geo-pattern.spq` et `geo-interp.spq`). Équivalents R : `gstat::krige(v ~ 1, points,
targets, model, nmax, maxdist)` et `gstat::krige.cv(v ~ 1, points, model, nmax, maxdist)` (pour l'IDW, sans modèle
et avec `set = list(idp = p)`). PostGIS n'offre aucun équivalent.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | `pred`, `residual` : l'unité de `v` ; `var` : son carré ; `zscore` : sans unité ; `<maxdist>` : mètres |
| Hypothèse sur les coordonnées | points et cibles en longitude et latitude, projetés dans `<epsg>` en mètres ; degrés et Web Mercator refusés |
| Cas limites | cible sans point : `n` 0, `pred` et `var` null ; deux points superposés, ou modèle gaussien sans effet de pépite sur des points très proches : système singulier, d'où une erreur pour cette cible ; cible située sur un point de données : la valeur de ce point, `var` 0 |
| Limites | `<nmax>` : un entier de 1 à 300, ou null ; au plus 300 points dans le système d'une cible (fixez `<nmax>` ou réduisez `<maxdist>`) ; un dépassement du budget de coût sur l'ensemble des cibles, ou plus de 20 000 000 de paires à examiner, entraîne un refus avec une seule erreur |
| Lire le résultat | `var` mesure la fiabilité de l'estimation : petite près des points, elle atteint environ deux fois le palier loin d'eux. En validation croisée, la moyenne de `zscore` devrait être proche de 0, et celle de `zscore²` proche de 1 |
| Voir aussi | [geo_variogram_fit](geo_variogram.md) pour le modèle, [geo_idw](geo_idw.md), [Interpolation](../statistiques/interpolation.md) |

## Description {#description}

**Le krigeage** estime la valeur en un lieu à partir des points voisins, comme [geo_idw](geo_idw.md), mais avec des
pondérations déduites du variogramme. La covariance de deux mesures à la distance h vaut `nugget + psill - gamma(h)` (et
`nugget + psill` à h = 0). Les pondérations retenues rendent l'estimation sans biais, avec la plus petite variance
possible. Des points proches et redondants se partagent leur poids ; un point situé au-delà de la portée reçoit un poids
faible. La variance de krigeage `var` mesure la fiabilité de l'estimation : petite près des points, elle atteint environ
deux fois le palier loin d'eux. Le modèle est un variogramme, d'ordinaire la sortie de
[geo_variogram_fit](geo_variogram.md), dont l'opérateur ignore les champs superflus. Il doit être de type `"Sph"`,
`"Exp"` ou `"Gau"`, avec un nugget et un psill positifs ou nuls, mais pas tous deux nuls, et un range strictement
positif.

Les pondérations estiment aussi la moyenne (krigeage ordinaire, le `v ~ 1` de gstat). `<nmax>` doit être un entier de 1
à 300, ou null ; toute autre valeur produit une erreur. Seuls interviennent les `<nmax>` points les plus proches (null :
tous), et parmi eux ceux qui se trouvent à `<maxdist>` mètres ou moins (null : aucune limite ; un point situé exactement
à `<maxdist>` est retenu). À égalité à la `<nmax>`-ième distance, le plus petit `tid` l'emporte. `n` donne le nombre de
points utilisés ; une cible sans aucun point reçoit `n` 0, et `pred` et `var` null (gstat : NA). L'opérateur projette
les points et les cibles dans `<epsg>`, en mètres ; comme [geo_kest](geo_kest.md), il refuse les degrés et Web Mercator.
Si `<maxdist>` est fixé, il n'apparie une cible qu'aux points des 9 cellules qui l'entourent, sur une grille de maille
`<maxdist>`, comme [geo_idw_points](geo_idw.md).

L'opérateur résout le système de chaque cible par une élimination de Cholesky de ses covariances, avec les formules de
gstat. Deux points superposés rendent ce système singulier, car leur covariance vaut le palier entier, comme dans gstat,
avec ou sans effet de pépite. Un modèle gaussien sans effet de pépite produit le même résultat sur des points très
proches les uns des autres. Cette cible produit alors une erreur, et l'opérateur traite les autres cibles (gstat : NA et
un avertissement). Une cible située sur un point de données reçoit la valeur de ce point, avec `var` 0 : une variance
inférieure à 1e-12 fois le palier est traitée comme une erreur d'arrondi et ramenée à 0.

**geo_krige_cv** prédit chaque point à partir des autres (comme `krige.cv` avec son `nfold` par défaut, égal au nombre
de points) : `residual = observed - pred`, `zscore = residual / sqrt(var)`. Sur l'ensemble des points, la moyenne de
`residual²` mesure l'erreur de la méthode. Si les variances sont correctement estimées, la moyenne de `zscore` est
proche de 0, et celle de `zscore²`, proche de 1. Un point qui a un doublon superposé obtient `var` 0 et aucun `zscore` :
il produit donc une erreur. **geo_idw_cv** fait de même avec la prédiction de geo_idw : son `pred` est celui de geo_idw
sur les mêmes paires, et un doublon à distance 0 impose sa valeur. `p`, `nmax` et `maxdist` s'emploient comme dans
geo_idw.

**Les mêmes nombres que gstat.** `validation/geostat/validate3.sh` compare les prédictions et les variances de krige et
de krige.cv sur deux couches : 400 points en conique conforme de Lambert du Québec, et les 155 échantillons de sol du
jeu meuse de sp (logarithme du zinc, en UTM 31N). Il emploie trois modèles, en voisinage global et en voisinage local
(par `nmax` et `maxdist`). Chaque nombre concorde à 4e-11 près en valeur relative : 2e-13 sur la première couche. Sur
meuse, l'écart provient de la projection, car l'UTM de l'extension s'écarte de 0,12 mm au plus de celle de PROJ ; avec
les mêmes coordonnées, il se réduit à 5e-15. Les résidus et les cotes z, petites différences entre deux valeurs, sont
comparés relativement à la valeur observée : ils concordent à 6e-10 près.

**Taille.** Le système d'une cible compte au plus 300 points. Au-delà, l'opérateur refuse le calcul et renvoie une seule
erreur, sans aucune prédiction : fixez `nmax` ou réduisez `maxdist`. Chaque système est résolu isolément, par blocs, en
environ 160 Mo et 1 s à 300 points, et en 0,04 s à 64 points, quel que soit le nombre de cibles. Le temps de calcul
croît en n³ : il est dominé par l'arithmétique de l'élimination, effectuée valeur par valeur, et non par le coût des
sous-requêtes (0,03 s à 75 points, 0,14 s à 150, de 0,5 à 0,9 s à 300 ; la revue a mesuré 0,66 s par cible à 300).
Chaque cible entraîne en outre un coût fixe, prépondérant pour un petit n (1,25 ms par cible à 30 points, 10,8 ms à 75,
68 ms à 150, 0,54 s à 300).

L'opérateur limite donc la charge de calcul au moyen d'un coût de n³ + 120 000 par cible (nul pour une cible sans
point). La somme sur les cibles ne doit pas dépasser 20 000 000 000 ; au-delà, l'opérateur renvoie une seule erreur et
aucune prédiction (d'emblée en l'absence de `maxdist`, avant même de construire les voisinages). Les cas les plus
défavorables admis ont été mesurés : 136 054 cibles de 30 points, en 158 s et 1,2 Go ; 737 cibles de 300 points, en
381 s et 250 Mo (52 335 cibles de 64 points sont permises). Au-delà de 20 000 000 de paires cible-point à examiner,
l'opérateur refuse la requête, comme geo_idw_points ; près de cette limite, la mémoire atteint 4,4 Go (mesure : 4 470
points et 4 470 cibles, `nmax` 1).

L'opérateur divise le modèle par son palier avant de construire les systèmes, puis multiplie la variance par ce même
facteur. La prédiction demeure inchangée, et aucun dépassement de capacité, ni vers le bas ni vers le haut, ne se
produit, quel que soit le palier (de 1e-310 à 1e150). Voici les mesures sur les 1 334 centroïdes municipaux du Québec
(un champ synthétique), avec un modèle exponentiel :

| Opération | Temps | Mémoire | gstat |
|---|---|---|---|
| geo_krige_points, 1 600 cibles, `nmax` 16, `maxdist` 100 km | 0,3 s | 63 Mo | 0,12 s |
| geo_krige_points, 1 600 cibles, `nmax` 64, `maxdist` 200 km | 2,4 s | 102 Mo | 0,05 s |
| geo_krige_points, 100 cibles, `nmax` 300 | 51 s | 233 Mo | 0,15 s |
| geo_krige_cv, `nmax` 16, `maxdist` 100 km | 0,9 s | 131 Mo | 20 s |
| geo_krige_cv, `nmax` 64, `maxdist` 200 km | 9,0 s | 212 Mo | 20 s |
| geo_idw_cv, `nmax` 12, `maxdist` 50 km | 0,17 s | 86 Mo | 20 s |
| geo_idw_cv, tous les points | 1,3 s | 481 Mo | 19 s |

## Exemples {#examples}

---

```mdtest-input krige-stations.json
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

```mdtest-input krige-targets.json
{"cid":1,"lon":-71.3,"lat":46.8}
{"cid":2,"lon":-71.1,"lat":46.9}
```

Reprenons les quarante stations de [geo_idw](geo_idw.md) et deux lieux. Calculons d'abord le variogramme et son
modèle sphérique :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -s -c "values {lon, lat, v:z} | geo_variogram 32198, 30000.0, 3000.0 | geo_variogram_fit 'Sph' | values {model, nugget:round(nugget * 10) / 10, psill:round(psill * 10) / 10, range:round(range)}" ~/krige-stations.json
```
```mdtest-output
{model:"Sph",nugget:27.8,psill:249.3,range:4443.}
```

Cet ajustement n'est pas unique. Une seule classe (2 317 m) se trouve sous la portée : tout modèle sphérique qui passe
par cette classe et par le palier des classes plus éloignées a donc la même erreur pondérée (0,0054342759134106). Seuls
les bits de poids faible des valeurs des classes départagent ces modèles. Le lot 2, qui sommait les classes dans un
autre ordre, avait trouvé un effet de pépite de 44,8, un psill de 232,2 et une portée de 4 613. Les exemples ci-dessous
conservent ce modèle, que gstat confirme.

---

Krigeons avec le modèle du lot 2, à partir de toutes les stations, puis des 8 plus proches situées à 5 km ou moins :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -I geo-krige.spq -s -c "values has(this, 'sid') ? {tid:sid, lon, lat, v:z} : {cid, lon, lat} | fork (geo_krige_points 32198, {model:'Sph', nugget:44.8, psill:232.2, range:4613.0}, null, null | values {nmax:null, cid, n, pred:round(pred * 1e4) / 1e4, var:round(var * 1e4) / 1e4}) (geo_krige_points 32198, {model:'Sph', nugget:44.8, psill:232.2, range:4613.0}, 8, 5000.0 | values {nmax:8, cid, n, pred:round(pred * 1e4) / 1e4, var:round(var * 1e4) / 1e4}) | sort nmax, cid" ~/krige-stations.json ~/krige-targets.json
```
```mdtest-output
{nmax:8,cid:1,n:3,pred:39.3436,var:298.5406}
{nmax:8,cid:2,n:3,pred:35.8606,var:347.7851}
{nmax:null,cid:1,n:40,pred:46.6408,var:258.6428}
{nmax:null,cid:2,n:40,pred:49.8395,var:260.9534}
```

gstat donne les mêmes valeurs avec `krige(z ~ 1, s, t, vgm(232.2, "Sph", 4613, 44.8))` : 46,6408 et 49,8395, pour
des variances de 258,6428 et 260,9534. Avec `nmax = 8, maxdist = 5000`, il donne 39,3436 et 35,8606 (trois stations
se trouvent à moins de 5 km).

---

Prédisons chaque station à partir des autres ; voici les trois premières :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -I geo-krige.spq -s -c "values {tid:sid, lon, lat, v:z} | geo_krige_cv 32198, {model:'Sph', nugget:44.8, psill:232.2, range:4613.0}, null, null | head 3 | values {tid, n, observed, pred:round(pred * 1e4) / 1e4, var:round(var * 1e4) / 1e4, residual:round(residual * 1e4) / 1e4, zscore:round(zscore * 1e4) / 1e4}" ~/krige-stations.json
```
```mdtest-output
{tid:1,n:39,observed:51.3,pred:47.9801,var:283.5129,residual:3.3199,zscore:0.1972}
{tid:2,n:39,observed:17.6,pred:30.9247,var:160.498,residual:-13.3247,zscore:-1.0518}
{tid:3,n:39,observed:54.5,pred:47.3837,var:279.4964,residual:7.1163,zscore:0.4257}
```

---

Comparons le krigeage et l'IDW (p = 2) sur ces stations : la racine de la moyenne des carrés des résidus, puis la
moyenne des cotes z et celle de leurs carrés :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -I geo-krige.spq -s -c "values {tid:sid, lon, lat, v:z} | fork (geo_krige_cv 32198, {model:'Sph', nugget:44.8, psill:232.2, range:4613.0}, null, null | values {m:'krige', residual, zscore}) (geo_idw_cv 32198, 2.0, null, null | values {m:'idw', residual, zscore:null}) | sort this | aggregate _r:=collect(residual * residual), _z:=collect(zscore), _z2:=collect(zscore * zscore), n:=count() by m | values {m, n, rmse:round(sqrt(_gs_sum(_r) / n) * 1e4) / 1e4, mean_z:_z[0] is null ? null : round(_gs_sum(_z) / n * 1e4) / 1e4, mean_z2:_z[0] is null ? null : round(_gs_sum(_z2) / n * 1e4) / 1e4} | sort m" ~/krige-stations.json
```
```mdtest-output
{m:"idw",n:40,rmse:15.459,mean_z:null,mean_z2:null}
{m:"krige",n:40,rmse:14.162,mean_z:0.0253,mean_z2:0.762}
```

Sur ces stations, l'erreur du krigeage est inférieure à celle de l'IDW (14,2 contre 15,5), et ses variances sont
légèrement surestimées (moyenne de zscore² de 0,76). gstat donne les mêmes nombres avec `krige.cv(z ~ 1, s, m)` et
`krige.cv(z ~ 1, s, set = list(idp = 2))`.

## Usages courants {#common-uses}

*Performances à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

![Carte du sud du Québec en hexagones de 100 km² : la température moyenne de juillet 2026 dépasse 21 °C dans la plaine de Montréal et en remontant la vallée du Saint-Laurent, de 19 à 21 °C sur la plus grande partie du sud, et moins de 17 °C sur l'estuaire et dans les hautes terres au nord de Québec ; les zones éloignées de toute station sont laissées en blanc](../../images/map-krige-july-temperature.svg)

> Source des données : Environnement et Changement climatique Canada (API GeoMet du SMC, climate-monthly). Contient de
> l'information sous la licence d'utilisation finale du serveur de données d'Environnement et Changement climatique Canada
> (<https://github.com/ECCC-MSC/open-data/blob/master/docs/licence/readme_fr.md>). Consulté le 2026-12-25. Modifications :
> températures moyennes mensuelles de juillet 2026, moyenne des stations situées au même endroit ; surface interpolée par krigeage
> ordinaire et regroupée en hexagones de 100 km². Environnement et Changement climatique Canada n'approuve pas ce produit.<br>
> Limites administratives : Découpages administratifs (SDA), ministère des Ressources naturelles et des Forêts (gouvernement du
> Québec), par Données Québec, CC BY 4.0 (<https://creativecommons.org/licenses/by/4.0/>). Consulté le 2026-12-25.

En juillet 2026, les températures moyennes les plus élevées, supérieures à 21 °C, se situent dans la plaine de Montréal
et le long de la vallée du Saint-Laurent. Les plus basses, inférieures à 17 °C, se situent sur les îles et les rives de
l'estuaire et dans les hautes terres au nord de Québec. La surface interpolée est un modèle, et non une observation :
les hexagones dont l'erreur type dépasse 1,5 °C sont laissés en blanc.

**Construction de la carte.** Les données de départ sont les moyennes mensuelles des stations d'ECCC situées au sud du
50° N et comptant au moins 20 jours valides
([data/eccc](https://github.com/gillesclement1/superdb-spatial-extension/tree/main/data/eccc) : station, coordonnées,
moyenne). [geo_variogram](geo_variogram.md) a ajusté un variogramme exponentiel sur des classes de 40 km, jusqu'à
400 km. La valeur au centre de chaque hexagone de 100 km² des régions du Québec est estimée à partir des 30 stations les
plus proches. [geo_idw](geo_idw.md) et [geo_tps](geo_tps.md) produisent d'autres surfaces à partir des mêmes points. Le
script [krige.sh](../../scripts/maps/krige.sh) produit la carte à partir des données.

Prenons les 25 stations situées à moins de 160 km de Montréal et le variogramme de la carte. Estimons la température
en trois lieux, puis validons par exclusion le krigeage et l'IDW sur ces stations :

```mdtest-input july.json
{"sid":"7014160","lon":-73.4347,"lat":45.8094,"t":21.49}
{"sid":"7018001","lon":-72.7333,"lat":46.5633,"t":20.91}
{"sid":"7018561","lon":-72.6806,"lat":46.3517,"t":20.85}
{"sid":"7018562","lon":-72.5161,"lat":46.3536,"t":22.15}
{"sid":"7018563","lon":-72.6833,"lat":46.3667,"t":20.73}
{"sid":"701LP0N","lon":-72.9167,"lat":46.1833,"t":22.36}
{"sid":"701Q009","lon":-72.0608,"lat":46.3036,"t":20}
{"sid":"7022579","lon":-72.85,"lat":45.0333,"t":21.08}
{"sid":"7022802","lon":-72.7739,"lat":45.3728,"t":21.32}
{"sid":"7024280","lon":-71.8236,"lat":45.3689,"t":20.17}
{"sid":"7024745","lon":-73.5792,"lat":45.5047,"t":22.99}
{"sid":"7025251","lon":-73.7408,"lat":45.4706,"t":22.86}
{"sid":"7025442","lon":-72.6572,"lat":46.2258,"t":21.38}
{"sid":"7027039","lon":-73.6789,"lat":45.1672,"t":21.17}
{"sid":"7027329","lon":-73.4169,"lat":45.5181,"t":22.26}
{"sid":"7027470","lon":-72.537,"lat":45.8254,"t":20.26}
{"sid":"7028123","lon":-71.6914,"lat":45.4386,"t":19.45}
{"sid":"702CFGG","lon":-72.1667,"lat":45.2667,"t":20.92}
{"sid":"702FHL8","lon":-73.9292,"lat":45.4272,"t":21.92}
{"sid":"702FQLF","lon":-74.2894,"lat":45.1208,"t":21.55}
{"sid":"702LED4","lon":-73.3494,"lat":45.2939,"t":21.8}
{"sid":"702S006","lon":-73.7417,"lat":45.4678,"t":22.75}
{"sid":"7032685","lon":-75.5636,"lat":45.5217,"t":21.12}
{"sid":"7034900","lon":-74.0386,"lat":45.6806,"t":21.07}
{"sid":"7077571","lon":-74.0939,"lat":46.8156,"t":18.33}
```

```mdtest-input places.json
{"cid":"Montréal, Place des Arts","lon":-73.567,"lat":45.508}
{"cid":"Saint-Jérôme","lon":-74.004,"lat":45.78}
{"cid":"Granby","lon":-72.732,"lat":45.4}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -I geo-krige.spq -s -c "
  values has(this, 'sid') ? {tid:sid, lon, lat, v:t} : {cid, lon, lat}
  | geo_krige_points 32198, {model:'Exp', nugget:0.78, psill:3.87, range:162878.0}, 30, null
  | values {cid, n, t:round(pred * 10) / 10, sd:round(sqrt(var) * 100) / 100} | sort cid" ~/july.json ~/places.json
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -I geo-krige.spq -s -c "
  values {tid:sid, lon, lat, v:t}
  | fork (geo_krige_cv 32198, {model:'Exp', nugget:0.78, psill:3.87, range:162878.0}, 30, null | values {m:'kriging', r:residual})
         (geo_idw_cv 32198, 2.0, 30, null | values {m:'idw', r:residual})
  | aggregate s:=avg(r * r) by m | values {method:m, rmse:round(sqrt(s) * 100) / 100} | sort method" ~/july.json
```
```mdtest-output
{cid:"Granby",n:25,t:21.2,sd:1.15}
{cid:"Montréal, Place des Arts",n:25,t:22.5,sd:1.05}
{cid:"Saint-Jérôme",n:25,t:21.3,sd:1.24}
{method:"idw",rmse:0.89}
{method:"kriging",rmse:0.84}
```

Le krigeage s'ajuste un peu mieux que l'IDW à ces stations (0,84 °C contre 0,89 °C). Avec un effet de pépite de 0,78,
son erreur type reste proche de 1 °C, même près des stations : elle traduit des effets locaux (une rive, une colline)
qu'aucune station voisine ne reproduit.

---

Le krigeage estime une mesure entre des stations et l'accompagne d'une erreur type : `pred` donne l'estimation, et
`sqrt(var)` son erreur type, qui augmente avec l'éloignement des stations. Les validations croisées servent à comparer
des méthodes : chaque station est retirée à tour de rôle, puis estimée à partir des autres. Plus les résidus sont
petits, meilleure est la méthode.

Prenons quinze stations météorologiques autour de Québec, situées dans les municipalités dont elles portent le nom.
Chacune est associée à une température annuelle moyenne `t` (°C), fictive, qui diminue vers le nord. La température doit
être estimée en trois lieux :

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

Le modèle reprend l'ajustement gaussien obtenu sur ces stations dans [geo_variogram](geo_variogram.md#common-uses).

---

**La température en trois lieux, avec son erreur type :**

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -I geo-krige.spq -s -c "values has(this, 'sid') ? {tid:sid, lon, lat, v:t} : {cid, lon, lat} | geo_krige_points 32198, {model:'Gau', nugget:0.044, psill:4.097, range:122694.0}, null, null | values {cid, n, t:round(pred * 10) / 10, sd:round(sqrt(var) * 100) / 100}" ~/meteo.json ~/cibles.json
```
```mdtest-output
{cid:"Québec, Parliament Hill",n:15,t:3.8,sd:0.23}
{cid:"Saint-Ferréol-les-Neiges",n:15,t:2.5,sd:0.42}
{cid:"Wendake",n:15,t:3.6,sd:0.22}
```

Saint-Ferréol-les-Neiges, au-delà des stations, présente une température estimée plus basse (2,5 °C), avec une erreur
type deux fois plus élevée que celle des lieux situés parmi les stations.

---

**Krigeage ou IDW ?** Comparons la racine de l'erreur quadratique moyenne des résidus de validation croisée de chaque
méthode :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -I geo-krige.spq -s -c "values {tid:sid, lon, lat, v:t} | fork (geo_krige_cv 32198, {model:'Gau', nugget:0.044, psill:4.097, range:122694.0}, null, null | values {m:'kriging', r:residual}) (geo_idw_cv 32198, 2.0, null, null | values {m:'idw', r:residual}) | aggregate s:=avg(r * r) by m | values {method:m, rmse:round(sqrt(s) * 100) / 100} | sort method" ~/meteo.json
```
```mdtest-output
{method:"idw",rmse:0.44}
{method:"kriging",rmse:0.2}
```

La racine de l'erreur quadratique moyenne (RMSE) du krigeage est de 0,2 °C ; celle de l'IDW est deux fois plus élevée.
En présence d'une tendance, le krigeage est donc ici le meilleur choix.
