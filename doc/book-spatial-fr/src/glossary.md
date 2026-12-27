# Glossaire {#glossary}

Les termes de ce livre, dans le sens que le livre leur donne.  Là où le livre emploie le mot de PostGIS (noms de fonctions,
types de géométries, SRID, enveloppe, geography…), il le garde : PostGIS sert de norme de fait du SQL spatial.
Les termes des normes ISO/TC 211 (ISO 19107 schéma spatial, ISO 19109 schéma d'application, ISO 19111
référencement par coordonnées, ISO 19157 qualité des données) et d'OGC Simple Features (ISO 19125) sont donnés comme synonymes,
pour qu'un lecteur qui les connaît trouve le mot du livre.

La plupart des termes sont d'abord expliqués, avec une carte ou un exemple, dans une page de
[Le géospatial pour les développeurs SuperDB](geospatial/intro.md) ; la ligne indique laquelle.

## Données {#data}

| Terme | Sens dans ce livre | PostGIS | ISO/TC 211, OGC |
|---|---|---|---|
| géométrie (*geometry*) | une valeur qui donne la position et la forme d'une chose, sous l'une de deux formes : un objet géométrique [GeoJSON](https://datatracker.ietf.org/doc/html/rfc7946), un enregistrement avec une chaîne `type` et ses `coordinates` ; ou la forme typée, les mêmes coordonnées dans une valeur du type nommé de sa sorte (`Polygon`…) ; expliqué dans [Les géométries comme valeurs de l'ADM](geospatial/adm-values.md) | une valeur de type `geometry` ou `geography` | objet géométrique (ISO 19107) ; géométrie (OGC SF) |
| Point, LineString, Polygon, MultiPoint, MultiLineString, MultiPolygon, GeometryCollection | les sept sortes de géométries : la chaîne `type` de la forme GeoJSON, le type nommé de la forme typée ; expliqué dans [Les géométries comme valeurs de l'ADM](geospatial/adm-values.md) | les mêmes noms (`ST_GeometryType` ajoute `ST_`) | les mêmes noms dans OGC SF ; point, courbe, surface et agrégats dans ISO 19107 |
| position (*position*) | un tableau de deux nombres, la longitude puis la latitude en degrés (un troisième nombre, l'altitude, est permis) ; expliqué dans [Coordonnées et systèmes de référence](geospatial/coordinates.md) | les coordonnées d'un point | position directe (ISO 19107) ; n-uplet de coordonnées (ISO 19111) |
| sommet (*vertex*) | une position d'une ligne ou d'un anneau | sommet, point | point de contrôle d'une ligne (ISO 19107) |
| arête (*edge*) | le morceau d'une ligne ou d'un anneau entre deux positions consécutives ; la façon dont il est tracé entre elles (droit en longitude et en latitude, arc de grand cercle ou géodésique) dépend de la fonction, voir [Mesures](super-sql/functions/st_measures.md) | segment | segment de droite (ISO 19107, OGC SF) |
| segment (*segment*) | un morceau droit en longitude et en latitude : une arête telle que la voient les prédicats planaires, ou un morceau d'arête coupé par une opération | segment | segment de droite |
| anneau (*ring*) | une LineString fermée qui délimite un polygone : première et dernière positions égales ; expliqué dans [Les géométries comme valeurs de l'ADM](geospatial/adm-values.md) | anneau | anneau (ISO 19107) ; LinearRing (OGC SF) |
| anneau extérieur, trou (*shell*, *hole*) | le premier anneau d'un polygone, et les autres | anneau extérieur, anneau intérieur (`ST_ExteriorRing`, `ST_InteriorRingN`) | anneaux extérieur et intérieurs de la frontière d'une surface (ISO 19107) ; anneau extérieur, anneau intérieur (OGC SF) |
| géométrie vide (*empty geometry*) | une géométrie sans position (`coordinates:[]`, ou une GeometryCollection sans membre) | géométrie vide (`ST_IsEmpty`) | géométrie vide (OGC SF `IsEmpty`) |
| couche (*layer*) | les lignes qui partagent un nom dans le champ `layer` des jeux de données préparés, en général un fichier source ou une table : les régions, les municipalités ; expliqué dans [Du GeoJSON à une couche](geospatial/geojson.md) | une table avec une colonne de géométrie | collection d'entités, jeu de données (ISO 19109) |
| entité (*feature*) | une ligne d'une couche : un identifiant `fid`, une géométrie et des attributs ; expliqué dans [Du GeoJSON à une couche](geospatial/geojson.md) | une ligne | entité (ISO 19109) |
| `fid`, `pid`, `tid` | l'identifiant d'une entité d'une couche (unique dans la couche), d'un point ou d'une géométrie en entrée, et d'un point d'une couche que parcourt `geo_knn` | clé primaire | identifiant d'entité |
| enregistrement, type nommé (*record*, *named type*) | une valeur record de SuperSQL ; un type auquel on donne un nom (`type Polygon = {…}`) : depuis la 2.0, `geo-types.spq` en déclare un par sorte de géométrie, ainsi que leur union `Geometry` (voir [Types nommés](super-sql/types.md#named-types)) | type composite | type d'entité (ISO 19109), pour un type nommé qui décrit des entités |

## Systèmes de référence et unités {#reference-systems-and-units}

| Terme | Sens dans ce livre | PostGIS | ISO/TC 211, OGC |
|---|---|---|---|
| SRID | le numéro d'un système de référence dans le registre EPSG ; les géométries n'en portent aucun, et `st_srid` renvoie 4326 par convention ; expliqué dans [Coordonnées et systèmes de référence](geospatial/coordinates.md#names-for-reference-systems-epsg-codes) | SRID | identifiant d'un système de référence de coordonnées |
| WGS 84, NAD83(SCRS) (*NAD83(CSRS)*) | les systèmes de référence des données GPS et des données officielles du Québec ; ils s'écartent d'environ 1,5 m au Québec, et la bibliothèque ne convertit pas de l'un à l'autre | les mêmes | référentiel géodésique (ISO 19111:2019 ; « datum géodésique » dans les éditions antérieures) |
| référentiel géodésique (*datum*) | le référentiel qui rattache les coordonnées à la Terre (WGS 84, NAD83(SCRS)) ; [st_transform](super-sql/functions/st_transform.md) le conserve | datum | référentiel géodésique |
| projection (*projection*) | la conversion de la longitude et de la latitude en coordonnées planes (Québec Lambert EPSG:32198, MTM, UTM) ; une géométrie dont une coordonnée dépasse 360 en valeur absolue est lue comme projetée ; expliqué dans [Coordonnées et systèmes de référence](geospatial/coordinates.md) | `ST_Transform` | projection cartographique ; conversion de coordonnées (ISO 19111), par opposition à une transformation de coordonnées, qui change de référentiel géodésique |
| degrés, mètres, mètres carrés (*degrees*, *metres*, *square metres*) | les unités : les positions en degrés, les distances et les longueurs en mètres, les superficies en mètres carrés, sur l'ellipsoïde WGS 84 ; sur des coordonnées projetées, les unités de la projection ; expliqué dans [Comprendre les distances, les superficies et les unités](geospatial/units.md) | les mêmes pour `geography` | — |

## Calcul {#computation}

| Terme | Sens dans ce livre | PostGIS | ISO/TC 211, OGC |
|---|---|---|---|
| planaire (*planar*) | calculé sur des coordonnées prises comme x et y dans un plan, par opposition à *géodésique* ; la liste des fonctions planaires est dans [Comprendre les distances, les superficies et les unités](geospatial/units.md) ; expliqué dans [Mesurer sur une Terre courbe](geospatial/measuring.md) | `geometry` | — |
| géodésique (*geodesic*) | calculé sur l'ellipsoïde WGS 84 : les distances (formule de Vincenty), les superficies (celle de Karney), voir [Géodésie](super-sql/functions/geo_geodesy.md) ; une géodésique est aussi le plus court chemin entre deux points sur l'ellipsoïde ; expliqué dans [Mesurer sur une Terre courbe](geospatial/measuring.md) | `geography` | — |
| arc de grand cercle (*great-circle arc*) | le plus court chemin sur une sphère, le modèle d'arête de `st_closestpoint` et de `st_linelocatepoint` | l'arête de `geography` | — |
| grille de 1e-7 degré (*grid of 1e-7 degree*) | les coordonnées entières des jeux de données préparés et des tests exacts : la longitude et la latitude en unités de 1e-7 degré, en `int64` (environ 1 cm) ; voir [Coordonnées sur la grille](super-sql/types.md#grid-coordinates) | — (GEOS calcule sur les nombres à virgule flottante double) | la résolution des coordonnées |
| exact (*exact*) | une réponse prouvée sur la grille de 1e-7 degré (tests d'orientation exacts sur des entiers), ou un résultat que les tests comparent à tous les cas, jamais une approximation | — | — |
| candidat, test exact (*candidate*, *exact test*) | les deux étapes d'une jointure spatiale : les paires dont les boîtes ou les cellules se rencontrent (les candidats), puis le test sur les géométries (voir [Joindre sur un prédicat spatial](joins.md)) ; expliqué dans [Boîtes, index et jointures spatiales](geospatial/boxes.md) | parcours d'index (`&&`), puis le prédicat | — |
| boîte englobante (*bounding box*) | le plus petit rectangle en longitude et en latitude qui contient toutes les positions : `{xmin, ymin, xmax, ymax}` de `geo_bbox`, ou les bornes `st_xmin` à `st_ymax` ; expliqué dans [Boîtes, index et jointures spatiales](geospatial/boxes.md) | `box2d`, `ST_XMin`… | enveloppe, rectangle englobant minimal |
| boîte englobante enregistrée (*stored bounding box*) | le membre `bbox` d'une géométrie, `[west, south, east, north]` (RFC 7946, section 5), écrit par `st_addbbox` et lu par les prédicats ; voir [La boîte englobante enregistrée](super-sql/functions/st_bbox.md#the-stored-bounding-box) | la boîte mise en cache dans une valeur `geometry` (`ST_AddBBox`) | — |
| enveloppe (*envelope*) | la boîte englobante sous forme de Polygon (`st_envelope`) ; expliqué dans [Construire des géométries](geospatial/building.md#shapes-that-enclose) | `ST_Envelope` | enveloppe (OGC SF) |
| frontière, intérieur, extérieur (*boundary*, *interior*, *exterior*) | les anneaux d'un polygone, le dedans sans les anneaux, et le reste du plan : les trois parties que compare la DE-9IM ; expliqué dans [Relations](geospatial/relations.md) | les mêmes | frontière, intérieur, extérieur (ISO 19107, OGC SF) |
| matrice DE-9IM (*DE-9IM matrix*) | les neuf caractères qui disent comment l'intérieur, la frontière et l'extérieur de deux géométries se rencontrent, dans l'ordre de `ST_Relate` (voir [Prédicats DE-9IM](super-sql/functions/geo9_predicates.md)) ; expliqué dans [Relations](geospatial/relations.md#the-de-9im-matrix-step-by-step) | `ST_Relate` | modèle à 9 intersections étendu aux dimensions (*Dimensionally Extended 9-Intersection Model*, OGC SF, ISO 19125-1) |
| prédicat (*predicate*) | un test qui renvoie un booléen sur deux géométries (`st_contains`, `geo9_touches`…) ; expliqué dans [Relations](geospatial/relations.md) | fonction de relation spatiale | relation spatiale (OGC SF) |
| valide (*valid*) | un polygone qui respecte les règles de l'OGC (anneaux fermés, aucun croisement, trous à l'intérieur de l'anneau extérieur…), telles que les vérifie [geo_validate](super-sql/operators/geo_validate.md) ; expliqué dans [Qualité des données](geospatial/quality.md#validity) | `ST_IsValid` | valide (OGC SF) |
| tolérance (*tolerance*) | une distance sous laquelle des positions ou des écarts sont traités comme égaux, donnée par l'appelant (simplification, alignement sur la grille), dans les unités qu'indique la fonction : des degrés, ou des mètres là où elle le précise ; expliqué dans [Qualité des données](geospatial/quality.md#fidelity-and-level-of-detail) | tolérance | — |
| précision, exactitude, résolution (*precision*, *accuracy*, *resolution*) | la précision : le nombre de chiffres avec lequel une valeur est écrite ; l'exactitude : la proximité d'une valeur avec la réalité ; la résolution : le plus petit pas que les données peuvent représenter (1e-7 degré sur la grille) ; les trois côte à côte dans [Précision](super-sql/types.md#precision) | précision (de la sortie) | exactitude de position (ISO 19157) ; résolution |

## SuperSQL et SuperDB {#supersql-and-superdb}

| Terme | Sens dans ce livre | PostGIS | ISO/TC 211, OGC |
|---|---|---|---|
| fonction scalaire (*scalar function*) | une fonction déclarée avec `fn` : une valeur en entrée, une valeur en sortie, utilisable dans n'importe quelle expression ; les fonctions `st_*` | fonction | — |
| opérateur de flux (*stream operator*) | une étape de pipeline déclarée avec `op` : un flux de lignes en entrée, un flux de lignes en sortie ; les opérateurs `geo_*` travaillent sur des couches entières | une requête ou une fonction qui renvoie un ensemble | — |
| opération en plusieurs étapes (*multi-step operation*) | un résultat calculé par plusieurs requêtes l'une après l'autre, chacune lisant les tables que la précédente a chargées (superposition, zone tampon, enveloppe concave), exécutées par un script pilote | un seul appel de fonction | — |
| script pilote (*driver script*) | un script shell sous `scripts/` qui exécute une opération en plusieurs étapes ou une tâche plus longue (géocodage, k-moyennes) avec une seule commande | — | — |
| base de données (*database*) | une base de données SuperDB, créée par `super db init`, dont les tables contiennent les couches et les jeux de données préparés (les anciennes versions de SuperDB l'appelaient un lac, et ses tables, des bassins) | base de données | — |
| jeux de données préparés (*prepared datasets*) | (aussi *tables préparées*) les tables que les opérateurs `geo_prepare*` chargent à partir d'une couche (`geo_bands`, `geo_boxes`…), lues par les opérateurs qui mettent des couches en relation ; voir [Préparer les couches](super-sql/preparer/index-spatial.md) | un index spatial | index spatial |
| carte de zones (*zone map*) | la plus petite et la plus grande valeur de chaque champ dans chaque trame d'un fichier BSUP, qui permet à un filtre de sauter des trames ; voir [L'indexation spatiale à la manière de l'ADM](spatial-indexing.md#zone-maps) | — (l'index BRIN est le plus proche) | — |
| clé spatiale (*spatial key*) | un nombre donné à chaque position par une courbe de remplissage (ordre Z ou de Morton, Hilbert, un geohash), de sorte qu'une couche triée selon cette clé est rangée région par région | `ST_GeoHash`, le regroupement d'une table selon son index | — |
| table de travail (*working table*) | une table chargée par une étape d'une recette pour la suivante (`geo9_contacts`) | une table temporaire | — |
| null, vide, erreur, absent (*null*, *empty*, *error*, *missing*) | null : aucune valeur ; vide : une géométrie sans position ; erreur : une [valeur d'erreur](https://superdb.org/super-sql/types/error.html) qui dit pourquoi une fonction n'a pas pu répondre ; absent : un champ qui ne figure pas dans un enregistrement (le lire donne l'erreur `"no such field"`, et non `null`) | `NULL`, géométrie vide, une exception | — |
