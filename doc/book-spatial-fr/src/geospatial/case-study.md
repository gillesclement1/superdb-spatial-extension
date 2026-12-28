# Étude de cas : écoles et zones inondables {#case-study-schools-and-flood-zones}

**La question.** Autour de Maniwaki, dans la MRC de La Vallée-de-la-Gatineau, quelles écoles se trouvent en zone
inondable, ou près d'une telle zone ? La réponse s'appuie sur trois couches de données ouvertes du Québec,
publiées sur Données Québec, et applique successivement les notions des pages précédentes : les couches considérées
comme des ensembles de lignes, une jointure sur une relation plutôt que sur une clé, une distance en mètres, une superficie calculée sur
l'ellipsoïde. Les extraits se trouvent dans le dossier `data/` du dépôt, et les requêtes ci-dessous les lisent
directement.

## Les trois couches {#the-three-layers}

- **Municipalités** : les limites municipales issues des *Découpages administratifs* (SDA), une ligne par
  municipalité, `{fid, code, name, mrc, geometry}` ;
- **Écoles** : la *Localisation des établissements d'enseignement*, une ligne par école et par ordre d'enseignement,
  `{lon, lat, level}`. La position y figure sous forme de deux nombres, et non encore d'une géométrie ;
- **Zones inondables** : la *Base de données des zones à risque d'inondation* (BDZI), une ligne par catégorie de zone,
  chacune sous forme de MultiPolygon : `0-20 years` (inondée en moyenne une fois en 20 ans, ou plus souvent) et
  `20-100 years` (moins souvent, mais au moins une fois en 100 ans en moyenne).

La requête suivante affiche le genre de géométrie et la superficie de chaque zone inondable :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  values {zone, kind:geo_kind(geometry), km2:round(st_area(geometry) / 1e4) / 100}" ../../../../data/bdzi/maniwaki.jsonl
```
```mdtest-output
{zone:"0-20 years",kind:"MultiPolygon",km2:5.97}
{zone:"20-100 years",kind:"MultiPolygon",km2:2.82}
```

`st_area` donne des mètres carrés mesurés sur l'ellipsoïde ; la division par 1e6 donne des km²
([Comprendre les distances, les superficies et les unités](units.md)). L'extrait est généralisé (voir
[Qualité des données](quality.md#fidelity-and-level-of-detail)) : il ne s'agit pas de la carte réglementaire
officielle, et les superficies sont celles du tracé généralisé.

## Quelle municipalité contient chaque école ? {#which-municipality-holds-each-school}

Les écoles ne portent aucun code de municipalité : seule leur position permet de les y rattacher. Il faut donc une jointure dont
la condition est une relation, `st_contains(municipality, school)` ([Rectangles englobants, index et jointures spatiales](boxes.md)) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  from '../../../../data/meq/maniwaki.jsonl'
  | join (from '../../../../data/sda/maniwaki.jsonl') as {school, m}
      on st_contains(m.geometry, st_point(school.lon, school.lat))
  | aggregate schools:=count() by municipality:=m.name
  | sort -r schools, municipality"
```
```mdtest-output
{municipality:"Maniwaki",schools:13}
{municipality:"Sainte-Thérèse-de-la-Gatineau",schools:1}
{municipality:"Déléage",schools:1}
```

Chacune des quinze lignes se trouve dans une municipalité. Avec 15 points et 11 polygones, une boucle imbriquée suffit.
Pour une couche de milliers de points, préparez plutôt les municipalités et employez
[geo_locate](../super-sql/operators/geo_locate.md) ([Joindre sur un prédicat spatial](../joins.md)).

## Quelles écoles se trouvent en zone inondable, ou à proximité ? {#which-schools-lie-in-a-flood-zone-or-near-one}

La requête combine deux relations : dans une zone (`st_contains`), ou à moins de 100 m d'une zone (`st_dwithin`, en
mètres sur l'ellipsoïde). Elle teste chaque école par rapport aux deux zones, et ne compte chaque école qu'une fois, d'après
sa position et son ordre d'enseignement, comme sur la carte ci-dessous (plusieurs programmes d'un même ordre peuvent
partager un bâtiment) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  from '../../../../data/meq/maniwaki.jsonl'
  | join (from '../../../../data/bdzi/maniwaki.jsonl') as {school, zone} on true
  | aggregate inside:=or(st_contains(zone.geometry, st_point(school.lon, school.lat))),
              near:=or(st_dwithin(zone.geometry, st_point(school.lon, school.lat), 100.0))
      by lon:=school.lon, lat:=school.lat, level:=school.level
  | aggregate schools:=count() by class:=inside ? '1. in a flood zone' : near ? '2. within 100 m of one' : '3. farther'
  | sort class"
```
```mdtest-output
{class:"1. in a flood zone",schools:5}
{class:"2. within 100 m of one",schools:3}
{class:"3. farther",schools:6}
```

![Carte de Maniwaki : les zones inondables de la BDZI (0–20 ans et 20–100 ans) le long de la Gatineau et de la Désert, et les écoles de la MRC de La Vallée-de-la-Gatineau : 5 dans une zone, 3 à moins de 100 m d'une zone, 5 plus loin](../images/maps/flood-schools-maniwaki.svg)

<small>Données : Base de données des zones à risque d'inondation (BDZI), ministère de l'Environnement, de la Lutte contre les changements climatiques, de la Protection de la biodiversité, de la Faune et des Parcs (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25. Modifié. Ce n'est pas la carte réglementaire officielle des zones inondables ; le gouvernement du Québec n'approuve pas ce produit.</small><br>
<small>Données : Localisation des établissements d'enseignement du réseau scolaire au Québec, ministère de l'Éducation et ministère de l'Enseignement supérieur (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25. Modifié : localisation et type seulement.</small><br>
<small>Limites : Découpages administratifs (SDA) ; hydrographie : Géobase du réseau hydrographique du Québec (GRHQ) ; ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25.</small>

La carte montre les 13 écoles de son cadre, alors que la requête compte les 14 de l'extrait. Une école « dans » une
zone correspond à un point dans un polygone : la position de l'école, et non son bâtiment ni sa cour. Une école située
exactement sur la limite d'une zone serait *couverte*, mais non *contenue* ([Relations](relations.md)) : `st_covers` la
compterait.

## Portée et limites de la réponse {#what-the-answer-says-and-what-it-does-not}

- Elle situe les écoles par rapport aux zones cartographiées, avec la précision de l'extrait.
- Elle n'affirme pas qu'une école sera inondée : les zones expriment des probabilités d'inondation, le tracé est
  généralisé, et le plancher d'un bâtiment peut se trouver au-dessus de l'eau.
- Le seuil de 100 m relève d'un choix méthodologique ; un autre seuil donne d'autres décomptes. Précisez toujours le seuil employé
  pour obtenir un résultat.

## Pour aller plus loin {#going-further}

- La superficie de chaque municipalité située en zone inondable :
  [geo_intersection_area](../super-sql/operators/geo_intersection_area.md).
- Une zone tampon de 100 m autour des zones inondables, sous forme de polygone à dessiner ou à mesurer :
  [geo_buffer](../super-sql/multi-step/geo_buffer.md).
- Le script qui produit la carte à partir des mêmes extraits : `scripts/maps/flood-schools.sh`.

Suivant : l'[Extension SuperSQL](../super-sql/intro.md), ou la [Référence des fonctions](../super-sql/functions/intro.md).
