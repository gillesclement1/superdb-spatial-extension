# Les géométries comme valeurs de l'ADM {#geometries-as-adm-values}

**Une géométrie est une valeur SuperDB ordinaire dont le type dit le genre.**  Le moteur n'a ni colonne de géométrie
ni type géométrique natif.  Une géométrie a deux formes : un enregistrement
[GeoJSON](https://datatracker.ietf.org/doc/html/rfc7946), dont le champ `type` nomme le genre, tel qu'il sort d'un
fichier ; ou les mêmes coordonnées dans une valeur d'un type nommé, de `Point` à `GeometryCollection`, que la
bibliothèque déclare en SuperSQL (`geo-types.spq`) : la forme typée.  `geo_typed` donne la forme typée ; son type est
le genre :

```mdtest-command dir=lib
super -I geo-types.spq -s -c "values geo_typed({type:'Polygon', coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]]}) | values {kind:nameof(this), type:typeof(this)}"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Polygon={coordinates:[[Position]],bbox?:BBox,foreign?:super(all)}
{kind:"Polygon",type:<Polygon>}
```

Les genres, d'abord en mots :
- un **Point** est une seule position, `[longitude, latitude]` ;
- une **LineString** est un tableau de positions, reliées dans l'ordre par des arêtes droites ;
- un **Polygon** est une surface.  Son contour est un *anneau* : une ligne qui se referme sur elle-même, sa dernière
  position répétant la première (le triangle ci-dessus a trois coins et quatre positions).  Le premier anneau est la
  frontière extérieure, l'*anneau extérieur* ; les anneaux suivants sont des *trous*, des surfaces qu'on y découpe,
  comme une enclave dans une municipalité ;
- un **MultiPoint**, une **MultiLineString** ou un **MultiPolygon** est une seule entité faite de plusieurs parties :
  une municipalité avec des îles est un seul MultiPolygon, pas plusieurs lignes.

La profondeur des tableaux découle du genre :

![Quatre petites cartes, chacune à côté du début de sa valeur SUP typée : une école comme Point, une seule position [-71.2454,46.8132] où x est la longitude et y la latitude ; la rivière Saint-Charles comme LineString de 45 positions ; Saint-Aimé comme Polygon dont le deuxième anneau est un trou, une enclave ; Côte-Saint-Luc comme MultiPolygon en trois parties](../images/maps/geometry-types.svg)

<small>Données : Localisation des établissements d'enseignement du réseau scolaire au Québec, ministère de l'Éducation et ministère de l'Enseignement supérieur (gouvernement du Québec), par Données Québec, CC BY 4.0, localisation seulement ; Géobase du réseau hydrographique du Québec (GRHQ) et Découpages administratifs (SDA), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 ; Limites administratives de l'agglomération de Montréal, données ouvertes de la Ville de Montréal, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25.</small>

Ce qui en découle pour un développeur SuperDB :
- une couche est une table d'enregistrements avec un champ `geometry` à côté des autres (`{fid, name, geometry}`) :
  aucune enveloppe, aucune colonne spéciale, et les opérateurs habituels (`where`, `join`, `aggregate`, `sort`)
  s'appliquent.  Un fichier GeoJSON enveloppe chaque enregistrement dans une *Feature*,
  `{type:"Feature", properties:{…}, geometry:{…}}`, et souvent l'ensemble dans une *FeatureCollection* ;
  `values {...properties, geometry}` transforme une Feature en ligne d'une couche (voir
  [Formats de fichiers](../super-sql/preparer/formats.md)) ;
- le vérificateur de types connaît les genres d'une colonne typée, l'union de ceux qu'elle contient, et refuse un
  champ que seuls certains genres possèdent ; `geo_kind`, `geo_coords` et `geo_parts` lisent tout genre, sous l'une ou
  l'autre forme ;
- chaque fonction de l'extension prend l'une ou l'autre forme, et donne une géométrie calculée à partir de son
  argument sous la forme de cet argument ; `geo_untyped` réécrit du GeoJSON pour la sortie ;
- un polygone typé occupe environ la moitié de la mémoire de sa forme GeoJSON, ses coordonnées étant `float64` d'un
  bout à l'autre.

## Ce qui rend un polygone valide {#what-makes-a-polygon-valid}

Les mesures et les tests supposent un polygone *valide* : chaque anneau fermé, aucune arête qui en croise une autre,
des trous à l'intérieur de l'anneau extérieur et séparés les uns des autres.  Un polygone qui enfreint ces règles n'est
pas refusé ; il donne un nombre faux.  Un anneau dessiné en nœud papillon, ses deux arêtes se croisant au milieu, a
une superficie de 0 :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  values {square_km2:round(st_area({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}) / 1e4) / 100,
          bow_tie_km2:round(st_area({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.9],[-71.2,46.8],[-71.3,46.9],[-71.3,46.8]]]}) / 1e4) / 100}"
```
```mdtest-output
{square_km2:84.79,bow_tie_km2:0.}
```

Les quatre mêmes coins, parcourus dans un autre ordre : les deux triangles du nœud papillon tournent en sens opposés,
et leurs superficies s'annulent.

> [!IMPORTANT]
> **Hypothèse clé : la validité des géométries.**  Les mesures et les tests ne vérifient pas la validité.  Un anneau
> qui se recoupe, ou un anneau non fermé, ne donne aucune erreur et peut donner une superficie, une longueur ou une
> réponse fausse.  Les constructeurs `st_polygon` et `st_makepolygon` et les lecteurs de WKT et de WKB
> (`st_geomfromtext`, `st_geomfromwkb`) refusent un anneau non fermé, comme PostGIS ; le GeoJSON est lu tel quel,
> comme le lit `ST_GeomFromGeoJSON` de PostGIS.  Vérifiez une couche une fois, à son arrivée, avec
> [geo_validate](../super-sql/operators/geo_validate.md), qui nomme la règle que chaque polygone enfreint ;
> [geo_makevalid](../super-sql/multi-step/geo_makevalid.md) les répare.

## Pour aller plus loin {#further-reading}

Pourquoi le modèle de données algébrique rend cela possible, et ce qu'il remplace dans une base de données spatiale :
c'est le sujet de [Les données spatiales dans le modèle de données algébrique](../adm.md).  Les types employés dans
les synopsis sont sur la page [Types](../super-sql/types.md) ; la forme typée, son vérificateur de types et Parquet
dans [Requêtes sur les géométries typées](../super-sql/typed-geometries.md) ; ses fonctions dans
[Formes typée et GeoJSON](../super-sql/functions/geo_types.md) ; les accesseurs qui lisent les parties d'une géométrie
dans [Accesseurs](../super-sql/functions/st_accessors.md#the-kinds-of-geometry-typed).

Suivant : [Du GeoJSON à une couche](geojson.md).
