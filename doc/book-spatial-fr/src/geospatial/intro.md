# Le géospatial pour les développeurs SuperDB {#geospatial-for-superdb-developers}

Un parcours court pour les développeurs qui connaissent SuperDB et SuperSQL, mais pas le domaine géospatial.  Chaque
page explique une ou deux idées, en quelques paragraphes, avec une carte tirée de données réelles et une requête qui en
donne les chiffres.  Les pages de référence du livre tiennent ces idées pour acquises ; ce parcours les expose une fois.

## Ce que sont les données spatiales {#what-spatial-data-is}

Certaines questions portent sur l'*endroit* où sont les choses :
- Quelle municipalité contient cette adresse?
- Quelles écoles se trouvent en zone inondable?
- À quelle distance chaque école est-elle du parc le plus proche?

Les outils habituels du travail sur les données n'y répondent pas.  Une municipalité n'est pas une clé que porte une
adresse ; c'est une surface au sol, et « contient » veut dire que l'adresse tombe dans cette surface.  « À quelle
distance » n'est pas non plus la différence de deux nombres : la réponse dépend de la forme de la Terre.  Pour
répondre, les données doivent décrire des positions et des formes, et la requête doit raisonner sur elles.

Voilà ce que sont les données spatiales : des enregistrements ordinaires (une école, une route, une municipalité) avec
un champ de plus qui dit où se trouve la chose et quelle forme elle a, sa *géométrie*.  Trois formes couvrent presque
tout :
- un **point**, une seule position : une école, une adresse, une station météo ;
- une **ligne**, une suite de positions reliées bout à bout : une route, une rivière ;
- un **polygone**, une surface entourée d'une ligne qui se referme sur elle-même : une municipalité, un parc, une zone
  inondable.

Une position est une paire de nombres qui place un point sur la Terre ; la première page explique lesquels.  Le reste
en découle.

## Le parcours {#the-path}

1. [Coordonnées et systèmes de référence](coordinates.md) : une position, ce sont deux angles, la longitude puis la
   latitude ; les degrés ne sont pas des mètres ; une carte plane déforme la Terre courbe, et un code nomme le système
   d'une coordonnée.
2. [Mesurer sur une Terre courbe](measuring.md) : mesurer sur la Terre courbe ou sur une carte plane ; pourquoi la
   ligne droite d'une carte n'est pas le plus court chemin ; comment une superficie dépend de l'endroit où on la
   mesure ; les unités des résultats.
3. [Comprendre les distances, les superficies et les unités](units.md) : le résumé, question par question : quelle
   fonction, quel système, quelle unité, et quand la réponse peut tromper.
4. [Les géométries comme valeurs de l'ADM](adm-values.md) : points, lignes et polygones écrits comme valeurs SuperDB,
   dont le type dit le genre ; ce qui rend un polygone valide.
5. [Du GeoJSON à une couche](geojson.md) : Geometry, Feature et FeatureCollection, et comment un fichier d'un portail
   de données ouvertes devient des lignes.
6. [Relations](relations.md) : dedans, sur la frontière, dehors ; les prédicats en mots simples ; la matrice DE-9IM,
   pas à pas.
7. [Boîtes, index et jointures spatiales](boxes.md) : la jointure spatiale comme jointure ordinaire sur une relation
   plutôt que sur une clé ; filtrer par boîte, puis affiner ; l'index comme tables.
8. [Construire des géométries](building.md) : un point qui représente un polygone, zones tampons, superpositions,
   formes englobantes.
9. [Qualité des données](quality.md) : structure, validité et fidélité ; couches généralisées, simplification et
   tolérance ; la précision des calculs.
10. [Étude de cas : écoles et zones inondables](case-study.md) : les idées du parcours sur trois couches de données
    ouvertes du Québec, de la question jusqu'à ce que la réponse ne dit pas.

Les hypothèses qui changent un résultat quand elles sont fausses (l'ordre des coordonnées, le système de référence, les
unités, la validité d'un polygone, les paires de formes que prend un test) sont mises à part dans des encadrés
intitulés **Hypothèse clé**, pour qu'on puisse les retrouver.

Les mots du domaine sont dans le [Glossaire](../glossary.md), avec leurs équivalents PostGIS et ISO.  Les cartes sont
dessinées par SuperDB avec l'extension, à partir des extraits de `data/` ; le script de chaque carte se trouve sous
[`scripts/maps/`](../scripts/maps/card.spq).
