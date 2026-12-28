# geo_geary {#geo_geary}

*Opérateur*

Calcule le C de Geary : mesure l'autocorrélation spatiale globale à partir des différences entre voisins

## Synopsis {#synopsis}

```
geo_geary <wid>
```
```
entrée:  {id: any, v: number}
sortie:  {n, n_islands, C, EC, VC_rand, VC_norm, z_rand, z_norm, p_rand, p_norm, p_rand_greater, p_norm_greater}   (une ligne)
```

Bibliothèque : `geo-autocorr.spq` (avec `geo-types.spq`, `geo.spq`, `geo-knn.spq` et `geo-stats.spq`) ; les
pondérations `<wid>` se trouvent dans la table `geo_weights` ([geo_weights_*](geo_weights.md)). Équivalent R :
`spdep::geary.test(x, listw, randomisation, zero.policy = TRUE)`. Équivalent PostGIS : aucun.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | `C`, `EC` : sans unité ; `z_*` : cotes z ; `p_*` : valeurs p, bilatérales, et `p_*_greater` unilatérales vers l'autocorrélation positive |
| Cas limites | unités sans voisin : comptées dans `n_islands`, exclues de `n` ; toutes les valeurs égales, ou moins de 4 unités avec un voisin : une erreur ; pondérations dont la somme est nulle ou négative : refusées ; une valeur null ou NaN : écartée et renvoyée sous forme d'erreur |
| Lire le résultat | `C` sous 1 : les voisins se ressemblent ; au-dessus de 1 : ils diffèrent ; `z` est positif pour une autocorrélation positive. C réagit davantage que le I de Moran aux différences entre voisins proches |
| Voir aussi | [geo_moran, geo_lisa](geo_moran.md), [geo_weights_*](geo_weights.md), [Autocorrélation spatiale](../statistiques/autocorrelation.md) |

## Description {#description}

Là où le [I de Moran](geo_moran.md) multiplie entre eux les écarts des voisins, le C de Geary élève leurs différences au carré :

```
C = (n - 1) / (2 S0) × Σ w_ij (v_i - v_j)² / Σ z_i²
```

où `z` désigne les valeurs moins leur moyenne, et `S0` la somme des pondérations. Comme spdep, l'opérateur accepte
les **pondérations négatives** : une pondération peut être un nombre quelconque, par exemple l'inverse d'une distance
ou un contraste. Il refuse seulement les pondérations dont la somme est nulle ou négative (S0 ≤ 0), et un résultat qui
n'est pas un nombre fini produit une erreur. `E(C) = 1` quand les valeurs sont réparties au hasard. Sous 1, les voisins
se ressemblent (autocorrélation positive) ; au-dessus, ils diffèrent. C réagit davantage que I aux différences entre
voisins proches ; I, lui, réagit davantage au motif d'ensemble. L'opérateur donne la variance de C sous l'hypothèse de
randomisation (`VC_rand`, qui fait intervenir le coefficient d'aplatissement des valeurs) et sous l'hypothèse de
normalité (`VC_norm`), selon les formules de spdep. `z = (1 - C) / sqrt(VC)` est positif pour une autocorrélation
positive, comme dans spdep. Les `p_*` sont bilatérales, et les `p_*_greater`, unilatérales vers l'autocorrélation
positive (l'hypothèse alternative par défaut de spdep, « greater »).

Comme spdep (`adjust.n = TRUE`), l'opérateur compte dans `n` les unités qui ont un voisin parmi les lignes (les autres
vont dans `n_islands`), et le coefficient d'aplatissement emploie ce n. geary.test garde le nombre total d'unités dans
quelques termes de la variance, et l'extension fait de même. L'opérateur soustrait la plus petite valeur de toutes les
autres avant le centrage, afin de préserver la précision de valeurs comme 1e9 augmentées de petits nombres. Des valeurs
toutes égales (variance nulle) ou moins de 4 unités avec un voisin produisent une erreur ; une valeur null ou NaN est
écartée et renvoyée sous forme d'erreur. Sur les 1 281 municipalités du Québec (contiguïté de type reine, standardisée
par ligne), le calcul prend 0,02 s, et chaque nombre concorde avec R à 1e-13 près.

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

Reprenons les neuf quartiers de [Statistique spatiale](../statistiques/intro.md), avec leurs pondérations de type reine :

```mdtest-command dir=lib
super db init -q ~/lake
for t in "wid geo_weights" "id quartiers"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use quartiers ~/quartiers.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from quartiers | values {id, geometry} | geo_weights_contig 'reine', true | load geo_weights"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from geo_weights | where wid == 'reine' | geo_weights_row | values {...this, wid:'reine_w'} | load geo_weights"
super db -attach ~/lake -s -c "from geo_weights | count() by wid | sort wid"
```
```mdtest-output
{wid:"reine",count:40}
{wid:"reine_w",count:40}
```

---

Calculons le C de Geary des valeurs avec les pondérations standardisées par ligne. Il est bien inférieur à 1 : les voisins se ressemblent.

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -I geo-autocorr.spq -s -c "from quartiers | values {id, v} | geo_geary 'reine_w' | values {n, C:round(C * 1e4) / 1e4, z_rand:round(z_rand * 1e3) / 1e3, p_rand:round(p_rand * 1e5) / 1e5, p_rand_greater:round(p_rand_greater * 1e5) / 1e5}"
```
```mdtest-output
{n:9,C:0.4866,z_rand:2.827,p_rand:0.0047,p_rand_greater:0.00235}
```

## Usages courants {#common-uses}

*Performances à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

Le C de Geary examine les différences entre voisins plutôt que les produits de leurs écarts : il réagit donc
davantage aux contrastes locaux. Un C sous 1 (`EC`) signale des voisins semblables ; au-dessus de 1, des voisins
dissemblables. Le sens est donc l'inverse de celui du I de Moran.

Prenons seize municipalités de la Beauce, tracées en carrés de 0,1° dans une grille de 4 × 4 (numérotés à partir du
sud-ouest), avec une population et un nombre de terrains contaminés fictifs. Le taux de terrains pour 1 000 habitants
est élevé dans le coin nord-ouest (Sainte-Marie, Vallée-Jonction, Saint-Joseph-de-Beauce, Saint-Frédéric) :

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

`mq` contient les voisins par contiguïté de type reine (pondérations de 1) ; `mq_w` contient les mêmes voisins, avec des pondérations standardisées par ligne.

---

**Les municipalités voisines ont-elles des taux de terrains contaminés semblables ?**

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -I geo-autocorr.spq -s -c "from munis | values {id, v:1000.0 * sites / pop} | geo_geary 'mq_w' | values {n, C:round(C * 1000) / 1000, EC, z:round(z_rand * 100) / 100, p:round(p_rand * 1e4) / 1e4}"
```
```mdtest-output
{n:16,C:0.353,EC:1.,z:4.82,p:0.}
```

C = 0,35, bien en deçà de 1 : les voisins se ressemblent, comme l'indiquait déjà le I de Moran.
