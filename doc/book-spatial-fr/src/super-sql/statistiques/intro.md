# Statistique spatiale {#spatial-statistics}

Les valeurs élevées sont-elles voisines des valeurs élevées? Où sont les points chauds? Quelles petites villes ont un
taux qui ne paraît extrême que parce qu'elles sont petites? Où est le centre d'un ensemble de lieux, et quelle est
sa dispersion? En R, `spdep`, `spatstat` et `aspace` répondent à ces questions ; PostGIS n'a aucune fonction pour
elles. L'extension donne les mêmes nombres que R, calculés en SuperSQL sur les lignes d'une base de données.

| Catégorie | À quoi elle répond | R |
|---|---|---|
| [Pondérations spatiales](weights.md) | Quelles unités sont voisines, et avec quel poids : la matrice que lit chaque statistique d'autocorrélation et de points chauds. | `spdep` |
| [Autocorrélation spatiale](autocorrelation.md) | Les valeurs semblables sont-elles voisines, sur toute la carte et autour de chaque unité? | `spdep` |
| [Points chauds et taux](hotspots.md) | Où les valeurs se concentrent, comment cela change dans le temps, et quels taux ne paraissent extrêmes que parce que la population est petite. | `spdep`, `sfdep` |
| [Semis de points](points.md) | Où se trouve un ensemble de points, sa dispersion, où il est dense, et si ses points se regroupent plus que le hasard ne les placerait. | `aspace`, `spatstat` |
| [Interpolation](interpolation.md) | Une valeur en tout lieu, tirée de mesures prises aux points qui l'entourent. | `gstat`, `fields` |
| [Modèles géographiquement pondérés](gw.md) | Des moyennes, des corrélations et des régressions dont les valeurs varient d'un lieu à l'autre. | `GWmodel` |
| [Lois de probabilité et outils](outils.md) | Les valeurs p des tests, et des points pour faire des tests. | `stats` |

> [!NOTE]
> **Sous `super db` seulement.** Les voisins d'une couche sont préparés une fois, sous forme de table, et chaque
> statistique les lit. Les opérateurs qui prennent un jeu de pondérations (geo_spatial_lag, geo_moran, geo_lisa, geo_moran_mc, geo_lisa_perm, geo_geary, geo_joincount, geo_lee, geo_gi, geo_gi_star, geo_eb_rate, geo_emerging_hotspots), [geo_weights_knn et geo_weights_dist](../operators/geo_weights.md) et [geo_kde](../operators/geo_kde.md) lisent des tables de la base de données (geo_weights, geo_knn_points, geo_knn_counts) : ils s'exécutent sous
> `super db`, et sous `super -c` la requête s'arrête sur une erreur (voir
> [Requêtes sur des fichiers, requêtes sur une base de données](../queries.md#queries-on-files-queries-on-a-database)).

> [!IMPORTANT]
> **Hypothèse clé : ce que dit une statistique.** Une petite valeur p dit qu'un motif est peu probable sous l'effet
> du hasard, et non qu'il est grand ou qu'il compte : lisez la statistique elle-même (le I de Moran, une cote z, une
> pente locale) pour en connaître l'ampleur. Une valeur p qui n'est pas petite ne montre pas l'absence d'effet,
> seulement que les données ne permettent pas de trancher. Avec un test par zone, certaines zones ressortent
> significatives par le seul hasard. Et une carte des lieux où quelque chose se concentre dit où, et non pourquoi.

## Les mêmes nombres que R {#the-same-numbers-as-r}

Les formules et les conventions sont celles de spdep, de spatstat et d'aspace, option pour option (les valeurs par
défaut de R, sauf mention contraire sur une page), et `validation/geostat/validate.sh` compare chaque nombre à celui de
R sur des données d'essai : voisins identiques, statistiques à 1e-12 près en valeur relative, ou mieux. Les valeurs p
sont analytiques (l'approximation normale) et bilatérales, sauf celles des tests par permutation :
`validation/geostat/validate2.sh` les vérifie sur les permutations de l'extension elle-même (R leur applique la
statistique de spdep : les mêmes nombres) et par rapport à celles de R (à l'erreur de Monte-Carlo près).
`validation/geostat/validate3.sh` vérifie le krigeage et les validations croisées par rapport à gstat, et le risque
relatif par rapport à spatstat. La page de chaque opérateur nomme l'appel R qu'elle reproduit.

## Exemple : autocorrélation de neuf quartiers {#example-autocorrelation-of-nine-districts}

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

Neuf quartiers carrés en grille de 3 × 3, numérotés à partir du sud-ouest ; `v` est une valeur par quartier, plus
élevée vers le nord-est :

```
7: 4   8: 8   9: 12
4: 3   5: 5   6: 8
1: 2   2: 3   3: 4
```

Créez une base de données avec la table des pondérations, chargez les quartiers et construisez leurs voisins
(contiguïté de type reine : un coin commun suffit), puis les mêmes pondérations standardisées par ligne (chaque ligne
a une somme de 1, le style `"W"` de R) :

```mdtest-command dir=lib
super db init -q ~/lake
super db -attach ~/lake create -q -orderby wid geo_weights
super db -attach ~/lake create -q -orderby id quartiers
super db -attach ~/lake load -q -use quartiers ~/quartiers.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from quartiers | values {id, geometry} | geo_weights_contig 'reine', true | load geo_weights"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from geo_weights | where wid == 'reine' | geo_weights_row | values {...this, wid:'reine_w'} | load geo_weights"
super db -attach ~/lake -s -c "from geo_weights | where wid == 'reine' and i == 5 | values j"
```
```mdtest-output
1
2
3
4
6
7
8
9
```

Le quartier du centre a les huit autres pour voisins.

---

Le I de Moran sur la grille :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "from quartiers | values {id, v} | geo_moran 'reine_w' | values {n, I:round(I * 1000) / 1000, z:round(z_rand * 100) / 100, p:round(p_rand * 1000) / 1000}"
```
```mdtest-output
{n:9,I:0.316,z:3.14,p:0.002}
```

I est positif, bien au-dessus de son espérance en l'absence d'autocorrélation (-1 / (n - 1) = -0,125) : les valeurs
semblables sont voisines. R donne le même résultat avec `moran.test(v, nb2listw(poly2nb(sf, queen = TRUE)), alternative =
"two.sided")`. Avec neuf unités, l'approximation normale est grossière ; c'est la méthode de l'exemple, pas une
recommandation.

---

La statistique locale dit où : chaque quartier par rapport à ses voisins, avec son quadrant (sa valeur et la moyenne
de ses voisins, chacune élevée ou basse par rapport aux moyennes) :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "from quartiers | values {id, v} | geo_lisa 'reine_w' | values {id, ii:round(ii * 100) / 100, p:round(p * 1000) / 1000, quadrant}"
```
```mdtest-output
{id:1,ii:0.65,p:0.128,quadrant:"LL"}
{id:2,ii:0.27,p:0.138,quadrant:"LL"}
{id:3,ii:0.02,p:0.852,quadrant:"LL"}
{id:4,ii:0.27,p:0.138,quadrant:"LL"}
{id:5,ii:-0.,p:null,quadrant:"LH"}
{id:6,ii:0.26,p:0.16,quadrant:"HH"}
{id:7,ii:0.02,p:0.852,quadrant:"LL"}
{id:8,ii:0.26,p:0.16,quadrant:"HH"}
{id:9,ii:1.09,p:0.022,quadrant:"HH"}
```

Le quartier 9 est une valeur élevée parmi des valeurs élevées (HH), le quartier 1 une valeur basse parmi des valeurs
basses (LL). Les valeurs p ne sont pas corrigées pour les nombreux tests faits à la fois : lisez-les comme un
classement, et non comme neuf tests indépendants.

---

Les points chauds selon le G*i de Getis et Ord, sur les pondérations binaires (le quartier lui-même compte, avec un
poids de 1) :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "from quartiers | values {id, v} | geo_gi_star 'reine' | values {id, z:round(z * 100) / 100}"
```
```mdtest-output
{id:1,z:-1.81}
{id:2,z:-1.67}
{id:3,z:-0.37}
{id:4,z:-1.67}
{id:5,z:null}
{id:6,z:1.6}
{id:7,z:-0.37}
{id:8,z:1.6}
{id:9,z:2.32}
```

Un z positif marque une concentration de valeurs élevées autour du quartier (un point chaud), un z négatif une
concentration de valeurs basses.

## Exemple : points {#example-points}

[geo_mean_center](../operators/geo_centrography.md), [geo_std_ellipse](../operators/geo_centrography.md),
[geo_kde](../operators/geo_kde.md) et [geo_clark_evans](../operators/geo_clark_evans.md) décrivent un ensemble de
points : où il se trouve, sa dispersion et dans quelle direction, où il est dense, et si les points sont plus proches
les uns des autres que le hasard ne les placerait. Leurs pages donnent chacune un exemple.
