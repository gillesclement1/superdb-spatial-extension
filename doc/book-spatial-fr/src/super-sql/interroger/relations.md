# Situer et mettre en relation {#locating-and-relating}

Quel polygone contient un point, et comment deux polygones se rencontrent. Les opérateurs travaillent sur des couches entières préparées une fois
([Préparer les couches](../preparer/index-spatial.md)) ; les fonctions testent une géométrie à la fois.

**Sous `super db` seulement.** [geo_locate](../operators/geo_locate.md), [geo_relate](../operators/geo_relate.md) (et geo_contacts), [geo_de9im et geo_de9im_staged](../operators/geo_de9im.md) lisent des tables de la base de données (geo_cells, geo_bands, geo_boxes, geo_rings, geo_edges, geo_contacts, geo9_*) : ils s'exécutent sous
`super db`, et sous `super -c` la requête s'arrête sur une erreur (voir
[Requêtes sur des fichiers, requêtes sur une base de données](../queries.md#queries-on-files-queries-on-a-database)).

Commencez par les questions simples, dans cet ordre : ce point est-il dans ce polygone (un prédicat), quel polygone contient
chaque point d'une couche (`geo_locate`), deux polygones se rencontrent-ils, ou l'un est-il dans l'autre (`geo_relate`). La matrice
DE-9IM répond à la question plus fine de *la façon* dont deux polygones se rencontrent (ils se touchent, se chevauchent, se croisent) ; elle est expliquée pas à pas
dans [Relations](../../geospatial/relations.md#the-de-9im-matrix-step-by-step).

| Entrée | Genre | Ce à quoi elle répond |
|---|---|---|
| [Prédicats](../functions/st_predicates.md) | fonctions | relations point × point et point × polygone |
| [geo_locate](../operators/geo_locate.md) | opérateur | les polygones d'une couche qui contiennent chaque point |
| [geo_relate](../operators/geo_relate.md) | opérateur | si des paires de polygones de deux couches se rencontrent, et si l'un est dans l'autre |
| [geo_de9im_staged](../operators/geo_de9im.md) | opérateur | la matrice DE-9IM de paires de polygones, et les prédicats qui en découlent |
| [Prédicats DE-9IM](../functions/geo9_predicates.md) | fonctions | les prédicats d'une paire de polygones, à partir de sa matrice DE-9IM |
