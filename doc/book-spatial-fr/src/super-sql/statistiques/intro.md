# Statistique spatiale {#spatial-statistics}

Les valeurs élevées côtoient-elles d'autres valeurs élevées ? Où se trouvent les points chauds ? Quelles petites villes
affichent un taux qui ne paraît extrême qu'en raison de leur taille ? Où se situe le centre d'un ensemble de lieux, et
quelle est sa dispersion ? En R, `spdep`, `spatstat` et `aspace` répondent à ces questions, alors que PostGIS n'offre
aucune fonction pour les traiter. L'extension produit les mêmes résultats numériques que R, calculés en SuperSQL sur les
lignes d'une base de données.

| Catégorie | Questions traitées | R |
|---|---|---|
| [Pondérations spatiales](weights.md) | Quelles unités sont voisines, et avec quel poids : la matrice que lit chaque statistique d'autocorrélation et de points chauds. | `spdep` |
| [Autocorrélation spatiale](autocorrelation.md) | Les valeurs semblables sont-elles voisines, sur toute la carte et autour de chaque unité ? | `spdep` |
| [Points chauds et taux](hotspots.md) | Où les valeurs se concentrent, comment cette concentration évolue dans le temps, et quels taux ne paraissent extrêmes qu'en raison de la faiblesse des effectifs. | `spdep`, `sfdep` |
| [Semis de points](points.md) | Où se trouve un ensemble de points, quelle est sa dispersion, où il est dense, et si ses points sont plus regroupés que ne l'expliquerait le seul hasard. | `aspace`, `spatstat` |
| [Interpolation](interpolation.md) | Une valeur estimée en tout lieu, à partir de mesures prises aux points environnants. | `gstat`, `fields` |
| [Modèles géographiquement pondérés](gw.md) | Des moyennes, des corrélations et des régressions dont les valeurs varient d'un lieu à l'autre. | `GWmodel` |
| [Lois de probabilité et outils](outils.md) | Le calcul des valeurs p des tests, et la génération de points pour les réaliser. | `stats` |

> [!NOTE]
> **Sous `super db` seulement.** Les voisins d'une couche sont préparés une seule fois, sous forme de table,
> puis lus par chaque statistique. Les opérateurs qui reçoivent un jeu de pondérations (geo_spatial_lag, geo_moran,
> geo_lisa, geo_moran_mc, geo_lisa_perm, geo_geary, geo_joincount, geo_lee, geo_gi, geo_gi_star, geo_eb_rate,
> geo_emerging_hotspots), [geo_weights_knn et geo_weights_dist](../operators/geo_weights.md) et
> [geo_kde](../operators/geo_kde.md) lisent des tables de la base de données (geo_weights, geo_knn_points,
> geo_knn_counts). Ils s'exécutent donc sous `super db` ; sous `super -c`, la requête s'interrompt sur une erreur (voir
> [Requêtes sur des fichiers, requêtes sur une base de données](../queries.md#queries-on-files-queries-on-a-database)).

> [!IMPORTANT]
> **Hypothèse clé : ce qu'indique une statistique.** Une petite valeur p indique qu'un motif est peu probable sous
> l'effet du seul hasard ; elle ne renseigne ni sur l'ampleur du motif, ni sur son importance. Pour mesurer cette
> ampleur, lisez la statistique elle-même (le I de Moran, une cote z, une pente locale). Une valeur p élevée ne démontre
> pas l'absence d'effet : elle signale seulement que les données ne permettent pas de trancher. Lorsqu'un test est
> effectué par zone, certaines zones apparaissent significatives sous l'effet du seul hasard. Enfin, une carte des
> concentrations indique où elles se situent, sans en expliquer la cause.

## Les mêmes nombres que R {#the-same-numbers-as-r}

L'extension reprend les formules et les conventions de spdep, de spatstat et d'aspace, option pour option (avec les
valeurs par défaut de R, sauf mention contraire sur une page). Le script `validation/geostat/validate.sh` compare
chaque résultat à celui de R sur des données d'essai : les voisins sont identiques, et les statistiques concordent à
1e-12 près en valeur relative, ou mieux. Les valeurs p sont analytiques (approximation normale) et bilatérales, sauf
celles des tests par permutation. `validation/geostat/validate2.sh` vérifie ces dernières de deux façons : sur les
permutations de l'extension elle-même, auxquelles R applique la statistique de spdep pour obtenir les mêmes résultats,
et par rapport aux permutations de R, à l'erreur de Monte-Carlo près. `validation/geostat/validate3.sh` compare le
krigeage et les validations croisées à gstat, et le risque relatif à spatstat. La page de chaque opérateur nomme
l'appel R qu'il reproduit.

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

Considérons neuf quartiers carrés disposés en grille de 3 × 3 et numérotés à partir du sud-ouest. Chaque quartier porte
une valeur `v`, qui augmente vers le nord-est :

```
7: 4   8: 8   9: 12
4: 3   5: 5   6: 8
1: 2   2: 3   3: 4
```

Créez une base de données contenant la table des pondérations, chargez les quartiers et construisez leurs voisins
(contiguïté de type reine : un coin commun suffit). Construisez ensuite les mêmes pondérations, standardisées par
ligne (la somme de chaque ligne vaut 1, comme avec le style `"W"` de R) :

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

Le quartier central a pour voisins les huit autres.

---

Le I de Moran de la grille se calcule comme suit :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "from quartiers | values {id, v} | geo_moran 'reine_w' | values {n, I:round(I * 1000) / 1000, z:round(z_rand * 100) / 100, p:round(p_rand * 1000) / 1000}"
```
```mdtest-output
{n:9,I:0.316,z:3.14,p:0.002}
```

I est positif, bien au-dessus de son espérance en l'absence d'autocorrélation (-1 / (n - 1) = -0,125) : les valeurs
semblables sont voisines. R donne le même résultat avec
`moran.test(v, nb2listw(poly2nb(sf, queen = TRUE)), alternative = "two.sided")`. Avec neuf unités, l'approximation
normale demeure imprécise ; l'exemple l'emploie pour illustrer la méthode, et non pour la recommander.

---

La statistique locale indique où se trouve le motif. Elle compare chaque quartier à ses voisins et lui attribue un
quadrant, selon que sa valeur et la moyenne de ses voisins sont chacune élevées ou basses par rapport aux moyennes :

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

Le quartier 9 présente une valeur élevée entourée de valeurs élevées (HH), et le quartier 1 une valeur basse entourée
de valeurs basses (LL). Les valeurs p ne sont pas corrigées pour la multiplicité des tests effectués simultanément :
interprétez-les comme un classement, et non comme neuf tests indépendants.

---

La recherche des points chauds selon le G*i de Getis et Ord emploie ici les pondérations binaires (le quartier
lui-même est pris en compte, avec un poids de 1) :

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

Un z positif signale une concentration de valeurs élevées autour du quartier (un point chaud) ; un z négatif, une
concentration de valeurs basses.

## Exemple : points {#example-points}

[geo_mean_center](../operators/geo_centrography.md), [geo_std_ellipse](../operators/geo_centrography.md),
[geo_kde](../operators/geo_kde.md) et [geo_clark_evans](../operators/geo_clark_evans.md) décrivent un ensemble de
points : où il se trouve, quelle est sa dispersion et dans quelle direction, où il est dense, et si ses points sont plus
rapprochés que ne l'expliquerait le seul hasard. Chacune de leurs pages en donne un exemple.
