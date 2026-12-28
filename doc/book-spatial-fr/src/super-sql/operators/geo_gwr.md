# geo_gwr, geo_gwr_bw {#geo_gwr-geo_gwr_bw}

*Opérateurs*

Calculent une régression géographiquement pondérée, dont les coefficients varient d'un lieu à l'autre, ainsi que
les critères de choix de sa largeur de bande

## Synopsis {#synopsis}

```
geo_gwr <kernel>, <bw>
geo_gwr_bw <kernel>, <bws>
```
```
entrée:  {cid: any, tid: any, d: number, y: number, x1: number, x2: number}   (x2 null ou absent : une seule covariable)
geo_gwr     sortie: {cid, beta, se, t, yhat, residual, stud_residual, local_r2, diag}   (une ligne par point de données)
geo_gwr_bw  sortie: {bw, cv, aicc, trs, singular}                                     (une ligne par largeur de bande)
```

Bibliothèque : `geo-gw.spq` (avec `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`,
`st-extra.spq`, `geo-stats.spq` et `geo-points.spq`). Équivalents R :
`GWmodel::gwr.basic(y ~ x1 + x2, data, bw, kernel, adaptive = FALSE)`, ainsi que `gwr.cv` et `gwr.aic`, les critères
que minimise `bw.gwr`. Équivalent PostGIS : aucun.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | `<bw>`, `<bws>` : les unités de `d` ; `beta` : unités de y par unité de chaque covariable ; `yhat`, `residual` : les unités de y ; `t`, `stud_residual`, `local_r2` : sans unité |
| Hypothèse sur les coordonnées | les distances sont prises telles que l'appelant les fournit : planaires dans une projection, comme dans GWmodel, ou géodésiques |
| Cas limites | une régression locale singulière (moins de points de pondération non nulle que de paramètres, ou covariables colinéaires) : une erreur pour chacun de ces points, et rien d'autre ; moins de 4 points de données, `x2` dans certaines lignes seulement, un `cid` sans sa propre paire, ou une valeur null ou NaN : une erreur ; dans `geo_gwr_bw`, les ajustements singuliers sont comptés dans `singular`, et `cv`, `aicc` et `trs` valent alors null |
| Limites | une largeur de bande fixe, une ou deux covariables ; `<bws>` contient de 1 à 200 largeurs de bande fournies par l'appelant (aucune recherche par section dorée) ; chaque paire de pondération non nulle doit figurer dans l'entrée |
| Lire le résultat | la carte d'une pente locale montre où la relation est forte, faible ou inversée |
| Voir aussi | [geo_gwss](geo_gwss.md), [geo_idw](geo_idw.md) pour les paires, [Modèles géographiquement pondérés](../statistiques/gw.md) |

## Description {#description}

Une régression globale donne une seule pente pour tout le territoire. La régression géographiquement pondérée, elle,
ajuste en chaque point de données une régression de y sur une ordonnée à l'origine, x1 et x2. Chaque autre point y
intervient avec une pondération qui diminue avec sa distance : c'est le noyau `<kernel>`, de largeur de bande fixe
`<bw>`. Comme dans GWmodel, les noyaux sont `"gaussian"` exp(-(d/b)²/2), `"exponential"` exp(-d/b), `"bisquare"`
(1 - (d/b)²)² jusqu'à b, `"tricube"` (1 - (d/b)³)³ jusqu'à b et `"boxcar"` 1 jusqu'à b. La carte d'une pente locale
montre où la relation est forte, faible ou inversée.

L'entrée se compose de paires {cid, tid, d} : un point de régression, un point de données et leur distance, comme
pour [geo_idw](geo_idw.md). Cette distance peut être planaire dans une projection, comme dans GWmodel (voir plus bas),
ou géodésique. Chaque ligne porte les données de tid (y, x1, x2). Comme gwr.basic sans `regression.points`, les points
de régression sont les points de données eux-mêmes : chaque tid est aussi un cid, avec sa paire à lui-même (d 0).
Chaque paire de pondération non nulle doit être présente : toutes les paires pour les noyaux gaussien et
exponentiel, et celles qui se trouvent à moins de la largeur de bande pour les autres noyaux.

Comme gwr.basic avec sa matrice chapeau S, l'opérateur produit : `beta` [ordonnée à l'origine, x1, x2] ; `se` et
`t`, les erreurs types locales et les valeurs t (sigma² = RSS / edf) ; `yhat` et `residual` ; `stud_residual` (le
résidu divisé par sigma fois la racine de la diagonale de (I - S)(I - S)') ; `local_r2`
(1 - Σ w (y - yhat)² / Σ w (y - mean y)²) ; enfin `diag`, identique sur chaque ligne : `n`, `rss`,
`edf` = n - 2 tr(S) + tr(S'S), `enp` = n - edf (le nombre effectif de paramètres de GWmodel), `trs` = tr(S), `aic`,
`aicc`, `bic`, `r2` et `r2_adj`, selon les formules de GWmodel. Avec une seule covariable, les troisièmes éléments
valent null.

L'opérateur résout chaque régression locale avec les covariables diminuées de celles de son point, ce qui garde le
système bien conditionné (la latitude, 47 ± 1, ne se confond pas avec l'ordonnée à l'origine). Sur les municipalités
ci-dessous, les pentes concordent avec `lm` (QR) de R à 1e-13 près, alors que gwr.basic, qui résout le système brut,
s'en écarte jusqu'à 2e-7 sur une pente proche de 0. Une régression locale est singulière quand elle compte trop peu de
points de pondération non nulle (moins que de paramètres) ou des covariables colinéaires. geo_gwr produit alors une
erreur pour chacun de ces points, et rien d'autre, alors que GWmodel produit tout de même des valeurs numériques. Moins
de 4 points de données, x2 dans certaines lignes seulement, un cid sans sa propre paire, ou une valeur null ou NaN
produisent une erreur.

**geo_gwr_bw** donne, pour chaque largeur de bande du tableau `<bws>` (de 1 à 200), les deux critères de bw.gwr : `cv`,
le score de validation croisée par exclusion (*leave-one-out*) de gwr.cv, Σ (y_i - yhat_-i)², où yhat_-i est ajusté en i
sans le point i ; et `aicc`, comme gwr.aic. bw.gwr cherche la largeur de bande par section dorée ; ici, c'est l'appelant
qui fournit les largeurs candidates, d'abord une grille, puis une grille plus fine autour de la meilleure (les paires
doivent couvrir la plus grande largeur). Quand un ajustement local (avec ou sans son point) est singulier, `singular` en
fait le compte, et `cv`, `aicc` et `trs` valent null ; GWmodel donne alors Inf ou un score tiré de ces ajustements.

Nous avons mesuré les opérateurs sur 1 051 municipalités du sud du Québec (logarithme de la densité en fonction du
logarithme de la superficie et de la latitude, noyau bicarré de 100 km, 362 295 paires à moins de 150 km). geo_gwr
prend 0,3 s et 220 Mo (GWmodel : 0,04 s) ; geo_gwr_bw, pour trois largeurs de bande, 1,0 s. Le score cv égale celui
de gwr.cv à 1e-12 près, et les diagnostics concordent à 2e-11 près.

## Exemples {#examples}

---

```mdtest-input gw.json
{"tid":1,"px":2772.49794220552,"py":1347.34967723489,"x1":3.302,"x2":173.876,"y":4.6066}
{"tid":2,"px":5.18312910571694,"py":7523.63343257457,"x1":9.6794,"x2":80.8,"y":11.0268}
{"tid":3,"px":5106.08372977003,"py":1740.83606572822,"x1":4.7576,"x2":136.342,"y":10.2241}
{"tid":4,"px":140.479083638638,"py":5798.33135474473,"x1":1.0996,"x2":121.335,"y":1.3414}
{"tid":5,"px":646.897766273469,"py":7513.12012318522,"x1":6.0774,"x2":93.921,"y":9.1233}
{"tid":6,"px":9548.49225468934,"py":1827.97547895461,"x1":8.387,"x2":142.337,"y":24.4241}
{"tid":7,"px":864.958912134171,"py":573.405064642429,"x1":3.4181,"x2":138.664,"y":4.0429}
{"tid":8,"px":2899.75009160116,"py":4984.87691162154,"x1":2.8495,"x2":117.564,"y":5.0754}
{"tid":9,"px":8806.99172848836,"py":1921.67015979066,"x1":3.7842,"x2":138.369,"y":10.4253}
{"tid":10,"px":1232.16201318428,"py":6197.35140819103,"x1":6.5088,"x2":73.783,"y":9.8087}
{"tid":11,"px":1751.12922675908,"py":6860.47277413309,"x1":5.907,"x2":95.842,"y":9.0438}
{"tid":12,"px":4407.50271780416,"py":4255.48396538943,"x1":4.7531,"x2":64.144,"y":10.4112}
{"tid":13,"px":9071.8297357671,"py":4262.01716065407,"x1":3.4738,"x2":109.882,"y":11.0147}
{"tid":14,"px":8510.41866932064,"py":2045.11828254908,"x1":5.4565,"x2":67.527,"y":16.4306}
{"tid":15,"px":7339.87492742017,"py":9388.93928658217,"x1":7.2389,"x2":84.48,"y":19.3834}
{"tid":16,"px":5736.85721494257,"py":5357.28974733502,"x1":5.3131,"x2":97.655,"y":13.8419}
{"tid":17,"px":4817.65535892919,"py":2704.73998272792,"x1":3.6225,"x2":89.522,"y":9.1795}
{"tid":18,"px":3306.10994482413,"py":3323.44514783472,"x1":5.9059,"x2":32.251,"y":11.5489}
{"tid":19,"px":1576.60248922184,"py":3640.11540776119,"x1":2.8649,"x2":91.404,"y":5.0273}
{"tid":20,"px":4801.3405338861,"py":2202.99828564748,"x1":5.8031,"x2":108.418,"y":12.6989}
{"tid":21,"px":2037.12594695389,"py":508.657889440656,"x1":4.8705,"x2":53.316,"y":9.1176}
{"tid":22,"px":6803.6738759838,"py":4962.98735961318,"x1":5.631,"x2":116.325,"y":14.7928}
{"tid":23,"px":3637.88028014824,"py":5081.30460744724,"x1":3.7886,"x2":53.845,"y":7.8403}
{"tid":24,"px":3503.48383421078,"py":2359.25389686599,"x1":3.1848,"x2":91.226,"y":7.0324}
{"tid":25,"px":619.884438347071,"py":8137.3456842266,"x1":9.5232,"x2":96.664,"y":12.1419}
{"tid":26,"px":4830.17750550061,"py":4191.03485764936,"x1":3.7935,"x2":107.757,"y":8.3075}
{"tid":27,"px":3991.43285583705,"py":1913.99767063558,"x1":2.4043,"x2":111.671,"y":4.9094}
{"tid":28,"px":162.145779468119,"py":6488.99591062218,"x1":6.0129,"x2":160.466,"y":5.7338}
{"tid":29,"px":1250.83255348727,"py":8132.80704664066,"x1":3.2933,"x2":90.29,"y":4.79}
{"tid":30,"px":3981.49442393333,"py":2255.01514505595,"x1":1.9879,"x2":111.36,"y":3.707}
{"tid":31,"px":5049.17626501992,"py":3654.70392396674,"x1":7.4047,"x2":52.123,"y":17.2057}
{"tid":32,"px":3276.79358422756,"py":7646.07606455684,"x1":2.9443,"x2":120.132,"y":5.8098}
{"tid":33,"px":4117.79605317861,"py":143.792452290654,"x1":6.8765,"x2":112.772,"y":12.8618}
{"tid":34,"px":2024.13034392521,"py":4763.63509427756,"x1":3.9137,"x2":120.688,"y":5.8352}
{"tid":35,"px":8126.68203841895,"py":8105.86106032133,"x1":6.0262,"x2":70.278,"y":18.1267}
{"tid":36,"px":6420.31987197697,"py":2393.13981495798,"x1":4.2948,"x2":125.252,"y":10.0643}
{"tid":37,"px":2768.73307069764,"py":7654.23100208864,"x1":7.6531,"x2":150.929,"y":11.4867}
{"tid":38,"px":1035.56007146835,"py":1930.27812987566,"x1":2.7197,"x2":147.592,"y":3.8006}
{"tid":39,"px":2560.02754438668,"py":5870.07059017196,"x1":7.8262,"x2":77.008,"y":12.7858}
{"tid":40,"px":578.589488286525,"py":2230.74064822868,"x1":3.7956,"x2":91.542,"y":5.3255}
{"tid":41,"px":2474.55857461318,"py":7851.98322730139,"x1":4.1167,"x2":100.18,"y":7.2187}
{"tid":42,"px":2150.11228807271,"py":6771.69936243445,"x1":5.4873,"x2":83.021,"y":9.3695}
{"tid":43,"px":4936.73762306571,"py":4090.48257395625,"x1":6.1936,"x2":117.559,"y":13.1408}
{"tid":44,"px":6534.46026844904,"py":4088.54218199849,"x1":4.7599,"x2":103.197,"y":11.7063}
{"tid":45,"px":3290.25805229321,"py":2065.35162869841,"x1":0.8605,"x2":60.75,"y":2.762}
{"tid":46,"px":8638.87825980783,"py":2639.83892509714,"x1":6.1713,"x2":97.07,"y":17.8797}
{"tid":47,"px":6377.89903208613,"py":6913.68856932968,"x1":5.9788,"x2":57.439,"y":15.4688}
{"tid":48,"px":137.805955018848,"py":7404.03133211657,"x1":2.9868,"x2":92.413,"y":4.5014}
{"tid":49,"px":5291.64811130613,"py":5632.41333933547,"x1":7.5393,"x2":100.934,"y":15.6802}
{"tid":50,"px":8343.63039350137,"py":1430.74140418321,"x1":7.2478,"x2":98.949,"y":20.0505}
{"tid":51,"px":5028.55923492461,"py":7063.06485692039,"x1":6.685,"x2":115.474,"y":14.5833}
{"tid":52,"px":5977.6076558046,"py":899.552744813263,"x1":8.2412,"x2":109.972,"y":18.9158}
{"tid":53,"px":4255.95070933923,"py":4377.62292567641,"x1":5.8953,"x2":128.294,"y":10.3274}
{"tid":54,"px":3122.0464874059,"py":8220.75630770996,"x1":0.4022,"x2":109.349,"y":1.6093}
{"tid":55,"px":2219.2722489126,"py":6695.94350038096,"x1":4.8417,"x2":67.318,"y":7.7029}
{"tid":56,"px":4434.26229059696,"py":3027.6668118313,"x1":3.9539,"x2":131.876,"y":7.7475}
{"tid":57,"px":4125.24091312662,"py":9316.07491336763,"x1":4.1648,"x2":70.28,"y":9.1288}
{"tid":58,"px":8157.02560124919,"py":4485.97747599706,"x1":5.6098,"x2":134.487,"y":15.7595}
{"tid":59,"px":1626.58916786313,"py":5239.87929802388,"x1":4.9373,"x2":126.458,"y":6.5054}
{"tid":60,"px":5969.83389463276,"py":2452.11247354746,"x1":5.2102,"x2":134.86,"y":12.1386}
```

Prenons soixante points dans un carré de 10 km (coordonnées planaires `px`, `py` en mètres), où l'effet de x1 sur y
croît d'ouest en est (y = 3 + (1 + px / 5000) x1 - 0,02 x2 + bruit). Calculons les pentes locales de x1 aux trois
premiers points :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-gw.spq -s -c "values {k:0, p:this} | fork (pass) (pass) | join as {A, B} on A.k = B.k | values {cid:A.p.tid, tid:B.p.tid, d:sqrt(pow(A.p.px - B.p.px, 2.0) + pow(A.p.py - B.p.py, 2.0)), y:B.p.y, x1:B.p.x1, x2:B.p.x2} | geo_gwr 'bisquare', 4000.0 | head 3 | values {cid, b0:round(beta[0] * 1e5) / 1e5, b1:round(beta[1] * 1e5) / 1e5, b2:round(beta[2] * 1e7) / 1e7, se1:round(se[1] * 1e7) / 1e7, local_r2:round(local_r2 * 1e6) / 1e6}" ~/gw.json
```
```mdtest-output
{cid:1,b0:1.42511,b1:1.99425,b2:-0.0164481,se1:0.1248171,local_r2:0.979811}
{cid:2,b0:4.19837,b1:1.09976,b2:-0.026533,se1:0.0967353,local_r2:0.966102}
{cid:3,b0:1.11146,b1:2.22984,b2:-0.0123142,se1:0.1069221,local_r2:0.979073}
```

GWmodel donne les mêmes valeurs avec `gwr.basic(y ~ x1 + x2, sp, bw = 4000, kernel = "bisquare")` : 1,42511,
1,99425, -0,0164481, x1_SE 0,1248171 et Local_R2 0,979811 au premier point.

---

Examinons les diagnostics (GWmodel : AICc 179,0205, enp 21,8347, R² 0,98118), puis la pente de x1 d'ouest en est
(sa moyenne par tiers de px) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-gw.spq -s -c "values {k:0, p:this} | fork (pass) (pass) | join as {A, B} on A.k = B.k | values {cid:A.p.tid, tid:B.p.tid, d:sqrt(pow(A.p.px - B.p.px, 2.0) + pow(A.p.py - B.p.py, 2.0)), y:B.p.y, x1:B.p.x1, x2:B.p.x2} | geo_gwr 'bisquare', 4000.0 | head 1 | values {aicc:round(diag.aicc * 1e4) / 1e4, enp:round(diag.enp * 1e4) / 1e4, r2:round(diag.r2 * 1e6) / 1e6}" ~/gw.json
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-gw.spq -s -c "fork (values {k:0, p:this} | fork (pass) (pass) | join as {A, B} on A.k = B.k | values {cid:A.p.tid, tid:B.p.tid, d:sqrt(pow(A.p.px - B.p.px, 2.0) + pow(A.p.py - B.p.py, 2.0)), y:B.p.y, x1:B.p.x1, x2:B.p.x2} | geo_gwr 'bisquare', 4000.0 | values {tid:cid, b1:beta[1]}) (values {tid, px}) | join as {G, P} on G.tid = P.tid | aggregate b1:=avg(G.b1) by third:=floor(P.px / 3334.0)::int64 | values {third, b1:round(b1 * 100) / 100} | sort third" ~/gw.json
```
```mdtest-output
{aicc:179.0205,enp:21.8347,r2:0.98118}
{third:0,b1:1.4}
{third:1,b1:2.13}
{third:2,b1:2.67}
```

---

Choisissons la largeur de bande : calculons le score de validation croisée sur une grille, puis autour du meilleur résultat (bw.gwr : 3 906 m) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-gw.spq -s -c "values {k:0, p:this} | fork (pass) (pass) | join as {A, B} on A.k = B.k | values {cid:A.p.tid, tid:B.p.tid, d:sqrt(pow(A.p.px - B.p.px, 2.0) + pow(A.p.py - B.p.py, 2.0)), y:B.p.y, x1:B.p.x1, x2:B.p.x2} | geo_gwr_bw 'bisquare', [3000.0, 3500.0, 4000.0, 5000.0, 6000.0, 8000.0] | values {bw, cv:cv is null ? null : round(cv * 1e3) / 1e3, singular}" ~/gw.json
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-gw.spq -s -c "values {k:0, p:this} | fork (pass) (pass) | join as {A, B} on A.k = B.k | values {cid:A.p.tid, tid:B.p.tid, d:sqrt(pow(A.p.px - B.p.px, 2.0) + pow(A.p.py - B.p.py, 2.0)), y:B.p.y, x1:B.p.x1, x2:B.p.x2} | geo_gwr_bw 'bisquare', [3800.0, 3850.0, 3900.0, 3950.0] | values {bw, cv:round(cv * 1e5) / 1e5}" ~/gw.json
```
```mdtest-output
{bw:3000.,cv:null,singular:2}
{bw:3500.,cv:84.563,singular:0}
{bw:4000.,cv:73.198,singular:0}
{bw:5000.,cv:91.432,singular:0}
{bw:6000.,cv:119.699,singular:0}
{bw:8000.,cv:185.027,singular:0}
{bw:3800.,cv:73.39074}
{bw:3850.,cv:73.03125}
{bw:3900.,cv:72.90963}
{bw:3950.,cv:72.98318}
```

À 3 000 m, deux points conservent moins de trois voisins une fois eux-mêmes exclus : leurs ajustements sont singuliers,
et le score vaut null (gwr.cv donne 1 979,8, tiré de ces ajustements). Le score atteint son minimum près de 3 900 m ;
bw.gwr trouve 3 906 m (CV 72,9086). La pente de x1 monte de 1,40 à l'ouest à 2,67 à l'est, conformément à la
construction des données.

## Usages courants {#common-uses}

*Performances à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

![Carte de la région métropolitaine de recensement de Québec par aire de diffusion : la pente locale des frais de logement mensuels des propriétaires selon le revenu des ménages ; la plus forte (6 $ ou plus par tranche de 1 000 $) dans les banlieues nord et ouest, plus faible à Sainte-Foy, négative dans le vieux centre sur les deux rives du fleuve, non significative dans de nombreuses aires](../../images/maps/gwr-housing-quebec.svg)

<small>Adapté de Statistique Canada, Profil du recensement, Recensement de la population de 2021 (98-401-X2021006) et Fichiers des limites du Recensement de 2021 (92-160-X), date de référence 2021. Cela ne constitue pas une approbation de ce produit par Statistique Canada. Contient de l'information visée par la Licence du gouvernement ouvert – Canada (https://ouvert.canada.ca/fr/licence-du-gouvernement-ouvert-canada). Consulté le 2026-12-25.</small><br>
<small>Hydrographie : Géobase du réseau hydrographique du Québec (GRHQ), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25.</small>

Sur les 1 035 aires de diffusion urbaines de la région de Québec, une seule régression donne 1,9 $ de frais de
logement mensuels pour les propriétaires par tranche de 1 000 $ de revenu médian des ménages. Les pentes locales vont
de -5 à 12 $. La relation est la plus forte dans les banlieues nord et ouest (6 $ ou plus), faible à Sainte-Foy et
négative dans le vieux centre, sur les deux rives du fleuve. Dans 455 aires, la pente locale n'est pas
significative : les données y sont trop peu nombreuses ou trop bruitées pour distinguer la pente de zéro, ce qui ne
prouve pas qu'elle soit nulle. Une pente unique pour toute la région masque donc à la fois des lieux où le revenu
renseigne beaucoup sur le coût de la propriété et d'autres où les données ne permettent pas de trancher.

**Construction de la carte.** Nous tirons du Profil du recensement de 2021 deux valeurs pour chaque aire de
diffusion de la région métropolitaine de recensement de Québec : le revenu total médian des ménages et les frais de
logement mensuels médians des logements possédés. Nous y joignons les limites cartographiques
([data/statcan](https://github.com/gillesclement1/superdb-spatial-extension/tree/main/data/statcan)). Un noyau
bicarré fixe exige assez de voisins partout : la régression garde donc les aires qui ont les deux valeurs et au moins
25 autres aires à moins de 4 km, soit les aires urbaines. Les distances séparent les centroïdes dans la conique
conforme de Lambert du Québec. La largeur de bande de 4 km donne les plus petits `cv` et `aicc` de geo_gwr_bw entre
2,5 et 8 km. Une pente est dite significative quand sa valeur `t` locale dépasse ±1,96 (sans correction pour le
nombre d'aires). Le script [gwr-housing.sh](../../scripts/maps/gwr-housing.sh) dessine la carte à partir des
données, en SuperSQL seulement (`sh doc/book-spatial/src/scripts/maps/gwr-housing.sh data map.svg` à la racine du
dépôt) ; [fetch-stats.sh](../../scripts/maps/fetch-stats.sh) télécharge les sources et reconstruit les données.

Appliquons les mêmes étapes aux 312 aires du centre (centroïdes entre -71,32 et -71,18 de longitude, et entre
46,77 et 46,85 de latitude), avec un noyau bicarré de 3 km :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -o ~/da.bsup -c "
  from '../../../../data/statcan/quebec-da.jsonl' | where income is not null and owner_cost is not null
  | values {id:dauid, c:st_centroid(geometry).coordinates, y:owner_cost, x1:income / 1000.0}
  | where c[0] > -71.32 and c[0] < -71.18 and c[1] > 46.77 and c[1] < 46.85
  | values {id, xy:st_transform(st_point(c[0], c[1]), 4326, 32198).coordinates, y, x1}"
super -o ~/pairs.bsup -c "from '$HOME/da.bsup' | join (from '$HOME/da.bsup') as {a, b} on true
  | values {cid:a.id, tid:b.id, d:sqrt(pow(a.xy[0] - b.xy[0], 2) + pow(a.xy[1] - b.xy[1], 2)), y:b.y, x1:b.x1} | where d <= 3000.0"
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-gw.spq -s -c "
  geo_gwr 'bisquare', 3000.0 | values {b:beta[1], t:t[1]}
  | aggregate areas:=count(), negative:=count() filter (t <= -1.96), positive:=count() filter (t >= 1.96), b_min:=min(b), b_max:=max(b)
  | values {areas, negative, positive, b_min:round(b_min * 10) / 10, b_max:round(b_max * 10) / 10}" ~/pairs.bsup
```
```mdtest-output
{areas:312,negative:5,positive:63,b_min:-13.4,b_max:5.3}
```

Dans le centre seul, la pente est significative dans 68 des 312 aires, et positive dans 63 d'entre elles.

---

La régression géographiquement pondérée convient quand une relation peut varier d'un lieu à l'autre : elle ajuste
une régression par municipalité, sur ses voisines pondérées selon la distance. Lisez `beta[1]` comme la pente locale,
et `local_r2` comme la qualité de l'ajustement du modèle local. Choisissez d'abord la largeur de bande avec
`geo_gwr_bw` : le plus petit `aicc` l'emporte.

Prenons seize municipalités de la Beauce, tracées en carrés de 0,1° dans une grille de 4 × 4 (numérotées à partir
du sud-ouest), avec une population et un nombre de terrains contaminés fictifs. Le taux de terrains pour
1 000 habitants est élevé dans le coin nord-ouest (Sainte-Marie, Vallée-Jonction, Saint-Joseph-de-Beauce,
Saint-Frédéric) :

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

Chaque municipalité devient un point au centre de son carré ; `y` est son taux de terrains pour 1 000 habitants,
et `x`, une part fictive de terrains industriels (en %). Les paires de municipalités, avec leur distance géodésique
`d`, forment l'entrée des opérateurs :

---

**Choisir la largeur de bande.** Calculons l'AICc pour cinq largeurs de bande, en mètres :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-gw.spq -s -c "
  from '$HOME/munis.json'
  | values {k:0, id, lon:geometry.coordinates[0][0][0] + 0.05, lat:geometry.coordinates[0][0][1] + 0.05,
            y:1000.0 * sites / pop, x:[4.0, 2.0, 3.0, 2.5, 5.0, 3.0, 2.0, 1.5, 9.0, 7.0, 3.5, 2.0, 12.0, 8.0, 4.0, 2.0][id - 1]}
  | fork (pass) (pass) | join as {A, B} on A.k = B.k
  | values {cid:A.id, tid:B.id, d:geo_geodesic(A.lon, A.lat, B.lon, B.lat), x:B.x, y:B.y}
  | values {cid, tid, d, y, x1:x} | geo_gwr_bw 'bisquare', [15000.0, 20000.0, 25000.0, 35000.0, 50000.0]
  | values {bw, aicc:round(aicc * 100) / 100}"
```
```mdtest-output
{bw:15000.,aicc:70.1}
{bw:20000.,aicc:30.22}
{bw:25000.,aicc:22.63}
{bw:35000.,aicc:18.07}
{bw:50000.,aicc:18.92}
```

La largeur de 35 km donne le plus petit AICc.

---

**Combien de terrains de plus par point de pourcentage de terrains industriels, municipalité par municipalité ?** Examinons la pente locale aux quatre coins :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-gw.spq -s -c "
  from '$HOME/munis.json'
  | values {k:0, id, lon:geometry.coordinates[0][0][0] + 0.05, lat:geometry.coordinates[0][0][1] + 0.05,
            y:1000.0 * sites / pop, x:[4.0, 2.0, 3.0, 2.5, 5.0, 3.0, 2.0, 1.5, 9.0, 7.0, 3.5, 2.0, 12.0, 8.0, 4.0, 2.0][id - 1]}
  | fork (pass) (pass) | join as {A, B} on A.k = B.k
  | values {cid:A.id, tid:B.id, d:geo_geodesic(A.lon, A.lat, B.lon, B.lat), x:B.x, y:B.y}
  | values {cid, tid, d, y, x1:x} | geo_gwr 'bisquare', 35000.0 | where cid in [1, 4, 13, 16]
  | values {cid, slope:round(beta[1] * 1000) / 1000, local_r2:round(local_r2 * 100) / 100}"
```
```mdtest-output
{cid:1,slope:0.314,local_r2:0.83}
{cid:4,slope:0.309,local_r2:0.9}
{cid:13,slope:0.281,local_r2:0.95}
{cid:16,slope:0.288,local_r2:0.92}
```

Les pentes sont proches, de 0,28 à 0,31 terrain de plus pour 1 000 habitants par point de pourcentage de terrains
industriels : dans cette région fictive, la relation est à peu près la même partout. Des pentes qui diffèrent, ou qui
changent de signe, montreraient où elle cesse de tenir.
