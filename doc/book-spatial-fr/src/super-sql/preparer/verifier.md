# Vérifier et nettoyer {#checking-and-cleaning}

Avant de préparer une couche, il faut que ses polygones soient valides, et souvent plus légers.

**Sous `super db` seulement.** [geo_validate](../operators/geo_validate.md) et les étapes de [geo_simplify](../operators/geo_simplify.md) lisent des tables de la base de données (geo_v*, geo_dp_*) : ils s'exécutent sous
`super db`, et sous `super -c` la requête s'arrête sur une erreur (voir
[Requêtes sur des fichiers, requêtes sur une base de données](../queries.md#queries-on-files-queries-on-a-database)).

| Entrée | Genre | Ce qu'elle fait |
|---|---|---|
| [geo_validate](../operators/geo_validate.md) | opérateur | validité de chaque polygone, avec la raison, et simplicité |
| [geo_simplify](../operators/geo_simplify.md) | opérateur | simplification de Douglas-Peucker ; les frontières partagées restent partagées |
