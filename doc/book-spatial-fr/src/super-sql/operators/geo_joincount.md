# geo_joincount {#geo_joincount}

*Opérateur*

Calcule le comptage des jointures (*join count*) afin de déterminer si les unités d'une même catégorie sont contiguës
plus souvent que sous l'hypothèse d'une répartition aléatoire

## Synopsis {#synopsis}

```
geo_joincount <wid>
```
```
entrée:  {id: any, v: string | number | bool}
sortie:  {v, n_v, jc, E, V, z, p_greater, p}       (une ligne par catégorie)
```

Bibliothèque : `geo-autocorr.spq` (avec `geo-types.spq`, `geo.spq`, `geo-knn.spq` et `geo-stats.spq`). Équivalent R :
`spdep::joincount.test(factor(v), listw, zero.policy = TRUE)` (échantillonnage non libre, *nonfree sampling*).
PostGIS n'offre aucun équivalent.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | `jc`, `E` : une somme de poids, soit le nombre de frontières communes avec des pondérations binaires ; `z` : une cote z ; `p_greater` : valeur p unilatérale, vers le regroupement ; `p` : valeur p bilatérale |
| Cas limites | catégorie d'une seule unité : `jc` 0 ; NaN, null et enregistrements : erreurs ; `"a"` et `"A"` forment deux catégories, tout comme `1` et `1.0` |
| Limites | pour les comptages classiques, employez des pondérations binaires (`geo_weights_contig`) ; des pondérations standardisées donnent un comptage pondéré |
| Lire le résultat | une `z` positive et une `p_greater` petite : les unités de cette catégorie sont contiguës plus souvent que si les catégories étaient réparties au hasard, à effectifs égaux |
| Voir aussi | [geo_weights_*](geo_weights.md), [geo_moran, geo_lisa](geo_moran.md) pour une valeur numérique, [Autocorrélation spatiale](../statistiques/autocorrelation.md) |

## Description {#description}

Soit une variable catégorielle : une affectation du sol, le parti arrivé en tête, une valeur au-dessus ou au-dessous
d'un seuil. Le comptage des jointures d'une catégorie est la demi-somme des poids entre les paires d'unités qui
appartiennent toutes deux à cette catégorie : `jc = ½ Σ w_ij 1(v_i = v_j = k)`. Avec des pondérations binaires, il donne
le nombre de frontières communes. Son espérance `E` et sa variance `V` sont celles de catégories placées au hasard avec
les mêmes effectifs (échantillonnage non libre, sans remise), calculées selon les formules de spdep. On a
`z = (jc - E) / sqrt(V)` ; `p_greater` est la valeur p unilatérale vers le regroupement (le choix par défaut de spdep),
et `p`, la valeur p bilatérale.

`n_v` compte les unités de la catégorie parmi toutes les lignes. Comme dans spdep, le n des formules ne compte que les
unités qui ont au moins un voisin (`adjust.n`), et une catégorie d'une seule unité a un `jc` de 0. L'opérateur compare
les catégories comme des valeurs : `"a"` et `"A"` diffèrent, tout comme `1` et `1.0` (leurs types diffèrent). NaN,
null et les enregistrements produisent des erreurs. Pour les comptages classiques, employez des pondérations binaires
(`geo_weights_contig`) ; des pondérations standardisées donnent un comptage pondéré. Sur les 1 281 municipalités du
Québec réparties en trois classes, le calcul prend 0,02 s et donne les mêmes nombres que R.

Pour résumer sur plusieurs lignes une catégorie booléenne (au-dessus ou au-dessous d'un seuil, par exemple),
employez les agrégats `or()` et `and()`. Ils renvoient `true` si au moins une valeur (ou chacune) est vraie. En
revanche, `max()` et `min()` renvoient `null` sur des booléens, comme dans la version Go de SuperDB, où ils
n'acceptent que des nombres et des chaînes. PostgreSQL les rejette sur des booléens ; ses équivalents sont
`bool_or` et `bool_and`.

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

Prenons neuf quartiers et leurs pondérations de type reine :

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

Répartissons les valeurs en trois classes, basse (jusqu'à 3), moyenne et haute (8 et plus), puis testons-les sur les
pondérations binaires :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -I geo-autocorr.spq -s -c "from quartiers | values {id, v:v >= 8.0 ? 'high' : v > 3.0 ? 'middle' : 'low'} | geo_joincount 'reine' | values {v, n_v, jc, E:round(E * 1e4) / 1e4, z:round(z * 1e3) / 1e3, p_greater:round(p_greater * 1e4) / 1e4}"
```
```mdtest-output
{v:"high",n_v:3,jc:3.,E:1.6667,z:1.497,p_greater:0.0672}
{v:"low",n_v:3,jc:3.,E:1.6667,z:1.497,p_greater:0.0672}
{v:"middle",n_v:3,jc:2.,E:1.6667,z:0.374,p_greater:0.3541}
```

## Usages courants {#common-uses}

*Performances à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

![Carte de Québec et de Lévis par aire de diffusion, colorée selon le quintile national de défavorisation matérielle, 2021 : le quintile le plus défavorisé se regroupe dans Saint-Roch, Saint-Sauveur, Limoilou et Vanier ; ses 65 aires partagent 34 frontières, là où le hasard en donnerait 9,6](../../images/maps/deprivation-joincount-quebec.svg)

<small>Institut national de santé publique du Québec (INSPQ). Indice de défavorisation matérielle et sociale compilé par le Bureau d'information et d'études en santé des populations (BIESP) à partir des données du Recensement canadien de 2021. Tiré de Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Dérivé de données de Statistique Canada ; ni l'INSPQ ni Statistique Canada n'approuvent ce produit. Consulté le 2026-12-25. Modifié : quintiles nationaux seulement ; limites simplifiées (30 m).</small><br>
<small>Adapté de Statistique Canada, Fichiers des limites du Recensement de 2021 (92-160-X), date de référence 2021. Cela ne constitue pas une approbation de ce produit par Statistique Canada. Contient de l'information visée par la Licence du gouvernement ouvert – Canada (https://ouvert.canada.ca/fr/licence-du-gouvernement-ouvert-canada).</small>

Les quartiers les plus défavorisés de la région métropolitaine de recensement de Québec sont-ils contigus plus souvent
que sous une répartition aléatoire ? Les 65 aires de diffusion du quintile le plus défavorisé sur le plan matériel
(version nationale de l'indice) partagent 34 frontières, alors qu'on en attendrait 9,6 si les quintiles étaient placés
au hasard : z = 7,9. Elles forment quelques ensembles contigus dans la Basse-Ville et dans Vanier, au lieu d'être
dispersées dans la ville. La dimension sociale présente un regroupement encore plus marqué (303 aires, z = 15). Pour
savoir si les deux dimensions évoluent conjointement d'un quartier à l'autre, consultez [geo_lee](geo_lee.md). Voici le
test correspondant à la carte, appliqué à l'extrait du répertoire `data/` : les 1 317 aires de la région métropolitaine,
en contiguïté de type reine, moins les 69 aires sans données, écartées du test :

```mdtest-command dir=lib
super -o ~/da.bsup -c "values {id:fid, mat, soc, geometry}" ../../../../data/inspq/quebec-cma.jsonl
super db init -q ~/dlake
for t in "wid geo_weights" "id da"; do super db -attach ~/dlake create -q -orderby $t; done
super db -attach ~/dlake load -q -use da ~/da.bsup
super db -attach ~/dlake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from da | values {id, geometry} | geo_weights_contig 'q', true | load geo_weights"
super db -attach ~/dlake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -I geo-autocorr.spq -s -c "
  from da | where mat > 0 | values {id, v:mat == 5 ? 'Q5' : 'other'} | geo_joincount 'q'
  | values {dim:'material', v, n_v, jc, E:round(E * 10) / 10, z:round(z * 100) / 100}"
super db -attach ~/dlake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -I geo-autocorr.spq -s -c "
  from da | where soc > 0 | values {id, v:soc == 5 ? 'Q5' : 'other'} | geo_joincount 'q'
  | values {dim:'social', v, n_v, jc, E:round(E * 10) / 10, z:round(z * 100) / 100}"
```
```mdtest-output
{dim:"material",v:"Q5",n_v:65,jc:34.,E:9.6,z:7.95}
{dim:"material",v:"other",n_v:1183,jc:3278.,E:3217.6,z:3.46}
{dim:"social",v:"Q5",n_v:303,jc:419.,E:210.6,z:15.03}
{dim:"social",v:"other",n_v:945,jc:2295.,E:2052.7,z:8.44}
```

L'indice classe des aires, et non des personnes : une aire défavorisée compte des résidents de toutes conditions. Le
test indique où les rangs se regroupent ; il ne permet aucune conclusion sur les personnes qui y résident. Le script
[`scripts/maps/joincount-deprivation.sh`](../../scripts/maps/joincount-deprivation.sh) produit la carte à partir de
l'extrait que [`scripts/maps/fetch-patterns.sh`](../../scripts/maps/fetch-patterns.sh) écrit dans `data/` ; lancez
`sh doc/book-spatial/src/scripts/maps/joincount-deprivation.sh data map.svg` à la racine du dépôt.

Le comptage des jointures s'applique aux variables catégorielles plutôt qu'aux variables numériques : les unités d'une
catégorie sont-elles voisines entre elles plus souvent que sous une répartition aléatoire ? `jc` compte les paires de
voisins qui partagent la catégorie, et `E` en donne l'espérance. Une `z` élevée (une `p_greater` petite) signale que la
catégorie se regroupe.

Prenons seize municipalités de la Beauce, représentées par des carrés de 0,1° sur une grille de 4 × 4 (numérotés à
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

`mq` contient les voisins par contiguïté de type reine (poids 1), et `mq_w` les mêmes voisins, standardisés par
ligne.

---

**Les municipalités à taux élevé (2 ou plus pour 1 000) sont-elles contiguës ?** Testons-le sur les pondérations
binaires `mq` :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -I geo-autocorr.spq -s -c "from munis | values {id, v:1000.0 * sites / pop >= 2.0 ? 'high' : 'low'} | geo_joincount 'mq' | values {v, n_v, jc, E:round(E * 100) / 100, z:round(z * 100) / 100, p_greater:round(p_greater * 1e4) / 1e4}"
```
```mdtest-output
{v:"high",n_v:4,jc:6.,E:2.1,z:3.39,p_greater:0.0004}
{v:"low",n_v:12,jc:27.,E:23.1,z:1.46,p_greater:0.0724}
```

Les quatre municipalités « high » partagent plus de frontières qu'une répartition aléatoire ne le prévoit. Le même test
convient à toute catégorie d'une carte : en zone agricole ou non, MRC dotée ou non d'une aire protégée.
