# Lexique anglais-français

Ce lexique fixe les mots de la version française du livre. Il suit la terminologie des normes ISO/TC 211 dans leur
version française (ISO 19107 schéma spatial, ISO 19109 schéma d'application, ISO 19111 référencement par coordonnées,
ISO 19157 qualité des données) et le [Grand dictionnaire terminologique](https://vitrine.oqlf.gouv.qc.ca/) de l'Office
québécois de la langue française. Le sens de chaque terme dans le livre est donné au [Glossaire](glossary.md).

Le code ne se traduit pas : les noms de fonctions, d'opérateurs, de types et de champs, les valeurs de `type` du GeoJSON
(`Point`, `LineString`, `Polygon`…) et les sorties de commandes restent tels quels.

## Données

| Anglais | Français | Remarque |
|---|---|---|
| geometry | géométrie | objet géométrique (ISO 19107) |
| Point, LineString, Polygon, MultiPoint, MultiLineString, MultiPolygon, GeometryCollection | inchangés | noms de types ; en prose : point, ligne, polygone, multipoint, multiligne, multipolygone, collection de géométries |
| line, polyline | ligne, polyligne | |
| position | position | *direct position* : position directe (ISO 19107) |
| coordinates | coordonnées | |
| vertex | sommet | |
| edge | arête | |
| segment, line segment | segment | |
| ring | anneau | *LinearRing* reste en anglais |
| shell, hole | anneau extérieur, trou | *interior ring* : anneau intérieur |
| empty geometry | géométrie vide | |
| layer | couche | |
| feature | entité géographique | ISO 19109 ; « entité » seul une fois le terme introduit |
| feature collection, dataset | collection d'entités, jeu de données | |
| spatial data, geospatial data | données spatiales, données géospatiales | |
| attribute | attribut | |
| record | enregistrement | valeur record de SuperSQL |
| field | champ | |
| row, column | ligne, colonne | |
| named type | type nommé | |
| typed form, GeoJSON form | forme typée, forme GeoJSON | |
| identifier | identifiant | |
| `fid`, `pid`, `tid` | inchangés | noms de champs : identifiants d'entité, de point, de point cible |

## Systèmes de référence et unités

| Anglais | Français | Remarque |
|---|---|---|
| coordinate reference system (CRS) | système de référence de coordonnées (SRC) | ISO 19111 |
| reference system | système de référence | |
| datum, geodetic reference frame | référentiel géodésique | *datum* dans les anciennes éditions d'ISO 19111 |
| ellipsoid | ellipsoïde | |
| projection, map projection | projection, projection cartographique | |
| projected coordinates | coordonnées projetées | |
| coordinate conversion, coordinate transformation | conversion de coordonnées, transformation de coordonnées | la transformation change de référentiel |
| longitude, latitude, altitude | longitude, latitude, altitude | |
| degree, metre, square metre | degré, mètre, mètre carré | |
| area | superficie | *area* d'une géométrie ; *aire* en contexte mathématique |
| length, perimeter | longueur, périmètre | |
| EPSG code, SRID | code EPSG, SRID | |
| WGS 84, NAD83(CSRS) | WGS 84, NAD83(SCRS) | SCRS : Système canadien de référence spatiale |

## Calcul

| Anglais | Français | Remarque |
|---|---|---|
| planar | planaire | calcul sur x et y dans un plan |
| geodesic | géodésique | adjectif et nom |
| great-circle arc | arc de grand cercle | |
| grid of 1e-7 degree | grille de 1e-7 degré | |
| exact, exact test | exact, test exact | |
| candidate | candidat | paire candidate |
| bounding box | rectangle englobant | *minimum bounding rectangle* ; « boîte » ne subsiste que dans un nom de fonction ou de champ |
| stored bounding box | rectangle englobant enregistré | le membre `bbox` |
| extent (of a layer) | emprise | l'étendue couverte par une couche ; *rectangle englobant* pour une géométrie |
| bounds (xmin, ymin, xmax, ymax) | bornes | borne ouest, sud, est, nord ; pas *limites* |
| envelope | enveloppe | OGC SF |
| convex hull, concave hull | enveloppe convexe, enveloppe concave | |
| boundary, interior, exterior | frontière, intérieur, extérieur | ISO 19107 |
| DE-9IM matrix | matrice DE-9IM | |
| predicate, spatial predicate | prédicat, prédicat spatial | |
| spatial relation | relation spatiale | |
| contains, within, intersects, touches, crosses, overlaps, disjoint | contient, est dans, intersecte, touche, croise, chevauche, disjoint | en prose seulement |
| valid, validity | valide, validité | |
| tolerance | tolérance | |
| precision, accuracy, resolution | précision, exactitude, résolution | *positional accuracy* : exactitude de position (ISO 19157) |
| buffer | zone tampon | l'opérateur reste `geo_buffer` |
| overlay | superposition spatiale | l'opérateur reste `geo_overlay` |
| union, intersection, difference | union, intersection, différence | |
| centroid | centroïde | |
| simplify, simplification | simplifier, simplification | |
| snap | aligner (sur la grille) | |
| clip | découper | |
| tessellation | pavage | |
| hexagonal bins | hexagones de regroupement | |
| Voronoi diagram, Delaunay triangulation | diagramme de Voronoï, triangulation de Delaunay | |
| geocoding | géocodage | |
| linear referencing | référencement linéaire | |
| azimuth | azimut | |
| winding (of a ring) | sens de parcours | sens horaire, sens antihoraire |
| standard parallels | parallèles standards | |
| false easting, false northing | fausse abscisse, fausse ordonnée | |
| authalic sphere | sphère authalique | |
| rasterization, scanline | conversion en mode matriciel, ligne de balayage | |
| noding, snap rounding | découpage aux nœuds, arrondi par alignement | |
| sliver, gap, bow tie | languette, interstice, nœud papillon | |
| directory | dossier | |
| self-intersecting | qui se recoupe | plutôt que *s'auto-intersecte* |
| winding number, even-odd rule | nombre d'enroulement, règle pair-impair | |
| blade (of a split) | lame | `spatial.split_geom` |
| rhumb line | loxodromie | ligne de cap constant |
| foreign member | membre étranger | RFC 7946 |
| coverage | couverture | couche de polygones qui partagent leurs frontières |
| generalize, generalization | généraliser, généralisation | d'une couche |
| hot pixel | pixel chaud | arrondi par alignement |

## Jointures et index

| Anglais | Français | Remarque |
|---|---|---|
| spatial join | jointure spatiale | |
| spatial index | index spatial | |
| query planner | planificateur de requêtes | |
| nested loop, hash join | boucle imbriquée, jointure par hachage | |
| short-circuit evaluation | évaluation en court-circuit | |
| pointer jumping | saut de pointeurs | |
| connected component | composante connexe | |
| prepared datasets, prepared tables | jeux de données préparés, tables préparées | |
| zone map | *zone map* | terme gardé en anglais : aucun équivalent établi, et « carte » prêterait à confusion dans un livre de cartographie |
| spatial key | clé spatiale | |
| space-filling curve | courbe de remplissage | Z-order : ordre Z ; Hilbert, geohash inchangés |
| frame (of a BSUP file) | trame | |
| working table | table de travail | |
| nearest neighbours | plus proches voisins | |
| core point, noise | point central, bruit | DBSCAN |
| cluster, clustering | grappe, regroupement | |

## SuperSQL et SuperDB

| Anglais | Français | Remarque |
|---|---|---|
| library | bibliothèque | |
| reader, writer (of a format) | lecteur, module d'écriture | « écrivain » désigne une personne : jamais pour un writer |
| user-defined function | fonction définie par l'utilisateur | |
| fork (of a repository) | dépôt dérivé | *fork* entre parenthèses à la première mention |
| issue | signalement | *issue* entre parenthèses à la première mention |
| the SuperDB spatial extension | l'extension spatiale pour SuperDB | titre du livre ; jamais « l'extension spatiale de SuperDB » ; ensuite « l'extension » |
| scalar function | fonction scalaire | |
| stream operator | opérateur de flux | |
| stream | flux | |
| pipeline | pipeline de traitement | « pipeline » seul une fois le terme introduit |
| vectorized execution | exécution vectorisée | |
| pipe, pipeline stage | pipeline, étape du pipeline | |
| query | requête | |
| multi-step operation | opération en plusieurs étapes | |
| driver script | script de pilotage | |
| database | base de données | |
| lake, pool | lac, bassin | anciens noms SuperDB |
| null, empty, error, missing | null, vide, erreur, absent | |
| error value | valeur d'erreur | |
| release, version | version | *release build* : compilation officielle |
| benchmark | banc d'essai | |
| throughput, latency | débit, latence | |
| speed-up | accélération | |
| thread | fil d'exécution | |
| peak memory | mémoire de pointe | |
| TL;DR | En bref | |
| Boundaries (map credit) | Limites administratives | crédits des cartes |
| Getting Started | Premiers pas | |

## Statistique spatiale

| Anglais | Français | Remarque |
|---|---|---|
| spatial statistics | statistique spatiale | |
| spatial weights | pondérations spatiales | matrice de pondérations spatiales |
| spatial lag | décalage spatial | |
| rook contiguity, queen contiguity | contiguïté de type tour, contiguïté de type reine | |
| row-standardised | standardisé par ligne | |
| join count | comptage des jointures | |
| conditional permutation | permutation conditionnelle | |
| folded p-value | valeur p repliée | |
| z-score | cote z | |
| edge correction | correction des effets de bord | |
| window (of a point pattern) | fenêtre | |
| kriging variance | variance de krigeage | |
| cross-validation | validation croisée | |
| kurtosis | coefficient d'aplatissement | |
| hat matrix | matrice chapeau | |
| bisquare kernel | noyau bicarré | |
| cutoff distance | distance de coupure | |
| tie | égalité | |
| spatial autocorrelation | autocorrélation spatiale | |
| hot spot, cold spot | point chaud, point froid | |
| emerging hot spot | point chaud émergent | |
| point pattern | semis de points | |
| kernel density estimation | estimation de densité par noyau | |
| bandwidth | largeur de bande | |
| inverse distance weighting | pondération par l'inverse de la distance | |
| kriging, variogram | krigeage, variogramme | |
| thin-plate spline | spline de plaque mince | |
| geographically weighted regression | régression géographiquement pondérée | |
| permutation test | test par permutation | |
| p-value | valeur p | |
| relative risk | risque relatif | |
| chi-squared distribution | loi du khi-deux | |
| standard deviational ellipse, mean centre, standard distance | ellipse de l'écart type, centre moyen, distance standard | |
| nugget, sill, range | effet de pépite, palier, portée | les champs `nugget`, `psill`, `range` restent en code |
| intercept, standard errors | ordonnée à l'origine, erreurs types | |
| leave-one-out | validation croisée par exclusion | |
| one-sided, two-sided | unilatéral, bilatéral | |
| outlier | valeur aberrante | |
| complete spatial randomness | hasard spatial complet | |
| empirical Bayes rate | taux bayésien empirique | |

## Rubriques du livre

| Anglais | Français | Remarque |
|---|---|---|
| At a glance | En un coup d'œil | tableau de tête des pages de référence |
| Input / Output, Units, Coordinate assumption, Edge cases, Limits, Related | Entrée / Sortie, Unités, Hypothèse sur les coordonnées, Cas limites, Limites, Voir aussi | rubriques de ce tableau |
| Key assumption | Hypothèse clé | encadré |
| Kind (operator, function, multi-step) | Genre (opérateur, fonction, plusieurs étapes) | colonne des tableaux d'entrées |
| What it does, What it answers | Rôle, Questions traitées | colonnes des tableaux d'entrées |
| Speed at scale | Performances à grande échelle | renvoi aux Bancs d'essai |
| How the map is made | Construction de la carte | paragraphe sous chaque carte |
| New, Changed, Improved, Fixed | Nouveau, Modifié, Amélioré, Corrigé | journal des changements |
| Synopsis : input, output, loads | Synopsis : entrée, sortie, charge | étiquettes des blocs Synopsis, traduites ; les arguments restent en code |
