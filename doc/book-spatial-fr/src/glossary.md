# Glossaire {#glossary}

Ce glossaire définit les termes du livre au sens où le livre les emploie. Quand le livre reprend le vocabulaire de
PostGIS (noms de fonctions, types de géométries, SRID, enveloppe, geography…), il le conserve tel quel, car PostGIS
fait figure de norme de fait du SQL spatial. Les termes des normes ISO/TC 211 (ISO 19107 schéma spatial, ISO 19109
schéma d'application, ISO 19111 référencement par coordonnées, ISO 19157 qualité des données) et d'OGC Simple
Features (ISO 19125) figurent comme synonymes : le lecteur qui les connaît retrouve ainsi le mot du livre.

La plupart des termes sont d'abord présentés, avec une carte ou un exemple, dans une page de
[Les données géospatiales pour les développeurs SuperDB](geospatial/intro.md) ; chaque ligne indique laquelle.

## Données {#data}

| Terme | Sens dans ce livre | PostGIS | ISO/TC 211, OGC |
|---|---|---|---|
| géométrie (*geometry*) | valeur qui décrit la position et la forme d'un objet, sous l'une de deux formes : un objet géométrique [GeoJSON](https://datatracker.ietf.org/doc/html/rfc7946), c'est-à-dire un enregistrement formé d'une chaîne `type` et de ses `coordinates` ; ou la forme typée, qui range les mêmes coordonnées dans une valeur du type nommé de sa sorte (`Polygon`…) ; présentée dans [Les géométries comme valeurs de l'ADM](geospatial/adm-values.md) | valeur de type `geometry` ou `geography` | objet géométrique (ISO 19107) ; géométrie (OGC SF) |
| Point, LineString, Polygon, MultiPoint, MultiLineString, MultiPolygon, GeometryCollection | les sept sortes de géométries : la chaîne `type` de la forme GeoJSON, ou le type nommé de la forme typée ; présentées dans [Les géométries comme valeurs de l'ADM](geospatial/adm-values.md) | mêmes noms (`ST_GeometryType` ajoute le préfixe `ST_`) | mêmes noms dans OGC SF ; point, courbe, surface et agrégats dans ISO 19107 |
| position (*position*) | tableau de deux nombres : la longitude, puis la latitude, en degrés (un troisième nombre, l'altitude, est permis) ; présentée dans [Coordonnées et systèmes de référence](geospatial/coordinates.md) | coordonnées d'un point | position directe (ISO 19107) ; n-uplet de coordonnées (ISO 19111) |
| sommet (*vertex*) | position d'une ligne ou d'un anneau | sommet, point | point de contrôle d'une ligne (ISO 19107) |
| arête (*edge*) | portion d'une ligne ou d'un anneau comprise entre deux positions consécutives ; son tracé entre elles (droit en longitude et en latitude, arc de grand cercle ou géodésique) dépend de la fonction, voir [Mesures](super-sql/functions/st_measures.md) | segment | segment de droite (ISO 19107, OGC SF) |
| segment (*segment*) | portion droite en longitude et en latitude : une arête telle que la voient les prédicats planaires, ou un morceau d'arête découpé par une opération | segment | segment de droite |
| anneau (*ring*) | LineString fermée qui délimite un polygone, dont la première et la dernière position sont égales ; présenté dans [Les géométries comme valeurs de l'ADM](geospatial/adm-values.md) | anneau | anneau (ISO 19107) ; LinearRing (OGC SF) |
| anneau extérieur, trou (*shell*, *hole*) | le premier anneau d'un polygone, et les anneaux suivants | anneau extérieur, anneau intérieur (`ST_ExteriorRing`, `ST_InteriorRingN`) | anneaux extérieur et intérieurs de la frontière d'une surface (ISO 19107) ; anneau extérieur, anneau intérieur (OGC SF) |
| géométrie vide (*empty geometry*) | géométrie sans aucune position (`coordinates:[]`, ou GeometryCollection sans membre) | géométrie vide (`ST_IsEmpty`) | géométrie vide (OGC SF `IsEmpty`) |
| couche (*layer*) | lignes qui partagent le même nom dans le champ `layer` des jeux de données préparés ; il s'agit en général d'un fichier source ou d'une table : les régions, les municipalités ; présentée dans [Du GeoJSON à une couche](geospatial/geojson.md) | table dotée d'une colonne de géométrie | collection d'entités, jeu de données (ISO 19109) |
| entité (*feature*) | ligne d'une couche, formée d'un identifiant `fid`, d'une géométrie et d'attributs ; présentée dans [Du GeoJSON à une couche](geospatial/geojson.md) | ligne | entité (ISO 19109) |
| `fid`, `pid`, `tid` | identifiants : d'une entité dans sa couche (unique dans la couche), d'un point ou d'une géométrie en entrée, et d'un point de la couche que parcourt `geo_knn` | clé primaire | identifiant d'entité |
| enregistrement, type nommé (*record*, *named type*) | valeur record de SuperSQL ; type auquel on attribue un nom (`type Polygon = {…}`). Depuis la 2.0, `geo-types.spq` en déclare un pour chaque sorte de géométrie, ainsi que leur union `Geometry` (voir [Types nommés](super-sql/types.md#named-types)) | type composite | type d'entité (ISO 19109), pour un type nommé qui décrit des entités |

## Systèmes de référence et unités {#reference-systems-and-units}

| Terme | Sens dans ce livre | PostGIS | ISO/TC 211, OGC |
|---|---|---|---|
| SRID | numéro d'un système de référence dans le registre EPSG ; les géométries n'en portent aucun, et `st_srid` renvoie 4326 par convention ; présenté dans [Coordonnées et systèmes de référence](geospatial/coordinates.md#names-for-reference-systems-epsg-codes) | SRID | identifiant d'un système de référence de coordonnées |
| WGS 84, NAD83(SCRS) (*NAD83(CSRS)*) | systèmes de référence des données GPS et des données officielles du Québec ; au Québec, ils s'écartent d'environ 1,5 m, et la bibliothèque ne convertit pas de l'un à l'autre | mêmes noms | référentiel géodésique (ISO 19111:2019 ; « datum géodésique » dans les éditions antérieures) |
| référentiel géodésique (*datum*) | référentiel qui rattache les coordonnées à la Terre (WGS 84, NAD83(SCRS)) ; [st_transform](super-sql/functions/st_transform.md) le conserve | datum | référentiel géodésique |
| projection (*projection*) | conversion de la longitude et de la latitude en coordonnées planes (Québec Lambert EPSG:32198, MTM, UTM) ; une géométrie dont une coordonnée dépasse 360 en valeur absolue est considérée comme projetée ; présentée dans [Coordonnées et systèmes de référence](geospatial/coordinates.md) | `ST_Transform` | projection cartographique ; conversion de coordonnées (ISO 19111), par opposition à la transformation de coordonnées, qui change de référentiel géodésique |
| degrés, mètres, mètres carrés (*degrees*, *metres*, *square metres*) | unités employées : les positions en degrés, les distances et les longueurs en mètres, les superficies en mètres carrés, sur l'ellipsoïde WGS 84 ; sur des coordonnées projetées, les unités de la projection ; présentées dans [Comprendre les distances, les superficies et les unités](geospatial/units.md) | mêmes unités pour `geography` | — |

## Calcul {#computation}

| Terme | Sens dans ce livre | PostGIS | ISO/TC 211, OGC |
|---|---|---|---|
| planaire (*planar*) | se dit d'un calcul qui traite les coordonnées comme des x et des y dans un plan, par opposition à *géodésique* ; [Comprendre les distances, les superficies et les unités](geospatial/units.md) dresse la liste des fonctions planaires ; présenté dans [Mesurer sur une Terre courbe](geospatial/measuring.md) | `geometry` | — |
| géodésique (*geodesic*) | se dit d'un calcul fait sur l'ellipsoïde WGS 84 : les distances (formule de Vincenty), les superficies (formule de Karney), voir [Géodésie](super-sql/functions/geo_geodesy.md) ; comme nom, une géodésique est aussi le plus court chemin entre deux points de l'ellipsoïde ; présenté dans [Mesurer sur une Terre courbe](geospatial/measuring.md) | `geography` | — |
| arc de grand cercle (*great-circle arc*) | plus court chemin sur une sphère ; c'est le modèle d'arête de `st_closestpoint` et de `st_linelocatepoint` | arête de `geography` | — |
| grille de 1e-7 degré (*grid of 1e-7 degree*) | coordonnées entières des jeux de données préparés et des tests exacts : la longitude et la latitude en unités de 1e-7 degré, stockées en `int64` (environ 1 cm) ; voir [Coordonnées sur la grille](super-sql/types.md#grid-coordinates) | — (GEOS calcule en virgule flottante double précision) | résolution des coordonnées |
| exact (*exact*) | se dit d'une réponse prouvée sur la grille de 1e-7 degré (tests d'orientation exacts sur des entiers), ou d'un résultat que les tests vérifient dans tous les cas ; jamais d'une approximation | — | — |
| candidat, test exact (*candidate*, *exact test*) | les deux étapes d'une jointure spatiale : d'abord les paires dont les boîtes ou les cellules se rencontrent (les candidats), puis le test sur les géométries elles-mêmes (voir [Joindre sur un prédicat spatial](joins.md)) ; présentés dans [Boîtes, index et jointures spatiales](geospatial/boxes.md) | parcours d'index (`&&`), puis prédicat | — |
| boîte englobante (*bounding box*) | plus petit rectangle, en longitude et en latitude, qui contient toutes les positions : le `{xmin, ymin, xmax, ymax}` de `geo_bbox`, ou les bornes `st_xmin` à `st_ymax` ; présentée dans [Boîtes, index et jointures spatiales](geospatial/boxes.md) | `box2d`, `ST_XMin`… | enveloppe, rectangle englobant minimal |
| boîte englobante enregistrée (*stored bounding box*) | membre `bbox` d'une géométrie, `[west, south, east, north]` (RFC 7946, section 5), qu'écrit `st_addbbox` et que lisent les prédicats ; voir [La boîte englobante enregistrée](super-sql/functions/st_bbox.md#the-stored-bounding-box) | boîte mise en cache dans une valeur `geometry` (`ST_AddBBox`) | — |
| enveloppe (*envelope*) | boîte englobante sous forme de Polygon (`st_envelope`) ; présentée dans [Construire des géométries](geospatial/building.md#shapes-that-enclose) | `ST_Envelope` | enveloppe (OGC SF) |
| frontière, intérieur, extérieur (*boundary*, *interior*, *exterior*) | les anneaux d'un polygone, l'espace qu'ils enferment (anneaux exclus), et le reste du plan : ce sont les trois parties que compare la DE-9IM ; présentés dans [Relations](geospatial/relations.md) | mêmes termes | frontière, intérieur, extérieur (ISO 19107, OGC SF) |
| matrice DE-9IM (*DE-9IM matrix*) | les neuf caractères qui décrivent comment l'intérieur, la frontière et l'extérieur de deux géométries se rencontrent, dans l'ordre de `ST_Relate` (voir [Prédicats DE-9IM](super-sql/functions/geo9_predicates.md)) ; présentée dans [Relations](geospatial/relations.md#the-de-9im-matrix-step-by-step) | `ST_Relate` | modèle à 9 intersections étendu aux dimensions (*Dimensionally Extended 9-Intersection Model*, OGC SF, ISO 19125-1) |
| prédicat (*predicate*) | test qui renvoie un booléen sur deux géométries (`st_contains`, `geo9_touches`…) ; présenté dans [Relations](geospatial/relations.md) | fonction de relation spatiale | relation spatiale (OGC SF) |
| valide (*valid*) | se dit d'un polygone qui respecte les règles de l'OGC (anneaux fermés, aucun croisement, trous à l'intérieur de l'anneau extérieur…), telles que les vérifie [geo_validate](super-sql/operators/geo_validate.md) ; présenté dans [Qualité des données](geospatial/quality.md#validity) | `ST_IsValid` | valide (OGC SF) |
| tolérance (*tolerance*) | distance, fixée par l'appelant, en deçà de laquelle des positions ou des écarts sont tenus pour égaux (simplification, alignement sur la grille) ; elle s'exprime dans l'unité qu'indique la fonction : en degrés, ou en mètres quand la fonction le précise ; présentée dans [Qualité des données](geospatial/quality.md#fidelity-and-level-of-detail) | tolérance | — |
| précision, exactitude, résolution (*precision*, *accuracy*, *resolution*) | la précision : le nombre de chiffres avec lequel on écrit une valeur ; l'exactitude : l'écart entre une valeur et la réalité ; la résolution : le plus petit pas que les données peuvent représenter (1e-7 degré sur la grille) ; la page [Précision](super-sql/types.md#precision) les compare | précision (de la sortie) | exactitude de position (ISO 19157) ; résolution |

## SuperSQL et SuperDB {#supersql-and-superdb}

| Terme | Sens dans ce livre | PostGIS | ISO/TC 211, OGC |
|---|---|---|---|
| fonction scalaire (*scalar function*) | fonction déclarée avec `fn` : elle reçoit une valeur et en renvoie une, et s'emploie dans n'importe quelle expression ; ce sont les fonctions `st_*` | fonction | — |
| opérateur de flux (*stream operator*) | étape de pipeline déclarée avec `op` : elle reçoit un flux de lignes et en produit un autre ; les opérateurs `geo_*` traitent des couches entières | requête, ou fonction qui renvoie un ensemble | — |
| opération en plusieurs étapes (*multi-step operation*) | résultat calculé par plusieurs requêtes successives, dont chacune lit les tables chargées par la précédente (superposition, zone tampon, enveloppe concave) ; un script pilote les exécute | un seul appel de fonction | — |
| script pilote (*driver script*) | script shell rangé sous `scripts/`, qui exécute d'une seule commande une opération en plusieurs étapes ou une tâche plus longue (géocodage, k-moyennes) | — | — |
| base de données (*database*) | base de données SuperDB créée par `super db init`, dont les tables contiennent les couches et les jeux de données préparés (les anciennes versions de SuperDB l'appelaient un lac, et ses tables, des bassins) | base de données | — |
| jeux de données préparés (*prepared datasets*) | (aussi appelés *tables préparées*) tables que les opérateurs `geo_prepare*` chargent à partir d'une couche (`geo_bands`, `geo_boxes`…) et que lisent les opérateurs qui mettent des couches en relation ; voir [Préparer les couches](super-sql/preparer/index-spatial.md) | index spatial | index spatial |
| carte de zones (*zone map*) | plus petite et plus grande valeur de chaque champ dans chaque trame d'un fichier BSUP ; elle permet à un filtre de sauter des trames entières ; voir [L'indexation spatiale à la manière de l'ADM](spatial-indexing.md#zone-maps) | — (l'index BRIN s'en rapproche le plus) | — |
| clé spatiale (*spatial key*) | nombre qu'une courbe de remplissage (ordre Z ou de Morton, Hilbert, geohash) attribue à chaque position, de sorte qu'une couche triée selon cette clé se trouve rangée région par région | `ST_GeoHash`, regroupement d'une table selon son index | — |
| table de travail (*working table*) | table qu'une étape d'une recette charge pour l'étape suivante (`geo9_contacts`) | table temporaire | — |
| null, vide, erreur, absent (*null*, *empty*, *error*, *missing*) | null : aucune valeur ; vide : géométrie sans position ; erreur : [valeur d'erreur](https://superdb.org/super-sql/types/error.html) qui explique pourquoi une fonction n'a pas pu répondre ; absent : champ qui ne figure pas dans un enregistrement (le lire donne l'erreur `"no such field"`, et non `null`) | `NULL`, géométrie vide, exception | — |
