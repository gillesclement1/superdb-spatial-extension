# Les données géospatiales pour les développeurs SuperDB {#geospatial-for-superdb-developers}

Ce court parcours s'adresse aux développeurs qui connaissent SuperDB et SuperSQL, mais qui découvrent le domaine
géospatial. Chaque page présente une ou deux idées en quelques paragraphes, illustrées par une carte tirée de données
réelles et par la requête qui en produit les chiffres. Les pages de référence du livre supposent ces notions
acquises ; ce parcours les expose une fois pour toutes.

## Ce que sont les données spatiales {#what-spatial-data-is}

Certaines questions portent sur l'*endroit* où se trouvent les choses :
- Dans quelle municipalité se trouve cette adresse ?
- Quelles écoles se trouvent en zone inondable ?
- À quelle distance du parc le plus proche chaque école se trouve-t-elle ?

Les outils habituels de traitement des données ne savent pas y répondre. L'adresse ne porte pas la municipalité comme
une clé : la municipalité est une surface au sol, et « contenir » signifie que l'adresse se trouve à l'intérieur de
cette surface. « À quelle distance » ne se réduit pas non plus à la différence de deux nombres, car la réponse dépend de
la forme de la Terre. Pour répondre, les données doivent donc décrire des positions et des formes, et la requête doit
pouvoir opérer sur ces positions et ces formes.

Les données spatiales sont donc des enregistrements ordinaires (une école, une route, une municipalité) dotés d'un
champ supplémentaire, la *géométrie*, qui indique la position et la forme de l'objet. Trois types de géométries
suffisent dans la plupart des cas :
- un **point**, une seule position : une école, une adresse, une station météo ;
- une **ligne**, une suite de positions reliées bout à bout : une route, une rivière ;
- un **polygone**, une surface délimitée par une ligne qui se referme sur elle-même : une municipalité, un parc, une
  zone inondable.

Une position est une paire de nombres qui situe un point sur la Terre ; la première page du parcours précise lesquels.
Les autres notions en découlent.

## Le parcours {#the-path}

1. [Coordonnées et systèmes de référence](coordinates.md) : une position se compose de deux angles, la longitude puis
   la latitude ; un degré n'est pas un mètre ; une carte plane déforme la Terre courbe ; un code identifie le système
   de référence d'une coordonnée.
2. [Mesurer sur une Terre courbe](measuring.md) : mesurer sur la Terre courbe ou sur une carte plane ; pourquoi la
   ligne droite tracée sur une carte n'est pas le plus court chemin ; pourquoi une superficie dépend de l'endroit où on
   la mesure ; les unités des résultats.
3. [Comprendre les distances, les superficies et les unités](units.md) : la synthèse, question par question : quelle
   fonction, quel système, quelle unité, et dans quels cas la réponse peut induire en erreur.
4. [Les géométries comme valeurs de l'ADM](adm-values.md) : points, lignes et polygones écrits sous forme de valeurs
   SuperDB dont le type indique la nature de la géométrie ; les conditions de validité d'un polygone.
5. [Du GeoJSON à une couche](geojson.md) : Geometry, Feature et FeatureCollection, et la façon dont un fichier tiré
   d'un portail de données ouvertes se transforme en lignes.
6. [Relations](relations.md) : à l'intérieur, sur la frontière, à l'extérieur ; les prédicats spatiaux et leur sens ;
   la matrice DE-9IM, pas à pas.
7. [Rectangles englobants, index et jointures spatiales](boxes.md) : la jointure spatiale, une jointure ordinaire
   fondée sur une relation plutôt que sur une clé ; filtrer par rectangle englobant, puis affiner ; l'index spatial
   sous forme de tables.
8. [Construire des géométries](building.md) : un point pour représenter un polygone, les zones tampons, les
   superpositions spatiales, les formes englobantes.
9. [Qualité des données](quality.md) : structure, validité et fidélité ; couches généralisées, simplification et
   tolérance ; la précision des calculs.
10. [Étude de cas : écoles et zones inondables](case-study.md) : les idées du parcours appliquées à trois couches de
    données ouvertes du Québec, de la question de départ jusqu'aux limites de la réponse.

Certaines hypothèses changent le résultat quand elles sont fausses : l'ordre des coordonnées, le système de
référence, les unités, la validité d'un polygone, les paires de formes qu'un test accepte. Des encadrés intitulés
**Hypothèse clé** les signalent.

Le [Glossaire](../glossary.md) définit les termes du domaine et donne leurs équivalents PostGIS et ISO. Les cartes
sont produites par SuperDB au moyen de l'extension spatiale pour SuperDB, à partir des extraits du dossier `data/` ;
le script de chaque carte se trouve dans le dossier [`scripts/maps/`](../scripts/maps/card.spq).
