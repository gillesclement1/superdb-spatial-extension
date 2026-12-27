# geo_eb_rate {#geo_eb_rate}

*Opérateur*

Taux bayésiens empiriques : les taux des petites populations ramenés vers le taux d'ensemble, ou vers le taux de leur
voisinage

## Synopsis {#synopsis}

```
geo_eb_rate <wid>
```
```
entrée:  {id: any, events: number, pop: number}
sortie:  {id, events, pop, raw, eb, eb_local}
```

Bibliothèque : `geo-stats.spq` (avec `geo-types.spq`, `geo.spq` et `geo-knn.spq`).  Équivalents dans R : `spdep::EBest(events, pop)`
(`family = "poisson"`) et `spdep::EBlocal(events, pop, nb)`.  Aucun équivalent dans PostGIS.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | `raw`, `eb`, `eb_local` : des taux, en événements par personne (multipliez par 1 000 pour des taux pour mille) |
| Cas limites | `pop` qui n'est pas supérieure à 0 ou `events` inférieur à 0 : une erreur, exclue du calcul ; aucun événement : NaN, comme dans R ; le taux local d'une île est son propre taux |
| Limites | les pondérations de `<wid>` ne donnent que le voisinage, leurs valeurs ne comptent pas ; l'option `geoda = TRUE` d'`EBlocal` n'est pas offerte |
| Lire le résultat | les estimations servent aux cartes et aux classements, pas aux totaux : leur somme ne donne plus les événements observés |
| Voir aussi | [geo_weights_*](geo_weights.md), [geo_gi, geo_gi_star](geo_gi.md), [Points chauds et taux](../statistiques/hotspots.md) |

## Description {#description}

Un village de 80 personnes qui compte un cas a un taux de 1,25 % ; une ville de 100 000 personnes qui compte 1 000 cas, un
taux de 1 % : le premier taux dit peu de chose, puisqu'un seul cas de plus ou de moins le change de moitié.  L'estimation
bayésienne empirique (Marshall, 1991) garde les taux des grandes populations et ramène ceux des petites vers un taux de
référence, d'autant plus qu'ils sont peu fiables.

```
raw = events / pop
global:  b = Σ events / Σ pop     s² = Σ pop (raw - b)² / Σ pop     a = max(0, s² - b / mean(pop))
         eb = b + a (raw - b) / (a + b / pop)
local:   les mêmes, avec b, s² et mean(pop) pris sur l'unité et ses voisins dans <wid> (les pondérations ne
         comptent pas ; l'unité est ajoutée) : m_i = Σ events / Σ pop, C_i = Σ_j pop_j (raw_j - m_j)²,
         a_i = max(0, C_i / Σ pop - m_i / mean(pop)),  eb_local = m_i + (raw - m_i) a_i / (a_i + m_i / pop)
```

`C_i` prend chaque membre `j` du voisinage avec son propre `m_j`, comme le fait `EBlocal` (son option `geoda =
TRUE`, qui utilise `m_i`, n'est pas offerte).  `pop` doit être supérieure à 0 et `events` au moins égal à 0 : les autres
lignes sont des erreurs, exclues du calcul.  Quand `a` et `b` valent tous deux 0 (aucun événement), l'estimation vaut 0 / 0 :
NaN, comme dans R.  Le taux local d'une île est son propre taux.

Les estimations sont des taux (multipliez par 1 000 pour des taux pour mille) ; elles servent aux cartes et aux classements,
pas aux totaux : leur somme ne donne plus les événements observés.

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

Les taux des neuf quartiers (événements pour mille) :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "from quartiers | values {id, events, pop} | geo_eb_rate 'reine' | values {id, events, pop, raw:round(raw * 1e5) / 1e2, eb:round(eb * 1e5) / 1e2, eb_local:round(eb_local * 1e5) / 1e2}"
```
```mdtest-output
{id:1,events:2,pop:400,raw:5.,eb:6.75,eb_local:5.37}
{id:2,events:0,pop:150,raw:0.,eb:6.75,eb_local:5.94}
{id:3,events:5,pop:900,raw:5.56,eb:6.75,eb_local:6.4}
{id:4,events:1,pop:300,raw:3.33,eb:6.75,eb_local:6.01}
{id:5,events:8,pop:1200,raw:6.67,eb:6.75,eb_local:6.75}
{id:6,events:3,pop:250,raw:12.,eb:6.75,eb_local:7.23}
{id:7,events:0,pop:80,raw:0.,eb:6.75,eb_local:6.58}
{id:8,events:6,pop:700,raw:8.57,eb:6.75,eb_local:7.44}
{id:9,events:12,pop:1500,raw:8.,eb:6.75,eb_local:7.95}
```

Le quartier 7 (80 personnes, aucun événement) a un taux brut de 0, et le quartier 6 (250 personnes, 3 événements), un taux
de 12 pour mille.  Ici, l'estimation globale est le taux d'ensemble pour chaque quartier (37 événements pour 5 480 personnes,
6,75 pour mille) : `a` vaut 0, car les taux ne diffèrent pas plus que le seul hasard ne les ferait différer avec des
populations aussi petites.  Les estimations locales gardent un gradient, de 5,4 au sud-ouest à 8 au nord-est : chaque
voisinage a son propre taux de référence.

## Usages courants {#common-uses}

*La vitesse à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

![Deux cartes des 117 municipalités de l'Estrie, terrains contaminés pour 1 000 habitants. En haut, le taux brut : beaucoup de petits villages à 0 et quelques-uns à plus de 6 pour 1 000. En bas, le taux bayésien empirique : les villages sans terrain montent vers le taux régional de 1,3, les petits villages qui en ont un descendent vers lui, et Lac-Mégantic garde le taux le plus élevé](../../images/maps/eb-contaminated-sites-estrie.svg)

<small>Terrains : *Répertoire des terrains contaminés (GTC)*, ministère de l'Environnement, de la Lutte contre les changements climatiques, de la Protection de la biodiversité, de la Faune et des Parcs (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25. Modifications : emplacements des terrains comptés par municipalité ; taux calculés. Le répertoire compile les cas portés à l'attention du Ministère et n'est pas un inventaire exhaustif.</small><br>
<small>Population : *Répertoire des municipalités du Québec*, ministère des Affaires municipales et de l'Habitation (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25. Modifications : la population de chaque municipalité seulement.</small><br>
<small>Limites : Découpages administratifs (SDA), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25.</small><br>
<small>Hydrographie : Géobase du réseau hydrographique du Québec (GRHQ), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25. Cette carte n'est pas approuvée par le gouvernement du Québec.</small>

L'Estrie compte 672 terrains contaminés pour 527 765 habitants, soit 1,3 pour 1 000.  Quarante de ses 117 municipalités
n'ont aucun terrain, et le taux brut le plus élevé, 22 pour 1 000, est celui d'un village de 45 habitants qui n'a qu'un seul
terrain : la carte brute montre surtout le bruit des petites populations.  Le taux bayésien empirique hausse les villages
sans terrain vers le taux régional, abaisse ce village à 2,4, et laisse les villes presque comme elles étaient :
Lac-Mégantic (5 970 habitants, 72 terrains) garde le taux le plus élevé, 10,8 pour 1 000, et Granby et Sherbrooke ne
bougent pas.

**Comment la carte est faite.**  Seules les coordonnées du répertoire sont lues, puis comptées par municipalité
(`st_contains` sur les municipalités du SDA) ; avec la population du Répertoire des municipalités, les comptes sont dans
[data/gtc/estrie-municipalities.jsonl](https://github.com/gillesclement1/superdb-spatial-extension/tree/main/data/gtc)
(`code`, `pop`, `sites`, une ligne par municipalité, jointe aux limites de `data/sda/estrie.jsonl` par `code`).
Les pondérations sont les municipalités qui se touchent ([geo_weights_contig](geo_weights.md), contiguïté de type reine), et
les deux panneaux utilisent les mêmes classes.  Le script [eb-sites.sh](../../scripts/maps/eb-sites.sh) trace la carte à
partir des données, en SuperSQL seulement (`sh doc/book-spatial/src/scripts/maps/eb-sites.sh data map.svg` à la racine du
dépôt) ; [fetch-stats.sh](../../scripts/maps/fetch-stats.sh) télécharge les sources et reconstruit les données.

Les mêmes étapes sur les 17 municipalités de la MRC de Memphrémagog (codes qui commencent par 45) :

```mdtest-command dir=lib
super db init -q ~/lake3
for t in "wid geo_weights" "id memph"; do super db -attach ~/lake3 create -q -orderby $t; done
super -c "from '../../../../data/gtc/estrie-municipalities.jsonl' | where code[0:2] == '45'
  | join (from '../../../../data/sda/estrie.jsonl') as {e, g} on e.code == g.code
  | values {id:e.code, name:g.name, pop:e.pop, sites:e.sites, geometry:g.geometry}" | super db -attach ~/lake3 load -q -use memph -
super db -attach ~/lake3 -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from memph | values {id, geometry} | geo_weights_contig 'memph', true | load geo_weights"
super db -attach ~/lake3 -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from memph | values {id, events:sites, pop} | geo_eb_rate 'memph'
  | join (from memph) as {r, m} on r.id == m.id
  | values {name:m.name, pop:r.pop, sites:r.events, raw:round(r.raw * 1e4) / 10, eb:round(r.eb * 1e4) / 10}
  | sort -r raw | head 3"
```
```mdtest-output
{name:"Saint-Benoît-du-Lac",pop:45,sites:1,raw:22.2,eb:1.2}
{name:"Stukely-Sud",pop:1280,sites:2,raw:1.6,eb:1.1}
{name:"Ayer's Cliff",pop:1305,sites:2,raw:1.5,eb:1.1}
```

Dans la MRC (59 terrains pour 60 092 habitants, 1 pour 1 000), le village de 45 habitants passe de 22,2 à 1,2 pour
1 000 : un seul terrain ne dit presque rien d'une population aussi petite.

---

Utilisez le taux bayésien empirique pour classer ou cartographier les taux de petites municipalités : un village de
600 habitants qui a un seul terrain contaminé a un taux brut qui dit peu de chose.  Lisez `eb` comme le taux ramené vers le
taux régional, d'autant plus que la population est petite ; `eb_local` le ramène plutôt vers le taux des voisins.

Seize municipalités de la Beauce, dessinées en carrés de 0,1° dans une grille de 4 × 4 (numérotés à partir du sud-ouest),
avec une population et un nombre de terrains contaminés fictifs.  Le taux de terrains pour 1 000 habitants est élevé dans le
coin nord-ouest (Sainte-Marie, Vallée-Jonction, Saint-Joseph-de-Beauce, Saint-Frédéric) :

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

**Classer les taux de terrains contaminés sans le bruit des petites populations.**  Taux bruts et lissés, pour 1 000 habitants :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from munis | values {id, events:sites, pop} | geo_eb_rate 'mq'
  | join (from munis) as {r, m} on r.id == m.id
  | values {name:m.name, pop:r.pop, raw:round(r.raw * 1e5) / 100, eb:round(r.eb * 1e5) / 100}
  | sort -r eb | head 5"
```
```mdtest-output
{name:"Sainte-Marie",pop:13000,raw:3.77,eb:3.51}
{name:"Saint-Joseph-de-Beauce",pop:4800,raw:3.13,eb:2.72}
{name:"Vallée-Jonction",pop:1900,raw:3.16,eb:2.42}
{name:"Saint-Frédéric",pop:1000,raw:3.,eb:2.14}
{name:"Lac-Poulin",pop:600,raw:1.67,eb:1.68}
```

Sainte-Marie (13 000 habitants) garde l'essentiel de son taux ; Saint-Frédéric (1 000 habitants) perd presque le tiers du
sien, ramené vers le taux régional.  Lac-Poulin (600 habitants) obtient presque le taux régional, 1,70 pour 1 000.

---

**Lisser vers les voisins.**  Deux petites municipalités, avec leurs estimations régionale (`eb`) et locale
(`eb_local`) :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from munis | values {id, events:sites, pop} | geo_eb_rate 'mq'
  | where id in [3, 16] | values {id, pop, raw:round(raw * 1e5) / 100, eb:round(eb * 1e5) / 100, eb_local:round(eb_local * 1e5) / 100}"
```
```mdtest-output
{id:3,pop:700,raw:1.43,eb:1.61,eb_local:0.92}
{id:16,pop:600,raw:1.67,eb:1.68,eb_local:1.43}
```

Les deux sont entourées de taux faibles : l'estimation locale les ramène plus bas que l'estimation régionale.
