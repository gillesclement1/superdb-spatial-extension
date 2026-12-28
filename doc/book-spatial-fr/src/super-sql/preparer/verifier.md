# Vérifier et nettoyer {#checking-and-cleaning}

Avant de préparer une couche, assurez-vous que ses polygones sont valides et, souvent, allégez-les.

**Sous `super db` seulement.** [geo_validate](../operators/geo_validate.md) et les étapes de [geo_simplify](../operators/geo_simplify.md) lisent des tables de la base de données (geo_v*, geo_dp_*). Ils s'exécutent
donc sous `super db` ; sous `super -c`, la requête s'arrête sur une erreur (voir
[Requêtes sur des fichiers, requêtes sur une base de données](../queries.md#queries-on-files-queries-on-a-database)).

| Entrée | Genre | Ce qu'elle fait |
|---|---|---|
| [geo_validate](../operators/geo_validate.md) | opérateur | vérifie la validité de chaque polygone, en donne la raison, et vérifie la simplicité |
| [geo_simplify](../operators/geo_simplify.md) | opérateur | simplifie selon Douglas-Peucker ; les frontières communes restent communes |
