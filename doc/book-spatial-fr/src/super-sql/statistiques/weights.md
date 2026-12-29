# Pondérations spatiales {#spatial-weights}

Quelles unités sont voisines, et avec quel poids : la matrice que lit chaque statistique d'autocorrélation et de points
chauds.

**Pourquoi commencer par les pondérations.** Les données ne déterminent pas à elles seules quelles unités sont
voisines. Deux
municipalités peuvent être déclarées voisines parce qu'elles partagent une frontière, parce que chacune figure parmi
les cinq plus proches de l'autre, ou parce que leurs centres sont à moins de 10 km. Chaque choix produit une matrice
différente, et chaque statistique des pages suivantes en utilise une. Ce choix fait donc partie de la question : avec
d'autres voisins, les mêmes valeurs peuvent mener à une autre réponse. Choisissez la matrice avant la statistique, et
indiquez toujours la matrice employée pour obtenir un résultat.

| Entrée | Genre | Questions traitées | R |
|---|---|---|---|
| [spatial.weights_*](../operators/geo_weights.md) | opérateurs | quelles unités sont voisines, et avec quel poids | `spdep::poly2nb`, `knn2nb`, `dnearneigh`, `nb2listw` |
| [spatial.spatial_lag](../operators/geo_weights.md) | opérateur | la somme pondérée des valeurs des voisins | `spdep::lag.listw` |

## Les pondérations dans une table {#weights-in-a-table}

Chaque statistique d'autocorrélation compare chaque unité à ses voisines. Les voisines et leurs poids forment une
**matrice de pondérations spatiales**, creuse, c'est-à-dire presque entièrement nulle. L'extension n'en conserve que les
cellules non nulles, sous forme de lignes `{wid, i, j, w}` d'une table unique, `geo_weights`, que partagent toutes les
matrices de la base de données : `wid` nomme la matrice, `j` est une voisine de `i`, et `w` son poids. Cette table est
l'équivalent de l'objet `listw` de R : elle est construite une seule fois, puis conservée ; chaque statistique la lit,
et des requêtes ordinaires permettent de l'examiner. Un identifiant sans ligne correspond à une **île**, une unité sans
voisines.

Les statistiques lisent des lignes `{id, v}` (une unité et sa valeur) ainsi que le nom d'une matrice. Seules sont prises
en compte les paires dont les deux unités figurent parmi les lignes : filtrer les valeurs revient donc aussi à filtrer
la matrice. Les sommes par ligne des pondérations standardisées ne sont toutefois pas recalculées ; standardisez donc
après avoir choisi les unités (voir [spatial.weights_row](../operators/geo_weights.md)).
