# geo_gwss {#geo_gwss}

*Opérateur*

Calcule des statistiques descriptives géographiquement pondérées : la moyenne, la dispersion, l'asymétrie et la
corrélation locales des valeurs autour de chaque lieu

## Synopsis {#synopsis}

```
geo_gwss <kernel>, <bw>
```
```
entrée:  {cid: any, tid: any, d: number, x: number, y: number}     (y null ou absent : x seul)
sortie:  {cid, n, sum_w, mean_x, sd_x, var_x, skew_x, cv_x, mean_y, sd_y, var_y, skew_y, cv_y, cov, corr, spearman}
```

Bibliothèque : `geo-gw.spq` (avec `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`,
`st-extra.spq`, `geo-stats.spq` et `geo-points.spq`). Équivalent R :
`GWmodel::gwss(data, vars = c("x", "y"), kernel, adaptive = FALSE, bw)`. Équivalent PostGIS : aucun.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | `<bw>` : les unités de `d` ; `mean_*`, `sd_*` : les unités de la valeur ; `var_*` : leur carré ; `skew_*`, `cv_*`, `corr`, `spearman` : sans unité |
| Hypothèse sur les coordonnées | les distances sont prises telles que l'appelant les fournit, comme pour [geo_idw](geo_idw.md) |
| Cas limites | null là où une valeur n'est pas définie : l'asymétrie d'une constante, le cv d'une moyenne nulle, la covariance d'un seul point ; un `cid` ou un `tid` null, une distance négative ou une valeur non numérique : écarté et renvoyé sous forme d'erreur |
| Limites | une largeur de bande fixe seulement ; comme gwss, `spearman` calcule les rangs sur l'ensemble des données, et non localement |
| Voir aussi | [geo_gwr](geo_gwr.md) pour les noyaux, [geo_lee](geo_lee.md), [Modèles géographiquement pondérés](../statistiques/gw.md) |

## Description {#description}

En chaque lieu cid, les valeurs x (et y) des points de données tid interviennent avec une pondération qui décroît en
fonction de leur distance d. L'opérateur emploie les noyaux de [geo_gwr](geo_gwr.md) et la largeur de bande fixe `<bw>`.
Une fois les pondérations divisées par leur somme, il calcule : `mean` Σ w x ; `var` Σ w (x - mean)² (non corrigée,
comme dans gwss) ; `sd`, sa racine ; `skew` Σ w (x - mean)³ / sd³ ; `cv` sd / mean. `cov` correspond à cov.wt de R
(divisée par 1 - Σ w², comme dans gwss) ; `corr` est la corrélation de Pearson pondérée ; `spearman`, la corrélation
pondérée des rangs de x et de y parmi tous les points de données. Comme dans gwss, ces rangs portent sur l'ensemble des
données, et non sur le voisinage ; les égalités reçoivent le rang moyen. `n` compte les paires de pondération non nulle,
et `sum_w` totalise leurs pondérations. Là où une valeur n'est pas définie, le résultat reste null : l'asymétrie d'une
constante, le cv d'une moyenne nulle, la covariance d'un seul point.

L'appelant fournit les paires {cid, tid, d}, comme pour [geo_idw](geo_idw.md) ; les lieux ne sont pas forcément
des points de données. Un cid ou un tid null, une distance négative ou une valeur non numérique est écarté et renvoyé
sous forme d'erreur. Sur les 1 051 municipalités du sud du Québec, avec un noyau bicarré de 100 km, le calcul prend
0,15 s (gwss : 0,34 s) et concorde à 3e-12 près.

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

Autour de chacun des trois premiers points, dans un rayon de 4 km (noyau bicarré), calculons la moyenne et la
dispersion locales de x1, ainsi que sa corrélation avec y :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-gw.spq -s -c "values {k:0, p:this} | fork (pass) (pass) | join as {A, B} on A.k = B.k | values {cid:A.p.tid, tid:B.p.tid, d:sqrt(pow(A.p.px - B.p.px, 2.0) + pow(A.p.py - B.p.py, 2.0)), y:B.p.y, x1:B.p.x1, x2:B.p.x2} | values {cid, tid, d, x:x1, y} | geo_gwss 'bisquare', 4000.0 | head 3 | values {cid, n, mean_x:round(mean_x * 1e5) / 1e5, sd_x:round(sd_x * 1e5) / 1e5, corr:round(corr * 1e6) / 1e6, spearman:round(spearman * 1e6) / 1e6}" ~/gw.json
```
```mdtest-output
{cid:1,n:27,mean_x:3.75713,sd_x:1.68055,corr:0.935061,spearman:0.940865}
{cid:2,n:19,mean_x:5.66175,sd_x:2.56267,corr:0.923426,spearman:0.922258}
{cid:3,n:30,mean_x:4.62392,sd_x:1.86524,corr:0.961828,spearman:0.953472}
```

La fonction gwss de GWmodel donne les mêmes valeurs : x1_LM 3,75713, x1_LSD 1,68055, Corr 0,935061 et Spearman 0,940865 au premier point.

## Usages courants {#common-uses}

*Performances à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

Les statistiques géographiquement pondérées permettent de vérifier si une moyenne ou une corrélation demeure stable sur
l'ensemble du territoire : chaque municipalité reçoit les statistiques de son voisinage, pondérées selon la distance
(avec `bisquare`, la pondération devient nulle au-delà de `bw`).

Prenons seize municipalités de la Beauce, représentées par des carrés de 0,1° dans une grille de 4 × 4 (numérotées à
partir du sud-ouest), avec une population et un nombre de terrains contaminés fictifs. Le taux de terrains pour 1 000
habitants est élevé dans le coin nord-ouest (Sainte-Marie, Vallée-Jonction, Saint-Joseph-de-Beauce, Saint-Frédéric) :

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

**Le lien entre terrains industriels et terrains contaminés est-il le même au sud et au nord ?** Calculons la moyenne et la corrélation locales dans un rayon de 25 km :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-gw.spq -s -c "
  from '$HOME/munis.json'
  | values {k:0, id, lon:geometry.coordinates[0][0][0] + 0.05, lat:geometry.coordinates[0][0][1] + 0.05,
            y:1000.0 * sites / pop, x:[4.0, 2.0, 3.0, 2.5, 5.0, 3.0, 2.0, 1.5, 9.0, 7.0, 3.5, 2.0, 12.0, 8.0, 4.0, 2.0][id - 1]}
  | fork (pass) (pass) | join as {A, B} on A.k = B.k
  | values {cid:A.id, tid:B.id, d:geo_geodesic(A.lon, A.lat, B.lon, B.lat), x:B.x, y:B.y}
  | geo_gwss 'bisquare', 25000.0 | where cid in [1, 13]
  | values {cid, n, mean_rate:round(mean_y * 100) / 100, corr:round(corr * 100) / 100}"
```
```mdtest-output
{cid:1,n:9,mean_rate:1.04,corr:0.63}
{cid:13,n:9,mean_rate:3.01,corr:0.94}
```

Autour de Sainte-Marie (13), le taux est trois fois plus élevé et suit de près la part de terrains industriels (0,94) ;
autour de Saint-Georges (1), la relation est plus faible (0,63).
