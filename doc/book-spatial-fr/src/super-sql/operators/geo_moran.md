# geo_moran, geo_lisa {#geo_moran-geo_lisa}

*Opérateurs*

Calculent le I de Moran, mesure de l'autocorrélation spatiale globale, et sa version locale (LISA), avec le quadrant de chaque unité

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

Bibliothèque : `geo-stats.spq` (avec `geo-types.spq`, `geo.spq` et `geo-knn.spq`). Les pondérations `<wid>` se
trouvent dans la table `geo_weights` ([geo_weights_*](geo_weights.md)). Équivalents R : `spdep::moran.test(x, listw,
randomisation, zero.policy = TRUE, alternative = "two.sided")` et `spdep::localmoran(x, listw, zero.policy = TRUE)`.
PostGIS n'a pas d'équivalent.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | `I`, `EI`, `ii` : sans unité ; `z_*`, `z` : cotes z ; `p_*`, `p` : valeurs p bilatérales ; `n`, `n_islands` : nombres d'unités |
| Cas limites | unités sans voisin : comptées dans `n_islands`, exclues de `n` ; dans `geo_lisa`, une île reçoit un `ii` de 0 et des `z` et `p` null ; valeurs toutes égales, ou moins de 4 unités ayant un voisin : erreur ; variance de I nulle ou négative : `z` et `p` null ; valeur null ou NaN : écartée et renvoyée comme une erreur, mais encore comptée dans les sommes de ligne de ses voisins |
| Limites | les valeurs p reposent sur l'approximation normale, peu fiable lorsque les unités sont peu nombreuses ou les valeurs asymétriques ; les valeurs locales ne sont pas corrigées pour le nombre de tests ; les pondérations s'appliquent telles qu'enregistrées |
| Lire le résultat | `I` au-dessus de `EI` : les valeurs semblables sont voisines ; au-dessous : les voisins diffèrent ; HH et LL désignent des grappes, HL et LH des valeurs aberrantes. Une petite valeur p indique que la configuration a peu de chances d'être due au hasard, et non qu'elle est forte ou importante |
| Voir aussi | [geo_moran_mc, geo_lisa_perm](geo_moran_mc.md) pour les valeurs p par permutation, [geo_geary](geo_geary.md), [Autocorrélation spatiale](../statistiques/autocorrelation.md) |

## Description {#description}

**`geo_moran`** mesure le degré de ressemblance entre les valeurs d'unités voisines. Si `z` désigne les valeurs
centrées (écarts à la moyenne) :

```
I = n / S0 × Σ w_ij z_i z_j / Σ z_i²
```

Lorsque les valeurs sont réparties aléatoirement, I reste proche de `E(I) = -1 / (n - 1)`. Il lui est supérieur lorsque
des valeurs semblables sont voisines, et inférieur lorsque les voisins diffèrent. La ligne de sortie donne la variance
de I sous deux hypothèses : la normalité (`VI_norm`) et la randomisation (`VI_rand`, qui tient compte du kurtosis des
valeurs). Chaque variance s'accompagne de sa cote z et de sa valeur p bilatérale. `S0` est la somme des pondérations,
`S1` la somme des `w_ij² + w_ij w_ji`, et `S2` la somme, sur toutes les unités, de (somme de ligne + somme de
colonne)² : ce sont les constantes employées par moran.test.

L'opérateur accepte les **pondérations négatives**, comme spdep : une pondération peut être un nombre quelconque. Un
résultat qui n'est pas un nombre fini, par exemple avec des pondérations de somme nulle, produit une erreur. Comme
spdep avec `adjust.n = TRUE`, `n` compte les unités qui ont un voisin parmi les lignes (`n_islands` compte les
autres), alors que la moyenne, `z` et le kurtosis portent sur toutes les valeurs.

L'opérateur renvoie une erreur lorsque moins de 4 unités ont un voisin, ou lorsque toutes les valeurs sont égales,
condition qu'il détecte lorsque Σz² ne dépasse pas 1e-20 Σv². Ce seuil reconnaît, par exemple, dix fois la valeur 0,1
comme constante, même si la somme des carrés de ses écarts ne vaut pas exactement 0 en binaire. Une variance de I peut
être nulle, voire négative : sous la randomisation, un fort kurtosis sur peu d'unités suffit. La cote z et la valeur p
correspondantes sont alors null, là où R donne NaN.

**`geo_lisa`** décompose I en contributions locales, une par unité. Il calcule le I de Moran local d'Anselin avec
les valeurs par défaut de spdep, soit la randomisation conditionnelle de Sokal, Oden et Thomson et `mlvar = TRUE` :

```
ii = z_i / m2 × Σ_j w_ij z_j               m2 = Σ z² / n
e_ii = -z_i² W_i / ((n - 1) m2)
var_ii = (z_i / m2)² n / (n - 2) (W_i2 - W_i² / (n - 1)) (m2 - z_i² / (n - 1))
```

`W_i` et `W_i2` sont les sommes des `w_ij` et des `w_ij²` de l'unité ; `z = (ii - e_ii) / sqrt(var_ii)`, et `p`
est bilatérale. `quadrant` correspond au `attr(, "quadr")$mean` de spdep. La première lettre indique si la valeur
dépasse la moyenne des valeurs (H) ou non (L) ; la seconde, si le décalage spatial de la valeur dépasse la moyenne
des décalages. HH et LL désignent des grappes, HL et LH des valeurs aberrantes. Une île reçoit un `ii` de 0 et des
`z` et `p` null. Il en va de même d'une unité de variance nulle, c'est-à-dire voisine de toutes les autres unités
avec des pondérations standardisées par ligne ; R lui attribue une cote z infinie.

Les valeurs p sont analytiques. Elles reposent sur l'approximation normale, peu fiable lorsque les unités sont peu
nombreuses ou les valeurs asymétriques, et ne sont pas corrigées pour le nombre de tests locaux. Pour des valeurs p
par permutation (`moran.mc`, `localmoran_perm`), employez [geo_moran_mc et geo_lisa_perm](geo_moran_mc.md).

Les pondérations s'appliquent telles qu'enregistrées. Pour obtenir la statistique usuelle, standardisez-les par
ligne (`geo_weights_row`) sur les unités analysées.

**Unités sans valeur.** Écartez-les avant de standardiser les pondérations. En effet,
`moran.test(…, na.action = na.omit)` et les autres fonctions de spdep standardisent de nouveau les lignes sur les
unités conservées, alors que cette bibliothèque utilise les pondérations telles qu'enregistrées. Filtrez donc les
unités (`where v is not null`), construisez la matrice sur elles seules ou restreignez-la à elles, puis appliquez
`geo_weights_row`. Une valeur null ou NaN transmise à la statistique est écartée et renvoyée comme une ligne d'erreur,
mais les pondérations de ses voisins la comptent encore dans leurs sommes de ligne.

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

Considérons les neuf quartiers de [Statistique spatiale](../statistiques/intro.md) et calculons leurs pondérations de
contiguïté de type reine, binaires puis standardisées :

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

Calculons le I de Moran sous la normalité et sous la randomisation :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -f line -c "from quartiers | values {id, v} | geo_moran 'reine_w' | values f'I {round(I * 1e4) / 1e4} E(I) {round(EI * 1e4) / 1e4}: z {round(z_norm * 1e3) / 1e3} (normality), {round(z_rand * 1e3) / 1e3} (randomisation); p {round(p_rand * 1e5) / 1e5}'"
```
```mdtest-output
I 0.3159 E(I) -0.125: z 3.053 (normality), 3.143 (randomisation); p 0.00167
```

---

Affichons les statistiques locales de trois quartiers :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "from quartiers | values {id, v} | geo_lisa 'reine_w' | where id in [1, 5, 9] | values {id, v, ii:round(ii * 1e4) / 1e4, z:round(z * 1e3) / 1e3, quadrant}"
```
```mdtest-output
{id:1,v:2.,ii:0.6544,z:1.521,quadrant:"LL"}
{id:5,v:5.,ii:-0.0026,z:null,quadrant:"LH"}
{id:9,v:12.,ii:1.0897,z:2.298,quadrant:"HH"}
```

Le quartier du centre (5) a tous les autres quartiers pour voisins. Son décalage spatial est donc la moyenne des
autres, sa variance est nulle et sa cote z est null.

## Usages courants {#common-uses}

*Performances à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

![Carte de six circonscriptions de la ville de Québec par section de vote, 2022 : grappes de forte participation le jour du scrutin le long du fleuve à Sillery et à Sainte-Foy, dans Montcalm et dans le nord de Charlesbourg ; grappes de faible participation dans Limoilou et Vanier et dans une partie de Sainte-Foy ; la plupart des sections ne sont pas significatives](../../images/maps/lisa-turnout-quebec.svg)

<small>Comprend des données ouvertes octroyées sous la licence d'utilisation des données ouvertes du directeur général des élections disponible à l'adresse Web dgeq.org. L'octroi de la licence n'implique aucune approbation par le directeur général des élections de l'utilisation des données ouvertes qui en est faite. Texte intégral de la licence (qui n'est pas une licence Creative Commons) : https://dgeq.org/licence.html. Consulté le 2026-12-25.</small><br>
<small>Limites : Découpages administratifs (SDA), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25.</small><br>
<small>Hydrographie : Géobase du réseau hydrographique du Québec (GRHQ), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25.</small>

Dans la ville de Québec, la participation le jour du scrutin présente une configuration spatiale marquée : sur les 777
sections de vote de six circonscriptions, le I de Moran atteint 0,31. Le I de Moran local détecte 64 sections de forte
participation entourées de sections semblables, le long du fleuve à Sillery et à Sainte-Foy, dans Montcalm et dans le
nord de Charlesbourg. Il en détecte aussi 72 de faible participation entourées de sections semblables, dans Limoilou,
dans Vanier et dans une partie de Sainte-Foy. Le calcul ne compte que les bulletins déposés le jour du scrutin. En
effet, Élections Québec publie le vote par anticipation par bureau de vote, et non par section ; ce vote abaisse le taux
des sections où beaucoup d'électeurs ont voté tôt. Le taux présenté ici, de 42 % en moyenne, n'est donc pas le taux de
participation officiel.

**Construction de la carte.** Les résultats par bureau de vote de l'élection générale du 3 octobre 2022 et les sections
de vote de 2022 proviennent d'Élections Québec. Nous n'en conservons que la circonscription, la section, les électeurs
inscrits et les bulletins valides et rejetés, jamais un candidat ni un parti
([data/dgeq](https://github.com/gillesclement1/superdb-spatial-extension/tree/main/data/dgeq)). Nous écartons les 89
sections sans bulletin ce jour-là : leurs électeurs votent à un bureau itinérant, compté ailleurs. Les limites sont
généralisées, de sorte qu'un critère de contiguïté omettrait des voisins. Les pondérations relient donc chaque section à
ses 6 plus proches voisines ([geo_weights_knn](geo_weights.md) sur les centroïdes), avec une standardisation par ligne.
Les valeurs p ne sont pas corrigées pour les 777 tests. Le script [lisa-turnout.sh](../../scripts/maps/lisa-turnout.sh)
produit la carte à partir des données, uniquement en SuperSQL
(`sh doc/book-spatial/src/scripts/maps/lisa-turnout.sh data map.svg` à la racine du dépôt) ;
[fetch-stats.sh](../../scripts/maps/fetch-stats.sh) télécharge les sources et reconstruit les données.

Appliquons les mêmes étapes à deux circonscriptions, Taschereau et Jean-Lesage (codes 730 et 736) :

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

Sur ces seules 245 sections, 20 forment des grappes de forte participation (48 % en moyenne) et 17, des grappes de
faible participation (34 %).

---

Employez `geo_moran` pour déterminer si une carte présente une configuration spatiale, et `geo_lisa` pour la localiser.
Un I positif (au-dessus de `EI`) signifie que les voisins ont des valeurs semblables : la carte forme des grappes. Un I
proche de `EI` n'indique aucune configuration particulière. Un I négatif signifie que les voisins diffèrent, comme sur
un damier. Lisez `p_rand` comme la probabilité d'obtenir un I au moins aussi éloigné de `EI` si les valeurs étaient
réparties aléatoirement.

Considérons seize municipalités de la Beauce, représentées par des carrés de 0,1° dans une grille de 4 × 4 (numérotés à
partir du sud-ouest). Leur population et leur nombre de terrains contaminés sont fictifs. Le taux de terrains pour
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

**Les terrains contaminés forment-ils des grappes ?** Calculons le I de Moran du taux de terrains pour 1 000
habitants :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from munis | values {id, v:1000.0 * sites / pop} | geo_moran 'mq_w'
  | values {n, I:round(I * 1000) / 1000, EI:round(EI * 1000) / 1000, z:round(z_rand * 100) / 100, p_below_0_001:p_rand < 0.001}"
```
```mdtest-output
{n:16,I:0.575,EI:-0.067,z:4.95,p_below_0_001:true}
```

Avec I = 0,58, bien au-dessus de `EI` = -0,067, les municipalités au taux élevé sont voisines les unes des autres.

---

**Où se situent les grappes ?** `geo_lisa` retient les municipalités dont le I local est significatif, avec leur
quadrant :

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

HH désigne un taux élevé entouré de taux élevés : c'est la grappe du nord-ouest. LL désigne un taux faible entouré de
taux faibles. HL et LH signalent des valeurs aberrantes, soit des unités qui se distinguent de leurs voisines ; aucune
n'est significative dans cet exemple. Sur 16 tests, quelques valeurs p inférieures à 0,05 peuvent être dues au hasard :
confirmez-les par les permutations de [geo_lisa_perm](geo_moran_mc.md).

---

**Cartographier les quadrants.** La requête attribue à chaque municipalité son quadrant, significatif ou non. Il
suffit ensuite de joindre le résultat aux polygones pour obtenir une carte en quatre couleurs :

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
