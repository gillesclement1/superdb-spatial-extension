# Vérifier et nettoyer {#checking-and-cleaning}

Avant de préparer une couche, vérifiez la validité de ses polygones et, dans bien des cas, simplifiez-les afin d'en
réduire le nombre de sommets.

**Sous `super db` seulement.** [spatial.validate](../operators/geo_validate.md) et les étapes de
[geo_simplify](../operators/geo_simplify.md) lisent des tables de la base de données (geo_v*, spatial.dp_*). Ils s'exécutent
donc sous `super db` ; sous `super -c`, la requête s'interrompt sur une erreur (voir [Requêtes sur des fichiers,
requêtes sur une base de données](../queries.md#queries-on-files-queries-on-a-database)).

| Entrée | Genre | Rôle |
|---|---|---|
| [spatial.validate](../operators/geo_validate.md) | opérateur | vérifie la validité de chaque polygone, indique la raison d'une invalidité et vérifie la simplicité |
| [geo_simplify](../operators/geo_simplify.md) | opérateur | simplifie selon l'algorithme de Douglas-Peucker en préservant les frontières partagées |
