# geo_moran_mc, geo_lisa_perm {#geo_moran_mc-geo_lisa_perm}

*Opérateurs*

Calculent le I de Moran global et local, avec des valeurs p obtenues par permutation plutôt que par l'approximation
normale

## Synopsis {#synopsis}

```
geo_moran_mc <wid>, <nsim>, <seed>
geo_lisa_perm <wid>, <nsim>, <seed>
```
```
entrée:         {id: any, v: number}
geo_moran_mc:   {n, nsim, seed, I, rank, p_greater, p_less, p_two_sided, mean, var}             (une ligne)
geo_lisa_perm:  {id, v, ii, e_ii, var_ii, z, p, p_sim, p_folded, skewness, kurtosis, quadrant}  (une ligne par id)
```

Bibliothèque : `geo-perm.spq` (avec `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`, `st-extra.spq`, `geo-stats.spq`
et `geo-points.spq`) ; les pondérations `<wid>` se trouvent dans la table `geo_weights` ([geo_weights_*](geo_weights.md)).
Équivalents R : `spdep::moran.mc(x, listw, nsim, zero.policy = TRUE, alternative)` et
`spdep::localmoran_perm(x, listw, nsim, zero.policy = TRUE)`. PostGIS n'offre aucun équivalent.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | `I`, `ii` : sans unité ; `z` : cote z ; `p_*`, `p` : valeurs p ; `rank` : de 1 à `nsim + 1` |
| Cas limites | île : aucune simulation, colonnes null ; valeurs toutes égales : erreur ; pondérations de somme nulle ou négative : refusées par `geo_moran_mc` ; unité voisine d'elle-même : refusée par `geo_lisa_perm` |
| Limites | `nsim` : de 1 à 9 999 ; `seed` : un entier supérieur ou égal à 1 ; `geo_lisa_perm` refuse plus de 500 000 000 de tirages (unités × `nsim` × plus grand nombre de voisins) ; les valeurs p s'écartent de celles de R de l'erreur de Monte-Carlo, environ `sqrt(p (1 - p) / nsim)` |
| Lire le résultat | une valeur p de 0 n'est pas une certitude : lisez-la comme p < 1 / (nsim + 1). La même graine donne les mêmes valeurs p : consignez-la avec le résultat |
| Voir aussi | [geo_moran, geo_lisa](geo_moran.md), [geo_emerging_hotspots](geo_emerging_hotspots.md), [Autocorrélation spatiale](../statistiques/autocorrelation.md) |

## Description {#description}

Les valeurs p de [geo_moran et geo_lisa](geo_moran.md) supposent que la statistique suit une loi normale, hypothèse
fragile lorsque les unités sont peu nombreuses ou les valeurs asymétriques. Un test par permutation s'affranchit de
cette hypothèse : il réattribue aléatoirement les valeurs aux unités, `nsim` fois, recalcule chaque fois la
statistique, puis dénombre les permutations qui produisent une statistique au moins aussi extrême que celle de la
disposition observée.

**`geo_moran_mc`** renvoie le I de Moran (comme `geo_moran`) et son rang parmi les `nsim` valeurs simulées
augmentées de la valeur observée ; les ex aequo reçoivent leur rang moyen, comme avec `rank` de R. Il renvoie aussi
les trois valeurs p de `moran.mc` : `p_greater = (nsim + 2 - rank) / (nsim + 1)` (autocorrélation supérieure à celle
d'une répartition aléatoire, hypothèse alternative par défaut de R), `p_less = 1 - p_greater` et `p_two_sided`.
`mean` et `var` donnent la moyenne et la variance des valeurs simulées. `n` compte les unités qui ont au moins un
voisin (l'`adjust.n` de spdep). `p_greater` vaut au moins `1 / (nsim + 1)` : avec 999 permutations, elle ne peut
descendre sous 0,001. En revanche, `p_less` (au rang 1) et `p_two_sided` (au rang `nsim + 1`) atteignent exactement 0,
comme avec les formules de spdep. **Une valeur p de 0 n'est pas une certitude : lisez-la comme p < 1 / (nsim + 1).**

**`geo_lisa_perm`** renvoie, pour chaque unité, le I de Moran local `ii` et sa distribution sous permutation
conditionnelle. L'unité conserve sa valeur, et les valeurs de ses voisins sont tirées parmi les autres unités, `nsim`
fois (avec remise, comportement par défaut de `localmoran_perm`). `e_ii` et `var_ii` donnent la moyenne et la variance
des valeurs simulées ; `z = (ii - e_ii) / sqrt(var_ii)`, et `p` est la valeur p bilatérale correspondante sous
l'approximation normale. `p_sim` est la valeur p bilatérale déduite du rang (le `Pr(z != E(Ii)) Sim` de spdep), et
`p_folded`, la valeur repliée (`Pr(folded) Sim` : l'effectif de la plus petite queue, plus un, divisé par `nsim + 1`).
`skewness` et `kurtosis` décrivent l'asymétrie et l'aplatissement des valeurs simulées (le type 3 d'e1071, comme dans
spdep). `quadrant` reprend celui de `geo_lisa`. Une île ne fait l'objet d'aucune simulation : ses colonnes sont null.
`p_folded` vaut au moins `1 / (nsim + 1)`. `p_sim`, comme `p_two_sided` plus haut, vaut 0 lorsque `ii` dépasse toutes les
valeurs simulées (lisez p < 1 / (nsim + 1)).

**Reproductibilité.** Les permutations proviennent du générateur de [st_generatepoints](../functions/st_points.md)
(L'Ecuyer 1988, un flux propre à chaque graine), et non du `random()` de SuperDB. La même graine donne donc les mêmes
permutations et les mêmes valeurs p, sur tout ordinateur et avec toute version du moteur ; consignez-la avec le
résultat. R emploie un autre générateur : ses valeurs p s'écartent donc de celles-ci de l'erreur de Monte-Carlo,
environ `sqrt(p (1 - p) / nsim)`, et pas davantage. Une valeur simulée égale à la valeur observée, à l'arrondi près
(1e-12 en valeur relative), compte comme ex aequo. En effet, les mêmes valeurs sommées dans un autre ordre peuvent
différer dans leurs derniers bits, et R, qui compare les valeurs exactement, peut classer un tel ex aequo d'un côté ou
de l'autre.

**Limites.** `nsim` doit être un entier de 1 à 9 999, et `seed` un entier supérieur ou égal à 1. Les pondérations
négatives sont acceptées, comme dans spdep. `geo_moran_mc` refuse toutefois des pondérations de somme nulle ou
négative (S0 ≤ 0) ; dans `geo_lisa_perm`, une unité dont toutes les pondérations valent 0 est une île. `geo_lisa_perm`
refuse aussi des pondérations où une unité est sa propre voisine, comme spdep, puisque les tirages se font parmi les
autres unités. Des valeurs toutes égales (variance nulle) produisent une erreur, comme avec `geo_moran`.

Le temps de calcul de `geo_moran_mc` est proportionnel au produit unités × `nsim` : 0,3 s pour 999 permutations de
1 277 municipalités, et 2 s pour 9 999. Celui de `geo_lisa_perm` est proportionnel au produit unités × `nsim` × plus
grand nombre de voisins : 0,8 s et 100 Mo
pour 999 permutations, 7 s et 490 Mo pour 9 999, sur les mêmes municipalités (spdep, écrit en C, prend 2,6 s pour
9 999). `geo_lisa_perm` tire environ 7 millions de voisins par seconde, et sa mémoire croît avec `nsim` (ici, 100 Mo à
999 et 490 Mo à 9 999). Il refuse donc plus de 500 000 000 de tirages (unités × `nsim` × plus grand nombre de
voisins) et renvoie une seule erreur, plutôt que de s'exécuter pendant plus d'une minute.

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

Reprenons les neuf quartiers de [Statistique spatiale](../statistiques/intro.md), avec leurs pondérations de contiguïté
de type reine standardisées par ligne :

```mdtest-command dir=lib
super db init -q ~/lake
for t in "wid geo_weights" "id quartiers"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use quartiers ~/quartiers.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from quartiers | values {id, geometry} | geo_weights_contig 'reine', true | geo_weights_row | values {...this, wid:'reine_w'} | load geo_weights"
super db -attach ~/lake -s -c "from geo_weights | count() by wid"
```
```mdtest-output
{wid:"reine_w",count:40}
```

---

Confrontons le I de Moran à 999 permutations, avec la graine 1 : le I observé dépasse toutes les valeurs simulées.

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-perm.spq -s -c "from quartiers | values {id, v} | geo_moran_mc 'reine_w', 999, 1 | values {I:round(I * 1e4) / 1e4, rank, p_greater, mean:round(mean * 1e4) / 1e4}"
```
```mdtest-output
{I:0.3159,rank:1000.,p_greater:0.001,mean:-0.1261}
```

---

La même graine reproduit la même valeur p ; une autre graine produit un autre tirage de 999 permutations :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-perm.spq -f line -c "from quartiers | values {id, v:events * 1.0 / pop} | geo_moran_mc 'reine_w', 999, 1 | values f'seed 1: I {round(I * 1e4) / 1e4}, p {p_greater}'"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-perm.spq -f line -c "from quartiers | values {id, v:events * 1.0 / pop} | geo_moran_mc 'reine_w', 999, 1 | values f'seed 1: I {round(I * 1e4) / 1e4}, p {p_greater}'"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-perm.spq -f line -c "from quartiers | values {id, v:events * 1.0 / pop} | geo_moran_mc 'reine_w', 999, 2 | values f'seed 2: I {round(I * 1e4) / 1e4}, p {p_greater}'"
```
```mdtest-output
seed 1: I 0.0559, p 0.111
seed 1: I 0.0559, p 0.111
seed 2: I 0.0559, p 0.145
```

---

Calculons le I de Moran local de trois quartiers, avec 999 permutations conditionnelles :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-perm.spq -s -c "from quartiers | values {id, v} | geo_lisa_perm 'reine_w', 999, 1 | where id in [1, 5, 9] | values {id, ii:round(ii * 1e4) / 1e4, e_ii:round(e_ii * 1e4) / 1e4, p_sim:round(p_sim * 1e4) / 1e4, p_folded, quadrant}"
```
```mdtest-output
{id:1,ii:0.6544,e_ii:-0.1662,p_sim:0.196,p_folded:0.129,quadrant:"LL"}
{id:5,ii:-0.0026,e_ii:-0.0033,p_sim:0.958,p_folded:0.454,quadrant:"LH"}
{id:9,ii:1.0897,e_ii:-0.5802,p_sim:0.046,p_folded:0.035,quadrant:"HH"}
```

Le quartier 5 a tous les autres quartiers pour voisins : sa variance analytique est nulle ([geo_lisa](geo_moran.md)).
Le test par permutation tire toutefois ses voisins avec remise : ses valeurs simulées varient donc.

---

L'opérateur vérifie ses paramètres :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-perm.spq -s -c "from quartiers | values {id, v} | geo_moran_mc 'reine_w', 10000, 1"
```
```mdtest-output
error({message:"geo_moran_mc: NSIM must be an integer between 1 and 9999",on:10000})
```

## Usages courants {#common-uses}

*Performances à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

Recourez aux tests par permutation lorsque l'approximation normale est douteuse, par exemple avec peu d'unités ou des
taux asymétriques. `p_greater` est la proportion des dispositions aléatoires qui produisent un I au moins aussi élevé
que celui observé ; avec 999 permutations, sa plus petite valeur est 0,001. La graine rend le résultat reproductible.

Considérons seize municipalités de la Beauce, représentées par des carrés de 0,1° sur une grille de 4 × 4 (numérotés à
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

`mq` contient les voisins par contiguïté de type reine (pondérations de 1), et `mq_w` les mêmes voisins, avec des
pondérations standardisées par ligne.

---

**Le regroupement des terrains contaminés est-il significatif ?** Confrontons le I de Moran à 999 dispositions
aléatoires des mêmes taux :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-perm.spq -s -c "from munis | values {id, v:1000.0 * sites / pop} | geo_moran_mc 'mq_w', 999, 1 | values {I:round(I * 1000) / 1000, rank, p_greater}"
```
```mdtest-output
{I:0.575,rank:1000.,p_greater:0.001}
```

Aucune disposition aléatoire n'atteint le I observé : les taux sont regroupés.

---

**Quelles grappes locales demeurent significatives sous permutation ?** `p_folded` donne la valeur p par permutation de
chaque I local :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-perm.spq -s -c "from munis | values {id, v:1000.0 * sites / pop} | geo_lisa_perm 'mq_w', 999, 1 | where p_folded < 0.05 | values {id, quadrant, p_folded} | sort id"
```
```mdtest-output
{id:3,quadrant:"LL",p_folded:0.011}
{id:9,quadrant:"HH",p_folded:0.026}
{id:13,quadrant:"HH",p_folded:0.011}
{id:14,quadrant:"HH",p_folded:0.013}
```

Saint-Frédéric (10), significatif à 0,044 avec le test analytique de [geo_lisa](geo_moran.md#common-uses), ne l'est
plus ici : avec peu d'unités, préférez les permutations.
