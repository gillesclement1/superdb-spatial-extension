# geo_emerging_hotspots {#geo_emerging_hotspots}

*Opérateur*

Détecte les points chauds émergents : suit, lieu par lieu, l'évolution dans le temps des points chauds et des points froids d'une valeur

## Synopsis {#synopsis}

```
geo_emerging_hotspots <wid>, <k>, <nsim>, <seed>, <threshold>
geo_emerging_hotspots_rules <wid>, <k>, <nsim>, <seed>, <threshold>, <rules>
```
```
entrée:  {id: any, t: any, v: number}     (un cube complet : chaque lieu à chaque temps)
sortie:  {id, tau, p_value, classification, series: [{t, gi_star, p_sim}]}    (une ligne par lieu, dans l'ordre des id)
```

Bibliothèque : `geo-emerging.spq` (avec `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`,
`st-extra.spq`, `geo-stats.spq`, `geo-points.spq` et `geo-perm.spq`). Équivalent R :
`sfdep::emerging_hotspot_analysis(x, .var, k, nsim, threshold)`, lui-même inspiré de l'outil Emerging Hot Spot
Analysis d'ArcGIS Pro. Équivalent PostGIS : aucun.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | `gi_star` : une cote z ; `p_sim` : une valeur p de test par permutation ; `tau` : le tau-b de Kendall, de -1 à 1 ; `p_value` : bilatérale |
| Cas limites | un cube incomplet, un id présent deux fois au même temps, moins de 3 temps ou de 3 lieux, un temps dont toutes les valeurs sont égales, un id ou un temps null, ou une valeur non numérique : une erreur ; quand n / card ≤ L (peu de lieux, beaucoup de décalages), Gi* vaut null, tout comme `tau` et `p_value` |
| Limites | `<k>` de 0 au nombre de temps - 1, `<nsim>` de 1 à 9 999, une graine à partir de 1, un seuil dans ]0 ; 1[ ; les pondérations `<wid>` ne servent qu'à désigner les voisins, leurs valeurs sont ignorées ; les tirages se font avec remise, alors que sfdep tire sans remise |
| Lire le résultat | la classe résume la série des Gi* d'un lieu ; avec un seuil bas et peu de permutations, la classe d'un lieu situé à la limite varie selon les tirages |
| Voir aussi | [geo_gi, geo_gi_star](geo_gi.md), [geo_moran_mc](geo_moran_mc.md) pour le générateur, [Points chauds et taux](../statistiques/hotspots.md) |

## Description {#description}

Pour chaque lieu et chaque temps, le Gi* spatio-temporel de Getis-Ord indique si le lieu et ses voisins, au temps
courant et aux `<k>` temps précédents, portent des valeurs élevées (chaudes) ou basses (froides) par rapport à
l'ensemble du territoire à ce temps. L'opérateur calcule ensuite la tendance de la série des Gi* de chaque lieu
(Mann-Kendall) et lui attribue une classe : `new`, `consecutive`, `intensifying`, `persistent`, `diminishing`,
`sporadic`, `oscillating` ou `historical`, suivi de `hotspot` ou de `coldspot`, ou encore `no pattern detected`.
geo_emerging_hotspots classe les lieux selon les définitions d'ArcGIS Pro. Avec `<rules>` à `"sfdep"`,
geo_emerging_hotspots_rules reproduit telles quelles les règles de sfdep, particularités comprises, pour comparer avec
R ; avec `"arcgis"`, il équivaut à geo_emerging_hotspots.

Comme sfdep, l'opérateur s'appuie sur les paires i ≠ j des pondérations `<wid>` de `geo_weights`
([geo_weights_*](geo_weights.md)), dont les valeurs sont ignorées :

- le voisinage d'un lieu comprend le lieu lui-même et ses voisins, chacun de poids 1 / card (include.self de spdep,
  puis le style « W ») ; au temps t, les mêmes lieux aux temps t, t - 1, …, t - k comptent aussi (moins nombreux aux
  premiers temps) ;
- Gi* en (i, t) = (Σ w x - L mean_t) / sqrt(s²_t (n L / card - L²) / (n - 1)), où L est le nombre de temps présents (de
  1 à k + 1), et mean_t et s²_t la moyenne et la variance (divisée par n) des n lieux au temps t. Quand n / card ≤ L
  (peu de lieux, beaucoup de décalages), cette variance n'est pas positive, et Gi* vaut null (NaN dans sfdep) ;
- `p_sim` provient de `<nsim>` permutations conditionnelles : les L card voisins sont tirés parmi toutes les autres
  observations du cube, tous lieux et tous temps confondus ; p_sim = (min(#{G ≥ G_sim}, #{G ≤ G_sim}) + 1) / (nsim +
  1) ;
- la tendance provient du test MannKendall du paquet Kendall, appliqué à la série des Gi* : `tau` (tau-b) et
  `p_value` (bilatérale, loi normale avec correction de continuité, variance corrigée pour les ex aequo) ; elle vaut
  null quand un Gi* du lieu est null ;
- la classe suit le tableau ci-dessous ; un temps est significatif quand p_sim ≤ `<threshold>`.

Les tirages proviennent du générateur de [geo_moran_mc](geo_moran_mc.md) (graine `<seed>`) : la même graine donne
les mêmes résultats. Ils se font avec remise parmi les N - 1 autres observations, alors que sfdep tire sans remise ;
avec quelques dizaines de tirages parmi des milliers d'observations, l'écart reste bien en deçà de l'erreur de
Monte-Carlo. Les temps sont ordonnés selon `t`, de tout type qui se trie (années, dates). Produisent une erreur : un
cube incomplet, un id présent deux fois au même temps, moins de 3 temps ou de 3 lieux, un temps dont toutes les
valeurs sont égales, un `<k>` hors de l'intervalle allant de 0 au nombre de temps - 1, un `<nsim>` hors de
l'intervalle de 1 à 9 999, une graine inférieure à 1 ou un seuil hors de ]0 ; 1[. Il en va de même d'un id ou d'un
temps null, ou d'une valeur non numérique.

**Les classes (ArcGIS Pro, par défaut).** H et C désignent les nombres de temps chauds et froids significatifs (Gi*
au-dessus ou au-dessous de 0, et p_sim ≤ seuil), et n le nombre de temps. La tendance est significative quand sa
valeur p ≤ seuil. Un point chaud s'intensifie quand son Gi* monte ; un point froid, quand son Gi* descend.

| Condition | Point chaud (point froid : même règle, en sens inverse) |
|---|---|
| H ≥ 90 % de n, chaud au dernier temps | `intensifying` (hausse significative), `diminishing` (baisse significative), `persistent` (aucune tendance significative ; chaud au dernier temps : notre lecture ¹) |
| H ≥ 90 % de n, pas chaud au dernier temps | `historical` ¹ |
| chaud au dernier temps, H < 90 % de n, déjà froid de façon significative | `oscillating` (avant `new` : notre lecture ²) |
| … jamais froid, le dernier temps est son seul temps chaud | `new` ² |
| … ses temps chauds forment une seule suite de 2 ou plus qui finit au dernier temps | `consecutive` |
| … sinon | `sporadic` |
| aucun de ces cas | `no pattern detected` |

Les lignes suivent l'ordre d'évaluation de l'extension. Là où deux définitions d'ArcGIS se recoupent, sa
documentation ne précise pas laquelle l'emporte ; le tableau donne alors notre lecture :

1. Le `persistent` d'ArcGIS (chaud 90 % des temps, sans tendance) ne mentionne pas le dernier temps, et son
   `historical` désigne un lieu chaud 90 % des temps, mais pas au dernier : les deux conviennent donc à un tel lieu.
   Nous retenons `historical` pour ce lieu, et `persistent` seulement quand le dernier temps est chaud.
2. Un lieu froid il y a longtemps et chaud au dernier temps seulement convient à la fois à `new` (jamais chaud
   auparavant) et à `oscillating` (chaud maintenant, froid auparavant). Nous retenons `oscillating`, qui décrit
   l'historique avec le plus de précision.

**Les règles de sfdep** (`<rules>` à `"sfdep"`) reprennent sa liste de 17 tests, dans son ordre : le premier test
vérifié l'emporte. Elles s'écartent de celles d'ArcGIS là où le code de sfdep s'écarte des définitions dont il
s'inspire :

- `intensifying hotspot` compte les temps significatifs chauds *ou froids* : sfdep classe donc comme point chaud en
  intensification un point froid qui s'affaiblit régulièrement. C'est le cas du lieu 4 des données de test. Sur
  8 temps, son Gi* vaut -2,95, puis -4,38, et remonte jusqu'à -2,56 ; il est froid de façon significative à chaque
  temps, et la hausse est significative (tau 0,64, p 0,035). sfdep le classe `intensifying hotspot`, alors que les
  règles d'ArcGIS donnent `diminishing coldspot` ;
- un point chaud 90 % du temps, mais pas au dernier temps, est `persistent` pour sfdep et `historical` pour ArcGIS ;
- un lieu chaud par intermittence, mais pas au dernier temps, est `sporadic` pour sfdep et sans motif pour ArcGIS,
  qui exige pour sporadique un dernier temps chaud ;
- sfdep compare la valeur p de la tendance avec `<` pour les points chauds en intensification, et avec `<=`
  ailleurs ; la classe s'écrit `oscilating`.

Validation : sur 51 polygones et 8 temps, le Gi* concorde avec celui de sfdep à 1e-13 près. Avec les tirages de
l'extension réécrits en R, la fonction classify_hotspot de sfdep elle-même donne la même classe pour chaque lieu
(règles `"sfdep"`), et tau concorde à 1,2e-7 près (Kendall calcule en simple précision). Le p_sim propre à sfdep
(générateur de R) reste, lui, dans l'erreur de Monte-Carlo de celui de l'extension. Nous avons aussi mesuré
l'opérateur sur les 1 281 municipalités et 10 ans (valeurs synthétiques, avec une grappe émergente autour de
Montréal), avec k 1 et 199 permutations : 4 s et 75 Mo, contre 1,6 min pour sfdep. Le Gi* concorde avec celui de
sfdep à 1,2e-11 près. Avec les règles `"sfdep"`, 91,6 % des classes sont identiques à celles de sfdep, soit autant
qu'entre deux exécutions de sfdep avec deux graines différentes (91,1 %) : avec un seuil de 0,01 et
199 permutations, la classe d'un lieu situé à la limite varie selon les tirages. Nous avons vérifié les règles
d'ArcGIS sur des séries construites à la main, une ou plusieurs par classe.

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

Prenons six années de la valeur, qui monte de 1,5 par année dans les trois quartiers du coin sud-ouest (1, 2, 4).
Nous n'appliquons aucun décalage temporel (k 0) : avec neuf quartiers et jusqu'à quatre voisins, k 1 donnerait
n / card ≤ L :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-perm.spq -I geo-emerging.spq -s -c "from quartiers | unnest t:=[2019,2020,2021,2022,2023,2024] with id, v | values {id, t, v:v + (id in [1, 2, 4] ? 1.5 * (t - 2019) : 0.0) + (id * t) % 3 * 0.2} | geo_emerging_hotspots 'reine', 0, 199, 1, 0.05 | values {id, tau:round(tau * 1000) / 1000, p_value:round(p_value * 1000) / 1000, classification}"
```
```mdtest-output
{id:1,tau:1.,p_value:0.009,classification:"oscillating hotspot"}
{id:2,tau:1.,p_value:0.009,classification:"no pattern detected"}
{id:3,tau:-1.,p_value:0.009,classification:"no pattern detected"}
{id:4,tau:1.,p_value:0.009,classification:"no pattern detected"}
{id:5,tau:null,p_value:null,classification:"no pattern detected"}
{id:6,tau:-1.,p_value:0.009,classification:"no pattern detected"}
{id:7,tau:-0.733,p_value:0.06,classification:"no pattern detected"}
{id:8,tau:-1.,p_value:0.009,classification:"no pattern detected"}
{id:9,tau:-1.,p_value:0.009,classification:"no pattern detected"}
```

Les trois quartiers en hausse finissent chauds. Le quartier 1, froid de façon significative en 2019 et en 2020, puis
chaud en 2024, devient un point chaud oscillant. Les quartiers 2 et 4, froids de façon significative les premières
années seulement, ne présentent aucun motif selon les règles d'ArcGIS ; sfdep, avec
`geo_emerging_hotspots_rules 'reine', 0, 199, 1, 0.05, 'sfdep'`, en fait des points froids sporadiques. Le quartier
5, au centre, a tous les autres quartiers pour voisins : card = n. Son Gi* n'a donc pas de variance et reste null, et
il n'a pas de tendance.

---

Examinons la série du quartier 1 :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-perm.spq -I geo-emerging.spq -s -c "from quartiers | unnest t:=[2019,2020,2021,2022,2023,2024] with id, v | values {id, t, v:v + (id in [1, 2, 4] ? 1.5 * (t - 2019) : 0.0) + (id * t) % 3 * 0.2} | geo_emerging_hotspots 'reine', 0, 199, 1, 0.05 | where id == 1 | unnest series | values {t, gi_star:round(gi_star * 1000) / 1000, p_sim}"
```
```mdtest-output
{t:2019,gi_star:-1.815,p_sim:0.005}
{t:2020,gi_star:-1.424,p_sim:0.05}
{t:2021,gi_star:-0.917,p_sim:0.26}
{t:2022,gi_star:-0.344,p_sim:0.44}
{t:2023,gi_star:0.413,p_sim:0.2}
{t:2024,gi_star:0.922,p_sim:0.04}
```

Le quartier passe de froid (-1,8, significatif) à chaud (0,9, significatif au seuil de 0,05) : tau vaut 1, signe d'une hausse régulière.

## Usages courants {#common-uses}

*Performances à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

![Carte de Montréal en hexagones de 1 km² : des points chauds consécutifs de vols de véhicules à moteur couvrent le centre et le nord de l'île, avec des points chauds persistants à Saint-Michel et à Villeray et d'autres qui s'estompent à Montréal-Nord ; l'Ouest-de-l'Île et Rivière-des-Prairies sont des points froids persistants](../../images/map-emerging-vehicle-thefts.svg)

> Données : *Actes criminels*, Service de police de la Ville de Montréal (SPVM), données ouvertes de la Ville de Montréal,
> sous licence CC BY 4.0 (<https://creativecommons.org/licenses/by/4.0/>). Consulté le 2026-12-25. Modifications : événements
> regroupés en hexagones de 1 km² et agrégés par année ; analyse des points chauds émergents. La source généralise déjà
> chaque événement à une intersection de rues. Ces données ne sont pas des statistiques officielles de la criminalité du
> SPVM. Cette carte n'est pas approuvée par la Ville de Montréal ni par le SPVM.<br>
> Fond de carte : données ouvertes de la Ville de Montréal — *Limites administratives de l'agglomération de Montréal
> (arrondissements et villes liées)* et *Limites terrestres de l'île de Montréal (archives)*, CC BY 4.0
> (<https://creativecommons.org/licenses/by/4.0/>), consulté le 2026-12-25 ; modifié pour l'affichage ; non approuvé par la
> Ville de Montréal.

Les vols de véhicules à moteur forment des points chauds plusieurs années de suite, jusqu'en 2025 (points chauds
consécutifs), dans le centre et le nord de l'île. Le point chaud est ancien et stable à Saint-Michel et à Villeray,
et il s'estompe à Montréal-Nord, tandis que l'Ouest-de-l'Île et Rivière-des-Prairies restent froids.

**Construction de la carte.** Nous comptons les vols de véhicules à moteur (catégorie *Vol de véhicule à moteur*)
de 2015 à 2025 par hexagone de 1 km² et par année
([data/spvm](https://github.com/gillesclement1/superdb-spatial-extension/tree/main/data/spvm)). Le cube contient
chaque hexagone terrestre à chaque année, avec 0 là où aucun vol n'a été signalé. Les pondérations relient chaque
hexagone à ses six voisins ; `<k>` = 1 ajoute l'année précédente ; l'analyse fait 199 permutations, au seuil de
0,05. Le script [ehs.sh](../../scripts/maps/ehs.sh) trace la carte à partir des données.

Appliquons les mêmes étapes à 20 hexagones du nord du centre, à raison d'une ligne par hexagone avec ses comptes de
2015 à 2025. Nous prenons `<k>` = 0 : avec 20 lieux, ajouter l'année précédente laisserait trop peu de lieux par
voisinage (voir la Description). L'exemple lit aussi `geo-hex.spq` :

```mdtest-input thefts.json
{"id":1,"c":-375,"r":195,"n":[9,14,21,7,21,14,27,22,20,38,18]}
{"id":2,"c":-375,"r":196,"n":[0,0,0,1,0,2,5,6,3,4,3]}
{"id":3,"c":-375,"r":197,"n":[0,0,1,2,4,3,5,10,8,5,5]}
{"id":4,"c":-375,"r":198,"n":[14,2,9,6,2,7,20,12,10,11,8]}
{"id":5,"c":-374,"r":195,"n":[10,8,17,14,16,26,30,33,35,39,35]}
{"id":6,"c":-374,"r":196,"n":[11,2,6,4,13,9,12,13,12,8,9]}
{"id":7,"c":-374,"r":197,"n":[1,4,2,1,10,6,10,10,18,7,9]}
{"id":8,"c":-374,"r":198,"n":[1,3,1,1,2,4,13,17,13,7,7]}
{"id":9,"c":-373,"r":195,"n":[3,8,7,6,4,4,14,30,12,20,21]}
{"id":10,"c":-373,"r":196,"n":[11,10,11,9,14,11,10,33,44,29,23]}
{"id":11,"c":-373,"r":197,"n":[8,2,9,11,16,11,17,28,30,16,14]}
{"id":12,"c":-373,"r":198,"n":[14,8,8,11,20,24,27,37,38,27,23]}
{"id":13,"c":-372,"r":195,"n":[1,1,0,0,1,1,0,1,1,1,0]}
{"id":14,"c":-372,"r":196,"n":[7,5,3,2,4,2,8,6,12,12,7]}
{"id":15,"c":-372,"r":197,"n":[6,7,14,12,17,21,12,33,22,13,10]}
{"id":16,"c":-372,"r":198,"n":[7,9,8,4,13,13,15,24,26,14,23]}
{"id":17,"c":-371,"r":195,"n":[2,0,0,0,1,1,2,2,5,2,9]}
{"id":18,"c":-371,"r":196,"n":[0,0,1,0,0,1,0,2,2,6,0]}
{"id":19,"c":-371,"r":197,"n":[7,9,10,10,10,10,18,48,46,29,34]}
{"id":20,"c":-371,"r":198,"n":[12,9,9,11,18,22,18,43,52,38,34]}
```

```mdtest-command dir=lib
super db -attach ~/lake create -q -orderby c thefts
super db -attach ~/lake load -q -use thefts ~/thefts.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-hex.spq -o /dev/null -c "from thefts | values {id, geometry:geo_hex_polygon(c, r, 1.0)} | geo_weights_contig 'thefts', true | load geo_weights"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-perm.spq -I geo-emerging.spq -s -c "
  from thefts | values {id, n}
  | unnest i:=[0,1,2,3,4,5,6,7,8,9,10] with id, n | values {id, t:2015 + i, v:n[i]}
  | geo_emerging_hotspots 'thefts', 0, 199, 1, 0.05
  | aggregate places:=count() by classification | sort -r places, classification"
```
```mdtest-output
{classification:"no pattern detected",places:17}
{classification:"consecutive hotspot",places:3}
```

Par rapport à ces 20 hexagones seulement, trois ressortent comme points chauds consécutifs ; par rapport à l'île
entière (la carte), la plupart le sont.

---

L'opérateur s'applique à une valeur mesurée par lieu et par période (terrains contaminés déclarés, collisions ou
incendies par année) : il indique si un point chaud est nouveau, s'il grandit, s'il est stable ou s'il s'estompe.
Lisez `classification` avec `tau`, la tendance des Gi* dans le temps (Mann-Kendall), et avec `p_value`, sa
signification statistique.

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

**Quels points chauds s'étendent ?** Construisons six années de taux à partir du taux de chaque municipalité, en
hausse chaque année dans le coin nord-ouest :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-perm.spq -I geo-emerging.spq -s -c "
  from munis | unnest t:=[2019, 2020, 2021, 2022, 2023, 2024] with id, sites, pop
  | values {id, t, v:1000.0 * sites / pop * (id in [9, 10, 13, 14] ? 0.6 + 0.15 * (t - 2019) : 1.0) + (id * t) % 3 * 0.05}
  | geo_emerging_hotspots 'mq', 0, 199, 1, 0.05
  | where classification != 'no pattern detected'
  | values {id, classification, tau:round(tau * 100) / 100}"
```
```mdtest-output
{id:1,classification:"sporadic coldspot",tau:1.}
{id:2,classification:"sporadic coldspot",tau:0.73}
{id:3,classification:"diminishing coldspot",tau:1.}
{id:9,classification:"consecutive hotspot",tau:0.87}
{id:10,classification:"consecutive hotspot",tau:-0.87}
{id:13,classification:"consecutive hotspot",tau:1.}
{id:14,classification:"consecutive hotspot",tau:-0.2}
{id:15,classification:"new hotspot",tau:-1.}
```

Les quatre municipalités du coin nord-ouest sont des points chauds consécutifs : elles restent chaudes, sans
interruption, aux dernières périodes. Saint-Elzéar (15), à côté d'elles, devient un nouveau point chaud, chaud à la
dernière période seulement. Au sud, des points froids apparaissent de temps à autre (sporadiques) ou s'estompent (en
diminution). `tau` mesure la tendance de la cote z du Gi* propre à chaque lieu : un lieu peut rester chaud pendant que
sa cote z baisse, si ses voisins montent plus vite que lui.
