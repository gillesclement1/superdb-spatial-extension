# geo_lee {#geo_lee}

*Opérateur*

Le L de Lee : l'association spatiale bivariée, deux valeurs varient-elles ensemble d'un voisinage à l'autre

## Synopsis {#synopsis}

```
geo_lee <wid>
```
```
entrée:  {id: any, x: number, y: number}
sortie:  {n, L, EL, VL, z, p_greater, p}       (une ligne)
```

Bibliothèque : `geo-autocorr.spq` (avec `geo-types.spq`, `geo.spq`, `geo-knn.spq` et `geo-stats.spq`).  Équivalent dans R :
`spdep::lee.test(x, y, listw, zero.policy = TRUE)`.  Aucun équivalent dans PostGIS.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | `L`, `EL` : sans unité ; `z` : une cote z ; `p_greater` : unilatérale, `p` : bilatérale |
| Cas limites | les unités sans voisin comptent dans `n`, avec un décalage de 0 ; moins de 4 unités, x ou y constant, ou aucune unité avec un voisin : une erreur ; un x ou un y null, NaN ou non numérique : écarté, rendu comme une erreur |
| Lire le résultat | `L` est élevé quand les voisinages où x est élevé sont ceux où y est élevé ; avec x = y, il mesure l'autocorrélation d'une seule valeur |
| Voir aussi | [geo_moran, geo_lisa](geo_moran.md), [geo_gwss](geo_gwss.md) pour une corrélation locale, [Autocorrélation spatiale](../statistiques/autocorrelation.md) |

## Description {#description}

Lee (2001) combine la corrélation de Pearson et le I de Moran : la corrélation des décalages spatiaux de x et de y,

```
L = n / Σ_i (Σ_j w_ij)² × Σ_i (Σ_j w_ij zx_j)(Σ_j w_ij zy_j) / sqrt(Σ zx² Σ zy²)
```

où `zx` et `zy` désignent les valeurs moins leur moyenne.  L est élevé quand les voisinages où x est élevé sont ceux où
y est élevé.  Avec x = y, il mesure l'autocorrélation d'une seule valeur.  `EL` et `VL` sont l'espérance et la
variance sous randomisation, tirées des `EGamma` et `VarGamma` de spdep ; spdep construit pour elles la matrice complète W'W de n × n,
l'extension calcule les mêmes quantités sous forme fermée à partir des paires.  `z = (L - EL) / sqrt(VL)`, `p_greater`
unilatérale (le choix par défaut de spdep), `p` bilatérale.

Comme dans lee.test, `n` compte toutes les unités, y compris celles sans voisin (leur décalage est 0).  Moins de 4 unités, x ou
y constant, ou aucune unité avec un voisin : c'est une erreur ; un x ou un y null, NaN ou non numérique est écarté et rendu
comme une erreur.  Sur les 1 281 municipalités du Québec : 0,02 s (R : 0,18 s), chaque nombre à 1e-13 près.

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

Les neuf quartiers, avec leurs pondérations de contiguïté de type reine :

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

Les valeurs contre le nombre d'événements, avec les pondérations standardisées par ligne :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -I geo-autocorr.spq -s -c "from quartiers | values {id, x:v, y:events} | geo_lee 'reine_w' | values {n, L:round(L * 1e4) / 1e4, EL:round(EL * 1e4) / 1e4, z:round(z * 1e3) / 1e3, p:round(p * 1e4) / 1e4}"
```
```mdtest-output
{n:9,L:0.0786,EL:0.1222,z:-0.673,p:0.5009}
```

## Usages courants {#common-uses}

*La vitesse à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

Le L de Lee demande si deux variables sont liées dans l'espace : des valeurs élevées de l'une à côté de valeurs élevées de
l'autre.  L près de `EL` : aucune association spatiale ; positif : les deux cartes vont ensemble ; négatif : elles vont en sens contraire.

Seize municipalités de la Beauce, dessinées comme des carrés de 0,1° dans une grille de 4 × 4 (numérotées à partir du sud-ouest), avec
une population et un nombre de terrains contaminés fictifs.  Le taux de terrains par 1 000 habitants est élevé dans le coin
nord-ouest (Sainte-Marie, Vallée-Jonction, Saint-Joseph-de-Beauce, Saint-Frédéric) :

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

**Les terrains contaminés vont-ils de pair avec les terrains industriels?**  Le taux de terrains contre une part fictive de terrains industriels (%) par municipalité :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -I geo-autocorr.spq -s -c "
  from munis | values {id, x:1000.0 * sites / pop, y:[4.0, 2.0, 3.0, 2.5, 5.0, 3.0, 2.0, 1.5, 9.0, 7.0, 3.5, 2.0, 12.0, 8.0, 4.0, 2.0][id - 1]}
  | geo_lee 'mq_w' | values {n, L:round(L * 1000) / 1000, EL:round(EL * 1000) / 1000, z:round(z * 100) / 100, p:round(p * 1e4) / 1e4}"
```
```mdtest-output
{n:16,L:0.374,EL:0.15,z:3.51,p:0.0005}
```

L est positif et bien au-dessus de `EL` : là où la part de terrains industriels est élevée, le taux de terrains contaminés est aussi élevé tout autour.  Contrairement à une simple corrélation, L tient compte aussi des voisins.
