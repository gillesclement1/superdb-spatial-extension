# geo_moran, geo_lisa {#geo_moran-geo_lisa}

*Opérateurs*

Le I de Moran : l'autocorrélation spatiale globale, et sa version locale (LISA) avec le quadrant de chaque unité

## Synopsis {#synopsis}

```
geo_moran <wid>
geo_lisa <wid>
```
```
entrée:     {id: any, v: number}
geo_moran:  {n, n_islands, I, EI, VI_norm, VI_rand, z_norm, z_rand, p_norm, p_rand, s0, s1, s2}   (une ligne)
geo_lisa:   {id, v, ii, e_ii, var_ii, z, p, quadrant: "HH" | "LL" | "HL" | "LH"}                 (une ligne par id)
```

Bibliothèque : `geo-stats.spq` (avec `geo-types.spq`, `geo.spq` et `geo-knn.spq`) ; les pondérations `<wid>` sont dans la
table `geo_weights` ([geo_weights_*](geo_weights.md)).  Équivalents dans R : `spdep::moran.test(x, listw, randomisation,
zero.policy = TRUE, alternative = "two.sided")` et `spdep::localmoran(x, listw, zero.policy = TRUE)`.  Aucun
équivalent dans PostGIS.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | `I`, `EI`, `ii` : sans unité ; `z_*`, `z` : cotes z ; `p_*`, `p` : valeurs p bilatérales ; `n`, `n_islands` : nombres d'unités |
| Cas limites | unités sans voisin : comptées dans `n_islands`, exclues de `n` ; dans `geo_lisa`, une île donne un `ii` de 0 et des `z` et `p` null ; toutes les valeurs égales, ou moins de 4 unités avec un voisin : une erreur ; une variance de I qui n'est pas supérieure à 0 : `z` et `p` null ; une valeur null ou NaN : écartée, rendue comme une erreur, mais toujours comptée dans les sommes de ligne de ses voisins |
| Limites | les valeurs p supposent l'approximation normale, médiocre pour peu d'unités ou des valeurs asymétriques, et les valeurs locales ne sont pas corrigées pour le nombre de tests ; les pondérations servent telles qu'enregistrées |
| Lire le résultat | `I` au-dessus de `EI` : les valeurs semblables sont voisines ; au-dessous : les voisins diffèrent ; HH et LL sont des grappes, HL et LH des valeurs aberrantes.  Une petite valeur p dit que la configuration a peu de chances d'être due au hasard, pas qu'elle est forte ni qu'elle compte |
| Voir aussi | [geo_moran_mc, geo_lisa_perm](geo_moran_mc.md) pour les valeurs p par permutation, [geo_geary](geo_geary.md), [Autocorrélation spatiale](../statistiques/autocorrelation.md) |

## Description {#description}

**`geo_moran`** mesure si les valeurs des voisins se ressemblent ; avec `z` les valeurs moins leur moyenne :

```
I = n / S0 × Σ w_ij z_i z_j / Σ z_i²
```

I est proche de `E(I) = -1 / (n - 1)` quand les valeurs sont placées au hasard, au-dessus quand les valeurs semblables
sont voisines, au-dessous quand les voisins diffèrent.  La ligne donne la variance de I sous deux hypothèses, la
normalité (`VI_norm`) et la randomisation (`VI_rand`, qui utilise le kurtosis des valeurs), chacune avec sa cote z et
sa valeur p bilatérale.  `S0` est la somme des pondérations, `S1` la somme de `w_ij² + w_ij w_ji`, `S2` la somme, sur
les unités, de (somme de ligne + somme de colonne)² : les constantes de moran.test.  Les **pondérations négatives**
sont acceptées, comme dans spdep (une pondération est un nombre quelconque) ; un résultat qui n'est pas un nombre fini,
comme avec des pondérations dont la somme est 0, est une erreur.  Comme spdep avec `adjust.n = TRUE`, `n` compte les
unités qui ont un voisin parmi les lignes (`n_islands` les autres), alors que la moyenne, `z` et le kurtosis utilisent
toutes les valeurs.  Une erreur est rendue quand toutes les valeurs sont égales (Σz² au plus 1e-20 Σv² : dix fois 0,1
est constant, même si la somme des carrés de ses écarts n'est pas exactement 0 en binaire), ou quand moins de 4 unités
ont un voisin.  Quand une variance de I n'est pas supérieure à 0 (sous la randomisation, un fort kurtosis sur peu
d'unités peut la rendre négative), sa cote z et sa valeur p sont null ; R donne NaN.

**`geo_lisa`** répartit I entre les unités (le Moran local d'Anselin, avec les valeurs par défaut de spdep : la
randomisation conditionnelle de Sokal, Oden et Thomson, `mlvar = TRUE`) :

```
ii = z_i / m2 × Σ_j w_ij z_j               m2 = Σ z² / n
e_ii = -z_i² W_i / ((n - 1) m2)
var_ii = (z_i / m2)² n / (n - 2) (W_i2 - W_i² / (n - 1)) (m2 - z_i² / (n - 1))
```

avec `W_i` et `W_i2` les sommes des `w_ij` et des `w_ij²` de l'unité ; `z = (ii - e_ii) / sqrt(var_ii)` et `p`
bilatérale.  `quadrant` est le `attr(, "quadr")$mean` de spdep : la première lettre dit si la valeur est au-dessus de
la moyenne des valeurs (H) ou non (L), la seconde si le décalage spatial de la valeur est au-dessus de la moyenne des
décalages.  HH et LL sont des grappes, HL et LH des valeurs aberrantes.  Une île donne un `ii` de 0 et des `z` et `p`
null ; de même pour une unité dont la variance est 0 (une unité dont les voisins sont toutes les autres unités, avec des
pondérations standardisées par ligne), là où R donne une cote z infinie.

Les valeurs p sont analytiques : elles supposent l'approximation normale, médiocre pour peu d'unités ou des valeurs
asymétriques, et elles ne sont pas corrigées pour le nombre de tests locaux.  Les valeurs p par permutation
(`moran.mc`, `localmoran_perm`) sont données par [geo_moran_mc et geo_lisa_perm](geo_moran_mc.md).

Les pondérations servent telles qu'enregistrées : pour la statistique usuelle, standardisez-les par ligne
(`geo_weights_row`) sur les unités analysées.

**Unités sans valeur.**  Écartez-les avant de standardiser les pondérations : `moran.test(…, na.action = na.omit)` et
les autres fonctions de spdep standardisent de nouveau les lignes sur les unités gardées ; cette bibliothèque utilise
les pondérations telles qu'enregistrées.  Filtrez les unités (`where v is not null`), construisez la matrice sur elles
ou restreignez-la à elles, puis appliquez `geo_weights_row` ; une valeur null ou NaN donnée à la statistique est écartée
et rendue comme une ligne d'erreur, mais les pondérations de ses voisins la comptent toujours dans leurs sommes de
ligne.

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

Les neuf quartiers de [Statistique spatiale](../statistiques/intro.md), avec leurs pondérations de contiguïté de type
reine, binaires et standardisées :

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

Le I de Moran, sous la normalité et sous la randomisation :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -f line -c "from quartiers | values {id, v} | geo_moran 'reine_w' | values f'I {round(I * 1e4) / 1e4} E(I) {round(EI * 1e4) / 1e4}: z {round(z_norm * 1e3) / 1e3} (normality), {round(z_rand * 1e3) / 1e3} (randomisation); p {round(p_rand * 1e5) / 1e5}'"
```
```mdtest-output
I 0.3159 E(I) -0.125: z 3.053 (normality), 3.143 (randomisation); p 0.00167
```

---

Les statistiques locales de trois quartiers :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "from quartiers | values {id, v} | geo_lisa 'reine_w' | where id in [1, 5, 9] | values {id, v, ii:round(ii * 1e4) / 1e4, z:round(z * 1e3) / 1e3, quadrant}"
```
```mdtest-output
{id:1,v:2.,ii:0.6544,z:1.521,quadrant:"LL"}
{id:5,v:5.,ii:-0.0026,z:null,quadrant:"LH"}
{id:9,v:12.,ii:1.0897,z:2.298,quadrant:"HH"}
```

Le quartier du centre (5) a tous les autres quartiers pour voisins : son décalage est la moyenne des autres, et sa
variance est 0 ; sa cote z est donc null.

## Usages courants {#common-uses}

*La vitesse à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

![Carte de six circonscriptions de la ville de Québec par section de vote, 2022 : grappes de forte participation le jour du scrutin le long du fleuve à Sillery et à Sainte-Foy, dans Montcalm et dans le nord de Charlesbourg ; grappes de faible participation dans Limoilou et Vanier et dans une partie de Sainte-Foy ; la plupart des sections ne sont pas significatives](../../images/maps/lisa-turnout-quebec.svg)

<small>Comprend des données ouvertes octroyées sous la licence d'utilisation des données ouvertes du directeur général des élections disponible à l'adresse Web dgeq.org. L'octroi de la licence n'implique aucune approbation par le directeur général des élections de l'utilisation des données ouvertes qui en est faite. Texte intégral de la licence (qui n'est pas une licence Creative Commons) : https://dgeq.org/licence.html. Consulté le 2026-12-25.</small><br>
<small>Limites : Découpages administratifs (SDA), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25.</small><br>
<small>Hydrographie : Géobase du réseau hydrographique du Québec (GRHQ), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25.</small>

La participation le jour du scrutin a une configuration nette dans la ville de Québec : le I de Moran est de 0,31 sur
les 777 sections de vote de six circonscriptions.  Le Moran local trouve 64 sections de forte participation entourées
de fortes participations, le long du fleuve à Sillery et à Sainte-Foy, dans Montcalm et dans le nord de Charlesbourg,
et 72 de faible participation entourées de faibles participations, dans Limoilou et Vanier et dans une partie de
Sainte-Foy.  Seuls les bulletins déposés le jour du scrutin sont comptés : le vote par anticipation est publié par
bureau de vote, pas par section, et il abaisse le taux des sections où beaucoup d'électeurs ont voté tôt.  Le taux
présenté ici, de 42 % en moyenne, n'est pas le taux de participation officiel.

**Comment la carte est faite.**  Les résultats par bureau de vote de l'élection générale du 3 octobre 2022 et les
sections de vote de 2022 proviennent d'Élections Québec ; seuls la circonscription, la section, les électeurs inscrits
et les bulletins valides et rejetés sont gardés, jamais un candidat ni un parti
([data/dgeq](https://github.com/gillesclement1/superdb-spatial-extension/tree/main/data/dgeq)).  Les 89 sections
sans bulletin ce jour-là (leurs électeurs votent à un bureau itinérant, compté ailleurs) sont écartées.  Les limites
sont généralisées ; la contiguïté manquerait donc des voisins : les pondérations sont les 6 sections les plus proches
([geo_weights_knn](geo_weights.md) sur leurs centroïdes), standardisées par ligne.  Les valeurs p ne sont pas corrigées
pour les 777 tests.  Le script [lisa-turnout.sh](../../scripts/maps/lisa-turnout.sh) trace la carte à partir des
données, en SuperSQL seulement (`sh doc/book-spatial/src/scripts/maps/lisa-turnout.sh data map.svg` à la racine du
dépôt) ; [fetch-stats.sh](../../scripts/maps/fetch-stats.sh) télécharge les sources et reconstruit les données.

Les mêmes étapes sur deux circonscriptions, Taschereau et Jean-Lesage (codes 730 et 736) :

```mdtest-command dir=lib
super db init -q ~/lake2
for t in "key geo_knn_points" "key geo_knn_counts" "wid geo_weights" "id sv"; do super db -attach ~/lake2 create -q -orderby $t; done
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -c "from '../../../../data/dgeq/quebec-sections.jsonl'
  | where riding in [730, 736] and votes > 0
  | values {id:f'{riding}-{section}', v:1.0 * votes / electors, c:st_centroid(geometry).coordinates}" | super db -attach ~/lake2 load -q -use sv -
super db -attach ~/lake2 -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from sv | values {layer:'sv', tid:id, lon:c[0], lat:c[1]} | geo_prepare_knn"
super db -attach ~/lake2 -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from sv | values {pid:id, lon:c[0], lat:c[1]} | geo_weights_knn 'k6', 'sv', 6 | geo_weights_row | load geo_weights"
super db -attach ~/lake2 -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "from sv | values {id, v} | geo_moran 'k6' | values {n, I:round(I * 100) / 100, p_rand:p_rand < 0.001}"
super db -attach ~/lake2 -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from sv | values {id, v} | geo_lisa 'k6' | where p < 0.05
  | aggregate sections:=count(), t:=avg(v) by quadrant | values {quadrant, sections, turnout:round(t * 100)} | sort quadrant"
```
```mdtest-output
{n:245,I:0.27,p_rand:true}
{quadrant:"HH",sections:20,turnout:48.}
{quadrant:"HL",sections:3,turnout:44.}
{quadrant:"LL",sections:17,turnout:34.}
```

Sur ces 245 sections seules, 20 forment des grappes de forte participation (48 % en moyenne) et 17 des grappes de
faible participation (34 %).

---

Utilisez `geo_moran` pour savoir si une carte présente une configuration ; utilisez `geo_lisa` pour trouver où.  Un I
positif (au-dessus de `EI`) signifie que les voisins ont des valeurs semblables (des grappes) ; près de `EI`, aucune
configuration ; négatif, les voisins diffèrent (un damier).  Lisez `p_rand` comme la probabilité d'obtenir un I au moins
aussi éloigné de `EI` si les valeurs étaient placées au hasard.

Seize municipalités de la Beauce, dessinées comme des carrés de 0,1° dans une grille de 4 × 4 (numérotés à partir du
sud-ouest), avec une population et un nombre de terrains contaminés inventés.  Le taux de terrains pour 1 000 habitants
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

`mq` contient les voisins par contiguïté de type reine (pondérations de 1), `mq_w` les mêmes, standardisées par ligne.

---

**Les terrains contaminés forment-ils des grappes?**  Le I de Moran du taux de terrains pour 1 000 habitants :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from munis | values {id, v:1000.0 * sites / pop} | geo_moran 'mq_w'
  | values {n, I:round(I * 1000) / 1000, EI:round(EI * 1000) / 1000, z:round(z_rand * 100) / 100, p_below_0_001:p_rand < 0.001}"
```
```mdtest-output
{n:16,I:0.575,EI:-0.067,z:4.95,p_below_0_001:true}
```

I = 0,58 est bien au-dessus de `EI` = -0,067 : les municipalités au taux élevé sont voisines les unes des autres.

---

**Où sont les grappes?**  `geo_lisa` garde les municipalités dont le I local est significatif, avec leur quadrant :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from munis | values {id, v:1000.0 * sites / pop} | geo_lisa 'mq_w'
  | where p < 0.05
  | join (from munis) as {l, m} on l.id == m.id
  | values {name:m.name, quadrant:l.quadrant, p:round(l.p * 1000) / 1000} | sort name"
```
```mdtest-output
{name:"Saint-Frédéric",quadrant:"HH",p:0.044}
{name:"Saint-Joseph-de-Beauce",quadrant:"HH",p:0.011}
{name:"Saint-Théophile",quadrant:"LL",p:0.035}
{name:"Sainte-Marie",quadrant:"HH",p:0.}
{name:"Vallée-Jonction",quadrant:"HH",p:0.004}
```

HH : un taux élevé entouré de taux élevés, la grappe du nord-ouest.  LL : un taux faible entouré de taux faibles.  HL
et LH marquent des valeurs aberrantes, une unité différente de ses voisins ; aucune n'est significative ici.  Avec 16
tests, quelques valeurs p sous 0,05 peuvent venir du hasard : confirmez avec les permutations de
[geo_lisa_perm](geo_moran_mc.md).

---

**Cartographier les quadrants.**  Chaque municipalité avec son quadrant, significatif ou non, prête à joindre aux
polygones pour une carte en quatre couleurs :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from munis | values {id, v:1000.0 * sites / pop} | geo_lisa 'mq_w'
  | aggregate ids:=collect(id) by quadrant | sort quadrant"
```
```mdtest-output
{quadrant:"HH",ids:[9,10,13,14]}
{quadrant:"LH",ids:[5,11,15]}
{quadrant:"LL",ids:[1,2,3,4,6,7,8,12,16]}
```
