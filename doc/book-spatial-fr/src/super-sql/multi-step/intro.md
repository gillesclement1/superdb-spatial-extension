# Opérations en plusieurs étapes {#multi-step-operations}

Certaines opérations ne peuvent pas s'exprimer en une seule requête SuperSQL. Pour construire les anneaux d'un
polygone, il faut enchaîner les segments de proche en proche jusqu'à ce que chaque anneau se referme ; la
superposition spatiale de deux couches requiert ces anneaux à la dernière étape, tout comme la zone tampon. Chacune de
ces opérations enchaîne donc plusieurs requêtes portant sur des couches entières. Un court script de pilotage en shell
les exécute sur une base de données SuperDB temporaire : chaque étape lit les tables chargées par les étapes
précédentes, et le script répète une étape jusqu'à ce que son résultat ne change plus.

Les étapes sont elles-mêmes des [opérateurs](../operators/intro.md) ordinaires, déclarés par la bibliothèque ; le
script de pilotage se limite à les ordonner et à charger leurs résultats. C'est pourquoi ces pages décrivent une ligne
de commande plutôt qu'une étape de pipeline de traitement.

Chaque script de pilotage travaille dans sa propre base de données SuperDB, créée pour l'exécution puis supprimée. Il
suffit de lui fournir un fichier d'entrée et un fichier de sortie.

| Opération | Script de pilotage | Équivalent PostGIS | |
|---|---|---|---|
| [geo_overlay](geo_overlay.md) | `scripts/geo-overlay.sh` | `ST_Intersection`, `ST_Difference`, `ST_Union`, `ST_SymDifference` | superposition spatiale de polygones, dont le résultat est construit sous forme de polygones |
| [geo_buffer](geo_buffer.md) | `scripts/geo-buffer.sh` | `ST_Buffer` | l'ensemble des points situés à moins d'une distance donnée d'une géométrie (D < 0 : un polygone rétréci) |
| [geo_build](geo_build.md) | `scripts/geo-build.sh` | `ST_BuildArea`, `ST_Polygonize` | polygones construits à partir de segments de frontière orientés |

> [!NOTE]
> **Sous `super db` seulement.** Les étapes de [geo_build](geo_build.md) et de [geo_overlay](geo_overlay.md), ainsi
> que les opérateurs qu'elles appellent, lisent des tables de la base de données (geo_b*, geo_o*). Elles s'exécutent
> donc sous `super db` ; sous `super -c`, la requête s'interrompt sur une erreur (voir
> [Requêtes sur des fichiers, requêtes sur une base de données](../queries.md#queries-on-files-queries-on-a-database)).

**Forme de l'entrée et de la sortie.** Un script de pilotage produit ses géométries sous la forme dans laquelle il les
a reçues : du GeoJSON pour une entrée en GeoJSON (les mêmes lignes qu'en version 1.x, à l'octet près), la forme typée
pour une entrée typée. Une même sortie ne mélange jamais les deux formes : il suffit qu'une seule géométrie de la
couche soit en GeoJSON pour que toute la sortie soit en GeoJSON. À partir de segments, qui ne portent pas de
géométrie, `geo-build.sh` produit la forme typée, comme les constructeurs.

Les scripts de pilotage cherchent `super` dans le `PATH` (ou dans `$SUPER`) et la bibliothèque dans `../lib` (ou dans
`$GEO_LIB`). Le `super` du `PATH` doit être une compilation récente (voir
[Installation](../../getting-started/install.md)) : avec une version officielle, l'exécution de la bibliothèque échoue.

D'autres opérateurs procèdent aussi par étapes, chacune chargeant une table de la base de données courante. Ce livre
les classe néanmoins parmi les opérateurs, car c'est l'utilisateur qui exécute chaque étape, une requête à la fois :
[spatial.prepare](../operators/geo_prepare.md), [spatial.de9im_staged](../operators/geo_de9im.md) et
[spatial.dp_*](../operators/geo_simplify.md).

**Variante expérimentale.** La bibliothèque propose enfin une variante de la construction des anneaux qui remplace le
script de pilotage par les [fonctions récursives](https://superdb.org/super-sql/declarations/functions.html) de
SuperDB (`geo-build-rec.spq`, qui exige `get()` ; voir [Installation](../../getting-started/install.md)).
