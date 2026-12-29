# Situer et mettre en relation {#locating-and-relating}

Ces entrées déterminent quel polygone contient un point, et de quelle façon deux polygones se rencontrent. Les
opérateurs traitent des couches entières, préparées une fois pour toutes
([Préparer les couches](../preparer/index-spatial.md)) ; les fonctions testent une géométrie à la fois.

**Sous `super db` seulement.** [spatial.locate](../operators/geo_locate.md), [spatial.relate](../operators/geo_relate.md) (et spatial.contacts), [spatial.de9im et spatial.de9im_staged](../operators/geo_de9im.md) lisent des tables de la base de données (geo_cells, geo_bands, geo_boxes, geo_rings, geo_edges, contacts,
geo9_*). Ils s'exécutent donc sous `super db` ; sous `super -c`, la requête s'interrompt sur une erreur (voir
[Requêtes sur des fichiers, requêtes sur une base de données](../queries.md#queries-on-files-queries-on-a-database)).

Il est conseillé d'aborder les questions dans l'ordre suivant, de la plus simple à la plus fine : ce point se
trouve-t-il dans ce polygone (un prédicat spatial) ? quel polygone contient chaque point d'une couche (`spatial.locate`) ?
deux polygones se rencontrent-ils, ou l'un est-il contenu dans l'autre (`spatial.relate`) ? La matrice DE-9IM répond à une
question plus précise : *de quelle façon* deux polygones se rencontrent-ils (ils se touchent, se chevauchent ou se
croisent) ? La page [Relations](../../geospatial/relations.md#the-de-9im-matrix-step-by-step) la présente pas à pas.

| Entrée | Genre | Questions traitées |
|---|---|---|
| [Prédicats](../functions/st_predicates.md) | fonctions | les relations point × point et point × polygone |
| [spatial.locate](../operators/geo_locate.md) | opérateur | les polygones d'une couche qui contiennent chaque point |
| [spatial.relate](../operators/geo_relate.md) | opérateur | si des paires de polygones de deux couches se rencontrent, et si l'un est contenu dans l'autre |
| [spatial.de9im_staged](../operators/geo_de9im.md) | opérateur | la matrice DE-9IM de paires de polygones, et les prédicats qui en découlent |
| [Prédicats DE-9IM](../functions/geo9_predicates.md) | fonctions | les prédicats d'une paire de polygones, déduits de sa matrice DE-9IM |
