# L'extension spatiale pour SuperDB {#introduction}

*Concepts, traitement et analyse des données géospatiales avec SuperSQL*

L'extension spatiale pour SuperDB étend [SuperSQL](https://superdb.org/super-sql/intro.html) au traitement et à
l'analyse des données géospatiales. Elle permet de manipuler les lieux, les formes, les distances et les relations
spatiales au moyen du même modèle de données et du même langage de requête que ceux qui servent à vos autres données.
Vous pouvez, par exemple :
* déterminer la municipalité dans laquelle se trouve une adresse géocodée ;
* repérer les bâtiments situés dans une zone inondable ;
* mesurer la distance entre une école et un parc ;
* mettre en relation des jeux de données géographiques provenant de sources différentes.

Ce livre présente les concepts géospatiaux nécessaires à la compréhension de ces opérations et montre comment les
réaliser en SuperSQL. Aucune connaissance préalable des systèmes d'information géographique (SIG) ni de PostGIS n'est
requise.

L'ouvrage porte exclusivement sur l'extension spatiale. Pour SuperDB, la commande `super`, SuperSQL et les formats de
données, consultez la [documentation officielle de SuperDB](https://superdb.org/).

Les cartes SVG de cette version française sont encore en anglais ; leurs textes de remplacement et leurs légendes
sont traduits.

## Comment lire ce livre {#how-to-read-this-book}

Le livre propose cinq parcours de lecture, selon l'objectif du lecteur. Chacun se compose d'une courte liste de pages
à lire dans l'ordre. Quel que soit le point de départ, la page [Trouver par tâche](find-by-task.md) associe chaque
question à la page qui y répond.

| Parcours | Pour | À lire, dans l'ordre |
|---|---|---|
| **Une première requête** | essayer l'extension en une dizaine de minutes | [Installation](getting-started/install.md), [Où êtes-vous ?](getting-started/where-are-you.md), [En bref](getting-started/tldr.md) |
| **Notions spatiales** | les développeurs qui abordent les données spatiales | [Les données géospatiales pour les développeurs SuperDB](geospatial/intro.md) et ses dix pages, des coordonnées jusqu'à l'[étude de cas](geospatial/case-study.md), puis [Les données spatiales dans le modèle de données algébrique](adm.md) |
| **Traitement des données spatiales** | lire, vérifier, joindre et construire des couches | [Requêtes](super-sql/queries.md) (sur des fichiers ou sur une base de données), [Préparer et construire](super-sql/preparer/intro.md) et ses [opérations en plusieurs étapes](super-sql/multi-step/intro.md), [Joindre sur un prédicat spatial](joins.md), puis [Interroger](super-sql/interroger/intro.md) |
| **Analyse spatiale** | les lecteurs qui connaissent déjà les méthodes statistiques | [Statistique spatiale](super-sql/statistiques/intro.md), [Pondérations spatiales](super-sql/statistiques/weights.md), puis la famille de méthodes qui correspond à la question posée ; chaque page indique son équivalent en R |
| **Référence** | trouver une fonction ou un terme | la [Référence des fonctions](super-sql/functions/intro.md), les [opérateurs](super-sql/operators/intro.md), le [Glossaire](glossary.md) et, pour les utilisateurs de PostGIS, [Différences avec PostGIS](postgis.md) |

Au lecteur qui aborde à la fois les données spatiales et la statistique spatiale, nous conseillons de suivre d'abord
le parcours **Notions spatiales**, jusqu'à [Comprendre les distances, les superficies et les unités](geospatial/units.md),
puis le parcours **Analyse spatiale**.

## Une architecture différente {#how-it-differs}

Une base de données spatiale stocke habituellement les formes dans un type de données spécialisé, `geometry`, doté de
ses propres fonctions et d'un mécanisme d'indexation spécialisé. [PostGIS](https://postgis.net/), l'extension
spatiale de PostgreSQL, en est l'exemple le plus connu. Ce type spécialisé présente de réels avantages : la base de
données valide la forme au moment de l'écriture, la traite au moyen de code natif performant (la bibliothèque GEOS) et
maintient, à côté de la table, une structure arborescente de rectangles englobants qui permet à une requête portant
sur une région de ne lire que les lignes pertinentes.

L'extension spatiale pour SuperDB n'ajoute au moteur ni type de données spécialisé, ni fonction native, ni mécanisme
d'indexation particulier. Elle repose sur trois principes, qui structurent l'ensemble du livre :
* **La géométrie est une donnée.** Une géométrie est une valeur SuperDB ordinaire : un enregistrement GeoJSON, ou les
  mêmes coordonnées dans une valeur d'un type nommé (`Polygon`, `Point`…) que la bibliothèque déclare en SuperSQL. Son
  type se déclare, se vérifie et s'interroge comme celui de toute autre valeur : les concepts géospatiaux s'expriment
  directement dans le modèle de données algébrique (voir
  [Les données spatiales dans le modèle de données algébrique](adm.md)).
* **Le traitement spatial est une requête.** Préparer une couche, joindre deux couches ou construire de nouveaux
  polygones : chacune de ces tâches est un pipeline de traitement SuperSQL. Des opérateurs traitent les couches
  entières sous forme de flux de lignes, ce qui permet au moteur d'exécution vectorisée de traiter l'ensemble des
  polygones en bloc. Les fonctions scalaires, elles, traitent une géométrie à la fois.
* **Un index spatial est une table.** Une couche préparée forme un ensemble de tables ordinaires à clés entières, et
  les tests spatiaux entre couches deviennent des jointures sur des clés égales (voir
  [Joindre sur un prédicat spatial](joins.md)).

**Conséquences pratiques.** Une couche est un fichier ou une table ordinaire : toute requête peut la lire, la filtrer,
la joindre et l'écrire. Sa géométrie figure parmi ses autres champs, et aucune structure annexe n'est à maintenir
synchronisée. Les étapes de traitement demeurent explicites : le filtrage par rectangles englobants, la préparation
d'une couche et la jointure sur des clés figurent dans la requête, au lieu d'être choisis par un planificateur de
requêtes. En contrepartie, la forme n'est pas validée à l'écriture (une couche se valide une fois pour toutes avec
[geo_validate](super-sql/operators/geo_validate.md)), et certaines opérations qui tiennent en un appel de fonction
dans PostGIS exigent ici plusieurs requêtes (les [opérations en plusieurs étapes](super-sql/multi-step/intro.md)).

Plus d'une centaine de fonctions scalaires portent le nom de leur
[équivalent PostGIS](https://postgis.net/docs/reference.html) (`st_area`, `st_contains`, `st_distance`, …). Ce nom
indique ce que la fonction calcule ; il ne garantit pas tous les comportements de PostGIS. Par exemple, `st_contains`
et `st_intersects` comparent un point à un point ou à un polygone ; pour deux polygones, il faut recourir aux
opérateurs conçus pour les couches entières (voir
[Où êtes-vous ?](getting-started/where-are-you.md#which-pairs-the-predicates-take)).

## Fonctionnement {#how-it-works}

L'extension est une bibliothèque de
[fonctions](https://superdb.org/super-sql/declarations/functions.html) et
d'[opérateurs](https://superdb.org/super-sql/declarations/operators.html) SuperSQL, écrite entièrement en SuperSQL ;
une requête l'inclut au moyen de l'option `super -I`. Elle ne requiert ni code natif, ni bibliothèque géométrique
externe, ni compilation. Elle fonctionne actuellement avec une version expérimentale de SuperDB, qui offre des
fonctions absentes des versions officielles ; avec une version officielle, la requête s'interrompt sur l'erreur
`no such function` (voir [Installation](getting-started/install.md)).

> [!NOTE]
> **Cinq composants fondamentaux.** Le livre emploie ces cinq termes de façon constante. Pour choisir le composant
> adapté :
>
> | Objectif | Composant | Exemple |
> |---|---|---|
> | effectuer un calcul sur une géométrie, ou sur une paire de géométries, au sein d'une expression | une **fonction scalaire** (`fn`, surtout `st_*`) : une valeur en entrée, une valeur en sortie | `st_area(geometry)` |
> | appliquer une étape à chaque ligne d'une couche entière, dans un pipeline de traitement | un **opérateur de flux** (`op`, `geo_*`) : des lignes en entrée, des lignes en sortie | `geo_point_on_surface` |
> | mettre en relation deux couches entières : quel polygone contient chaque point, quels polygones se touchent | des **jeux de données préparés** : des tables d'une base de données SuperDB, produites à partir d'une couche par un opérateur `geo_prepare*` (ses rectangles englobants, munis de clés sur une grille, et ses arêtes découpées en bandes), puis lues par les opérateurs qui mettent des couches en relation ; elles jouent le rôle d'un index spatial | `geo_prepare`, puis `geo_locate 'regions'` |
> | obtenir un résultat nécessitant plusieurs requêtes : superposition spatiale de polygones, zones tampons, construction de polygones, réparation | une **opération en plusieurs étapes** : des requêtes successives, dont chacune lit les tables chargées par la précédente | les étapes de `geo_overlay` |
> | lancer en une seule commande une opération en plusieurs étapes ou un traitement plus long (géocodage, k-moyennes) | un **script de pilotage**, c'est-à-dire un script shell situé dans le répertoire `scripts/` | `sh scripts/geo-overlay.sh intersection A B OUTPUT` |

La superficie d'un carré de 0,1 degré de côté, en mètres carrés :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values round(st_area(st_makeenvelope(-71.3, 46.8, -71.2, 46.9)))"
```
```mdtest-output
84786180.
```

Pour une première mise en pratique, voir les [Premiers pas](getting-started/intro.md). La comparaison détaillée avec
PostGIS, fonction par fonction, figure dans [Différences avec PostGIS](postgis.md).

>[!NOTE]
> **Limites actuelles.** L'extension est un prototype fonctionnel. Elle ne fait pas partie de SuperDB, et ses noms
> comme ses signatures peuvent encore évoluer.

## Orientations futures {#future-directions}

Les évolutions suivantes sont envisagées, sans constituer des engagements ; aucune n'est disponible à ce jour :
* **un environnement d'essai** qui exécuterait les exemples dans le navigateur ; il suppose une compilation
  WebAssembly de SuperDB qui intègre la bibliothèque ;
* **d'autres projections** dans `st_transform`, ajoutées progressivement par ordre de priorité ; pour en demander une, ouvrez
  un signalement (*issue*) dans le dépôt (voir [Projections prises en charge](super-sql/functions/st_transform.md#supported-projections)) ;
* **un opérateur `and` à évaluation en court-circuit dans SuperDB**, proposé à l'équipe de SuperDB : la forme la plus
  simple d'une jointure filtrée deviendrait aussi économique que la forme conditionnelle (voir
  [Joindre sur un prédicat spatial](joins.md#which-form-to-use)).
