# Pondérations spatiales {#spatial-weights}

Quelles unités sont voisines, et avec quel poids : la matrice que lit chaque statistique d'autocorrélation et de points chauds.

**Pourquoi elle vient en premier.** « Voisines » n'est pas donné par les données : deux municipalités sont voisines
si elles ont une frontière commune, ou si chacune est parmi les cinq plus proches de l'autre, ou si leurs centres
sont à moins de 10 km. Chaque choix donne une matrice différente, et chaque statistique des pages suivantes en lit
une. Le choix fait partie de la question : avec d'autres voisins, les mêmes valeurs peuvent donner une autre réponse.
Choisissez-la avant la statistique, et dites laquelle un résultat a employée.

| Entrée | Genre | À quoi elle répond | R |
|---|---|---|---|
| [geo_weights_*](../operators/geo_weights.md) | opérateurs | quelles unités sont voisines, et avec quel poids | `spdep::poly2nb`, `knn2nb`, `dnearneigh`, `nb2listw` |
| [geo_spatial_lag](../operators/geo_weights.md) | opérateur | la somme pondérée des valeurs des voisins | `spdep::lag.listw` |

## Les pondérations dans une table {#weights-in-a-table}

Chaque statistique d'autocorrélation compare chaque unité à ses voisines. Les voisines et leurs poids forment une
**matrice de pondérations spatiales**, presque entièrement nulle ; l'extension n'en garde que les cellules non
nulles, sous forme de lignes `{wid, i, j, w}` d'une seule table, `geo_weights`, que partagent toutes les matrices de
la base de données : `wid` nomme la matrice, `j` est une voisine de `i` et `w` son poids. C'est l'objet `listw` de R
sous forme de table : construit une fois, conservé, lu par chaque statistique et examiné par des requêtes ordinaires.
Un identifiant sans ligne est une **île**, une unité sans voisines.

Les statistiques lisent des lignes `{id, v}` (une unité et sa valeur) et le nom d'une matrice. Seules comptent les
paires dont les deux bouts figurent parmi les lignes : un filtre sur les valeurs est aussi un filtre sur la matrice
(mais les sommes par ligne des pondérations standardisées ne sont pas recalculées : standardisez après avoir choisi
les unités, voir [geo_weights_row](../operators/geo_weights.md)).
