# Introduction {#introduction}

Mon extension spatiale pour SuperDB ajoute le raisonnement spatial à
[SuperSQL](https://superdb.org/super-sql/intro.html). Avec elle, vous traitez les lieux, les formes, les distances
et les relations géographiques dans le modèle de données et le langage de requête que vous employez déjà pour le
reste de vos données. Vous pouvez, par exemple, trouver la municipalité où tombe une adresse géocodée, dresser la
liste des bâtiments situés en zone inondable ou mesurer la distance entre une école et un parc. Ce livre explique
les notions géospatiales sur lesquelles reposent ces opérations et montre comment les écrire en SuperSQL. Nul besoin
de connaître les systèmes d'information géographique (SIG) ni PostGIS.

Le livre porte uniquement sur l'extension. Pour SuperDB lui-même, la commande `super`, SuperSQL et ses formats de
données, consultez la [documentation de SuperDB](https://superdb.org/).

Les cartes SVG de cette version française sont encore en anglais ; leurs textes de remplacement et leurs légendes
sont traduits.

## Comment lire ce livre {#how-to-read-this-book}

Le livre offre cinq parcours, selon ce que vous cherchez. Chacun est une courte liste de pages à lire dans l'ordre.
Peu importe votre point de départ, la page [Trouver par tâche](find-by-task.md) vous mène d'une question à la page
qui y répond.

| Parcours | Pour | À lire, dans l'ordre |
|---|---|---|
| **Une première requête** | essayer l'extension en dix minutes | [Installation](getting-started/install.md), [Où êtes-vous ?](getting-started/where-are-you.md), [En bref](getting-started/tldr.md) |
| **Notions spatiales** | les développeurs qui découvrent les données spatiales | [Le géospatial pour les développeurs SuperDB](geospatial/intro.md) et ses dix pages, des coordonnées jusqu'à l'[étude de cas](geospatial/case-study.md), puis [Les données spatiales dans le modèle de données algébrique](adm.md) |
| **Traitement des données spatiales** | lire, vérifier, joindre et construire des couches | [Requêtes](super-sql/queries.md) (sur des fichiers ou sur une base de données), [Préparer et construire](super-sql/preparer/intro.md) et ses [opérations en plusieurs étapes](super-sql/multi-step/intro.md), [Joindre sur un prédicat spatial](joins.md), puis [Interroger](super-sql/interroger/intro.md) |
| **Analyse spatiale** | les lecteurs qui connaissent déjà les méthodes statistiques | [Statistique spatiale](super-sql/statistiques/intro.md), [Pondérations spatiales](super-sql/statistiques/weights.md), puis la famille qui correspond à votre question ; chaque page donne son équivalent en R |
| **Référence** | trouver une fonction ou un terme | la [Référence des fonctions](super-sql/functions/intro.md), les [opérateurs](super-sql/operators/intro.md), le [Glossaire](glossary.md) et, si vous connaissez PostGIS, [Différences avec PostGIS](postgis.md) |

Les données spatiales et la statistique spatiale sont toutes deux nouvelles pour vous ? Commencez par les
**Notions spatiales**, jusqu'à [Comprendre les distances, les superficies et les unités](geospatial/units.md), puis
passez à l'**Analyse spatiale**.

## Ce qui la distingue {#how-it-differs}

Une base de données spatiale range d'ordinaire une forme dans un type de colonne réservé, `geometry`, qui a ses
propres fonctions et son propre genre d'index. [PostGIS](https://postgis.net/), l'extension spatiale de PostgreSQL,
en est l'exemple le plus connu. Ce type réservé a de bonnes raisons d'exister : la base de données vérifie la forme
au moment de l'enregistrer, la traite avec du code natif rapide (la bibliothèque GEOS) et tient, à côté de la table,
un arbre de boîtes qui permet à une requête sur une région de ne lire que les lignes voisines.

Mon extension spatiale pour SuperDB n'ajoute au moteur ni type de colonne de ce genre, ni fonction native, ni index
particulier. Elle repose plutôt sur trois idées, qui guident tout le livre :
* **La géométrie est une donnée.** Une géométrie est une valeur SuperDB ordinaire : un enregistrement GeoJSON, ou les
  mêmes coordonnées dans une valeur d'un type nommé (`Polygon`, `Point`…) que la bibliothèque déclare en SuperSQL. Vous
  pouvez écrire son type, le vérifier et l'interroger comme n'importe quel autre (voir
  [Les données spatiales dans le modèle de données algébrique](adm.md)).
* **Le traitement spatial est une requête.** Préparer une couche, joindre deux couches ou construire de nouveaux
  polygones : chacune de ces tâches est un pipeline SuperSQL. Des opérateurs traitent les couches entières sous forme
  de flux de lignes, ce qui permet au moteur vectoriel de traiter tous les polygones en bloc. Les fonctions scalaires,
  elles, ne servent que pour une géométrie à la fois.
* **Un index spatial est une table.** Une couche préparée forme un ensemble de tables ordinaires à clés entières, et
  les tests spatiaux entre couches deviennent des jointures sur des clés égales (voir
  [Joindre sur un prédicat spatial](joins.md)).

**En pratique.** Une couche est un fichier ou une table ordinaire : toute requête peut la lire, la filtrer, la
joindre et l'écrire. Sa géométrie côtoie ses autres champs, et rien n'est à tenir synchronisé. Le travail reste
visible : le filtre par boîtes, la préparation d'une couche et la jointure sur des clés figurent dans la requête, au
lieu d'être choisis par un planificateur. En contrepartie, la forme n'est pas vérifiée à l'enregistrement (vérifiez
une couche une fois pour toutes avec [geo_validate](super-sql/operators/geo_validate.md)), et certaines opérations
qui tiennent en un appel de fonction dans PostGIS demandent ici plusieurs requêtes (les
[opérations en plusieurs étapes](super-sql/multi-step/intro.md)).

Plus d'une centaine de fonctions scalaires portent le nom de leur
[équivalent PostGIS](https://postgis.net/docs/reference.html) (`st_area`, `st_contains`, `st_distance`, …). Ce nom
indique ce que la fonction calcule, sans promettre tous les comportements de PostGIS. Par exemple, `st_contains` et
`st_intersects` comparent un point à un point ou à un polygone ; pour deux polygones, on passe par les opérateurs
conçus pour les couches entières (voir
[Où êtes-vous ?](getting-started/where-are-you.md#which-pairs-the-predicates-take)).

## Comment elle fonctionne {#how-it-works}

L'extension est une bibliothèque de
[fonctions](https://superdb.org/super-sql/declarations/functions.html) et
d'[opérateurs](https://superdb.org/super-sql/declarations/operators.html) SuperSQL, écrite entièrement en SuperSQL ;
une requête l'inclut avec `super -I`. La bibliothèque n'exige ni code natif, ni bibliothèque géométrique externe, ni
compilation. Pour l'instant, elle tourne sur une version expérimentale de SuperDB, qui offre des fonctions absentes des
versions officielles. Sur une version officielle, la requête s'arrête sur une erreur `no such function` (voir
[Installation](getting-started/install.md)).

> [!NOTE]
> **Cinq sortes de briques.** Le livre emploie ces cinq termes d'un bout à l'autre. Pour choisir la bonne :
>
> | Si vous voulez… | Utilisez | Par exemple |
> |---|---|---|
> | calculer sur une géométrie, ou sur une paire, dans n'importe quelle expression | une **fonction scalaire** (`fn`, surtout `st_*`) : une valeur en entrée, une valeur en sortie | `st_area(geometry)` |
> | appliquer une étape à chaque ligne d'une couche entière, dans un pipeline | un **opérateur de flux** (`op`, `geo_*`) : des lignes en entrée, des lignes en sortie | `geo_point_on_surface` |
> | mettre en relation deux couches entières : quel polygone contient chaque point, quels polygones se touchent | des **jeux de données préparés** : des tables d'une base de données SuperDB, écrites à partir d'une couche par un opérateur `geo_prepare*` (ses boîtes, avec des clés sur une grille, et ses arêtes découpées en bandes), puis lues par les opérateurs qui mettent des couches en relation ; elles jouent le rôle d'un index spatial | `geo_prepare`, puis `geo_locate 'regions'` |
> | obtenir un résultat hors de portée d'une requête unique : superposition de polygones, zones tampons, construction de polygones, réparation | une **opération en plusieurs étapes** : des requêtes successives, chacune lisant les tables chargées par la précédente | les étapes de `geo_overlay` |
> | lancer d'une seule commande une opération en plusieurs étapes ou une tâche plus longue (géocodage, k-moyennes) | un **script pilote**, c'est-à-dire un script shell rangé sous `scripts/` | `sh scripts/geo-overlay.sh intersection A B OUTPUT` |

La superficie d'un carré de 0,1 degré de côté, en mètres carrés :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values round(st_area(st_makeenvelope(-71.3, 46.8, -71.2, 46.9)))"
```
```mdtest-output
84786180.
```

Pour l'essayer, commencez par les [Premiers pas](getting-started/intro.md). La comparaison avec PostGIS, fonction par
fonction, se trouve dans [Différences avec PostGIS](postgis.md).

>[!NOTE]
> L'extension est un prototype fonctionnel. Elle ne fait pas partie de SuperDB, et ses noms comme ses signatures
> peuvent encore changer.

## Orientations futures {#future-directions}

Voici des pistes possibles, et non des engagements ; aucune n'est offerte aujourd'hui :
* **un bac à sable** qui exécuterait les exemples dans le navigateur ; il faudrait pour cela une compilation
  WebAssembly de SuperDB qui inclue la bibliothèque ;
* **d'autres projections** dans `st_transform`, ajoutées peu à peu par ordre de priorité ; pour en demander une, ouvrez
  un signalement (*issue*) dans le dépôt (voir [Projections prises en charge](super-sql/functions/st_transform.md#supported-projections)) ;
* **un `and` à court-circuit dans SuperDB**, proposé à l'équipe de SuperDB : la forme la plus simple d'une jointure
  filtrée deviendrait aussi économique que la forme conditionnelle (voir
  [Joindre sur un prédicat spatial](joins.md#which-form-to-use)).
