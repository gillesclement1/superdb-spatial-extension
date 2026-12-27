# Opérations en plusieurs étapes {#multi-step-operations}

Certains résultats ne peuvent pas être calculés par une seule requête SuperSQL : construire les anneaux de polygones demande de suivre les segments
de l'un au suivant jusqu'à ce que chaque anneau se ferme ; la superposition de deux couches a besoin de ces anneaux à la fin, et une zone tampon aussi. Chacune de ces
opérations est une suite de requêtes sur des couches entières, exécutées par un petit script pilote en shell sur une base de données SuperDB
jetable : chaque étape lit les tables que les précédentes ont chargées, et le script pilote répète une étape jusqu'à ce que plus rien ne change.

Les étapes elles-mêmes sont des [opérateurs](../operators/intro.md) ordinaires déclarés par la bibliothèque ; le script pilote ne fait
que les ordonner et charger leurs résultats. C'est pourquoi ces pages documentent une ligne de commande plutôt qu'une étape du pipeline.

Un script pilote s'exécute sur sa propre base de données SuperDB, créée et supprimée pour l'exécution : donnez-lui un fichier d'entrée et un
fichier de sortie.

| Opération | Script pilote | Équivalent PostGIS | |
|---|---|---|---|
| [geo_overlay](geo_overlay.md) | `scripts/geo-overlay.sh` | `ST_Intersection`, `ST_Difference`, `ST_Union`, `ST_SymDifference` | superposition de polygones, construite sous forme de polygones |
| [geo_buffer](geo_buffer.md) | `scripts/geo-buffer.sh` | `ST_Buffer` | les lieux à moins d'une distance donnée d'une géométrie (D < 0 : un polygone rétréci) |
| [geo_build](geo_build.md) | `scripts/geo-build.sh` | `ST_BuildArea`, `ST_Polygonize` | polygones à partir de segments de frontière orientés |

> [!NOTE]
> **Sous `super db` seulement.** Les étapes de [geo_build](geo_build.md) et de [geo_overlay](geo_overlay.md), et les opérateurs qu'elles appellent, lisent des tables de la base de données (geo_b*, geo_o*) : elles s'exécutent sous
> `super db`, et sous `super -c` la requête s'arrête sur une erreur (voir
> [Requêtes sur des fichiers, requêtes sur une base de données](../queries.md#queries-on-files-queries-on-a-database)).

**La forme de l'entrée.** Un script pilote donne ses géométries dans la forme de son entrée : GeoJSON en entrée, GeoJSON en sortie (les
lignes de la 1.x, octet pour octet), forme typée en entrée, forme typée en sortie, jamais un mélange dans une même sortie (une couche dont au moins une géométrie est en GeoJSON donne
du GeoJSON). `geo-build.sh` à partir de segments, qui n'ont pas de géométrie, donne la forme typée, comme les constructeurs.

Les scripts pilotes prennent `super` dans le `PATH` (ou `$SUPER`) et la bibliothèque dans `../lib` (ou `$GEO_LIB`). Le
`super` du `PATH` doit être une compilation récente (voir [Installation](../../getting-started/install.md)) : une version publiée
échoue sur la bibliothèque.

D'autres opérateurs travaillent aussi par étapes, chacune chargeant une table de la base de données courante, mais ils sont documentés comme
opérateurs parce que chaque étape est une requête que vous exécutez vous-même : [geo_prepare](../operators/geo_prepare.md),
[geo_de9im_staged](../operators/geo_de9im.md) et [geo_dp_*](../operators/geo_simplify.md).

La bibliothèque contient aussi une variante expérimentale de la construction des anneaux qui emploie les
[fonctions récursives](https://superdb.org/super-sql/declarations/functions.html) de SuperDB au lieu d'un script pilote
(`geo-build-rec.spq`, qui demande `get()`, voir [Installation](../../getting-started/install.md)).
