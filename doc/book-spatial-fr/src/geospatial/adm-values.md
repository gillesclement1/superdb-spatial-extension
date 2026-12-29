# Les géométries comme valeurs de l'ADM {#geometries-as-adm-values}

**Une géométrie est une valeur SuperDB ordinaire, dont le type indique le genre.** Le moteur ne comporte ni colonne
de géométrie ni type géométrique natif. Une géométrie prend l'une de deux formes. La première est un enregistrement
[GeoJSON](https://datatracker.ietf.org/doc/html/rfc7946), tel qu'il est lu dans un fichier, dont le champ `type` nomme le
genre. La seconde, la forme typée, place les mêmes coordonnées dans une valeur d'un type nommé, de `Point` à
`GeometryCollection`, que la bibliothèque déclare en SuperSQL (`geo-types.spq`). `spatial.typed` produit la forme typée,
dont le type est le genre :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.typed({type:'Polygon', coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]]}) | values {kind:nameof(this), type:typeof(this)}"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Polygon"={coordinates:[["spatial.Position"]],bbox?:"spatial.BBox",foreign?:super(all)}
{kind:"Polygon",type:<"spatial.Polygon">}
```

Les genres de géométrie se définissent comme suit :
- un **Point** est une seule position, `[longitude, latitude]` ;
- une **LineString** est un tableau de positions, reliées dans l'ordre par des arêtes droites ;
- un **Polygon** est une surface. Son contour est un *anneau* : une ligne qui se referme sur elle-même, car sa
  dernière position répète la première (le triangle ci-dessus a trois coins et quatre positions). Le premier anneau
  forme la frontière extérieure, l'*anneau extérieur* ; les anneaux suivants sont des *trous*, des surfaces découpées
  dans le polygone, comme une enclave dans une municipalité ;
- un **MultiPoint**, une **MultiLineString** ou un **MultiPolygon** est une entité géographique unique
  composée de plusieurs parties : une municipalité qui compte des îles forme un seul MultiPolygon, et non plusieurs lignes.

La profondeur des tableaux découle du genre :

![Quatre petites cartes, chacune accompagnée du début de sa valeur SUP typée : une école sous forme de Point, une seule position [-71.2454,46.8132] où x est la longitude et y la latitude ; la rivière Saint-Charles sous forme de LineString de 45 positions ; Saint-Aimé sous forme de Polygon dont le deuxième anneau est un trou, une enclave ; Côte-Saint-Luc sous forme de MultiPolygon en trois parties](../images/maps/geometry-types.svg)

<small>Données : Localisation des établissements d'enseignement du réseau scolaire au Québec, ministère de l'Éducation et ministère de l'Enseignement supérieur (gouvernement du Québec), par Données Québec, CC BY 4.0, localisation seulement ; Géobase du réseau hydrographique du Québec (GRHQ) et Découpages administratifs (SDA), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 ; Limites administratives de l'agglomération de Montréal, données ouvertes de la Ville de Montréal, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25.</small>

Pour un développeur SuperDB, il en découle les conséquences suivantes :
- Une couche est une table d'enregistrements dans laquelle le champ `geometry` figure parmi les autres champs
  (`{fid, name, geometry}`). Elle n'exige ni enveloppe ni colonne spéciale, et les opérateurs habituels (`where`, `join`, `aggregate`, `sort`)
  s'appliquent. Un fichier GeoJSON enveloppe chaque enregistrement dans une *Feature*,
  `{type:"Feature", properties:{…}, geometry:{…}}`, et souvent l'ensemble dans une *FeatureCollection* ;
  `values {...properties, geometry}` transforme une Feature en ligne d'une couche (voir
  [Formats de fichiers](../super-sql/preparer/formats.md)).
- Le vérificateur de types connaît les genres présents dans une colonne typée, c'est-à-dire l'union de ceux qu'elle
  contient, et refuse un champ que seuls certains de ces genres possèdent. `spatial.kindof`, `spatial.coords` et `spatial.parts`
  lisent tous les genres, sous l'une ou l'autre forme.
- Chaque fonction de l'extension accepte l'une ou l'autre forme. Quand elle calcule une géométrie à partir de son
  argument, elle la renvoie sous la même forme que cet argument ; `spatial.untyped` réécrit le résultat en GeoJSON pour la
  sortie.
- Un polygone typé occupe environ la moitié de la mémoire de sa forme GeoJSON, car ses coordonnées sont uniformément
  des `float64`.

## Ce qui rend un polygone valide {#what-makes-a-polygon-valid}

Les mesures et les tests supposent un polygone *valide* : chaque anneau est fermé, aucune arête n'en croise une autre,
et les trous se trouvent à l'intérieur de l'anneau extérieur, séparés les uns des autres. L'extension ne refuse pas un
polygone qui enfreint ces règles : elle produit alors un résultat numérique erroné. Ainsi, un anneau en forme de nœud
papillon, dont deux
arêtes se croisent au milieu, a une superficie nulle :

```mdtest-command dir=lib
super -s -c "import spatial
  values {square_km2:round(spatial.area({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}) / 1e4) / 100,
          bow_tie_km2:round(spatial.area({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.9],[-71.2,46.8],[-71.3,46.9],[-71.3,46.8]]]}) / 1e4) / 100}"
```
```mdtest-output
{square_km2:84.79,bow_tie_km2:0.}
```

Le nœud papillon reprend les quatre coins du carré, parcourus dans un autre ordre. Ses deux triangles sont parcourus en
sens opposés, et leurs superficies s'annulent.

> [!IMPORTANT]
> **Hypothèse clé : la validité des géométries.** Les mesures et les tests ne vérifient pas la validité. Un anneau
> qui se recoupe, ou qui n'est pas fermé, ne déclenche aucune erreur et peut produire une superficie, une longueur ou
> une réponse erronée. Les constructeurs `spatial.polygon` et `spatial.makepolygon` ainsi que les lecteurs de WKT et de WKB
> (`spatial.geomfromtext`, `spatial.geomfromwkb`) refusent un anneau non fermé, comme PostGIS. L'extension accepte en revanche le
> GeoJSON sans vérification, comme le fait `ST_GeomFromGeoJSON` dans PostGIS. Vérifiez donc chaque couche une fois, lors de
> son chargement, avec [spatial.validate](../super-sql/operators/geo_validate.md), qui indique la règle enfreinte par chaque
> polygone ; [geo_makevalid](../super-sql/multi-step/geo_makevalid.md) répare ces polygones.

## Pour aller plus loin {#further-reading}

La page [Les données spatiales dans le modèle de données algébrique](../adm.md) explique comment le modèle de données
algébrique permet cette approche, et ce qu'il remplace dans une base de données spatiale. La page
[Types](../super-sql/types.md) décrit les types employés dans les synopsis. La forme typée, son vérificateur de types
et Parquet font l'objet de [Requêtes sur les géométries typées](../super-sql/typed-geometries.md) ; ses fonctions,
de [Forme typée et forme GeoJSON](../super-sql/functions/geo_types.md). Enfin, les accesseurs qui lisent les parties d'une
géométrie sont décrits dans [Accesseurs](../super-sql/functions/st_accessors.md#the-kinds-of-geometry-typed).

Suivant : [Du GeoJSON à une couche](geojson.md).
