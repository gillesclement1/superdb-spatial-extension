# Situer et mettre en relation {#locating-and-relating}

Ces entrées indiquent quel polygone contient un point, et comment deux polygones se rencontrent. Les opérateurs
traitent des couches entières, préparées une fois pour toutes ([Préparer les couches](../preparer/index-spatial.md)) ;
les fonctions testent une géométrie à la fois.

**Sous `super db` seulement.** [geo_locate](../operators/geo_locate.md), [geo_relate](../operators/geo_relate.md) (et geo_contacts), [geo_de9im et geo_de9im_staged](../operators/geo_de9im.md) lisent des tables de la base de données (geo_cells, geo_bands, geo_boxes, geo_rings, geo_edges, geo_contacts,
geo9_*). Ils s'exécutent donc sous `super db` ; sous `super -c`, la requête s'arrête sur une erreur (voir
[Requêtes sur des fichiers, requêtes sur une base de données](../queries.md#queries-on-files-queries-on-a-database)).

Commencez par les questions simples, dans cet ordre : ce point se trouve-t-il dans ce polygone (un prédicat) ? quel
polygone contient chaque point d'une couche (`geo_locate`) ? deux polygones se rencontrent-ils, ou l'un est-il dans
l'autre (`geo_relate`) ? La matrice DE-9IM répond à une question plus fine : *de quelle façon* deux polygones se
rencontrent-ils (ils se touchent, se chevauchent, se croisent) ? La page
[Relations](../../geospatial/relations.md#the-de-9im-matrix-step-by-step) l'explique pas à pas.

| Entrée | Genre | Ce à quoi elle répond |
|---|---|---|
| [Prédicats](../functions/st_predicates.md) | fonctions | les relations point × point et point × polygone |
| [geo_locate](../operators/geo_locate.md) | opérateur | les polygones d'une couche qui contiennent chaque point |
| [geo_relate](../operators/geo_relate.md) | opérateur | si des paires de polygones de deux couches se rencontrent, et si l'un se trouve dans l'autre |
| [geo_de9im_staged](../operators/geo_de9im.md) | opérateur | la matrice DE-9IM de paires de polygones, et les prédicats qui en découlent |
| [Prédicats DE-9IM](../functions/geo9_predicates.md) | fonctions | les prédicats d'une paire de polygones, à partir de sa matrice DE-9IM |
