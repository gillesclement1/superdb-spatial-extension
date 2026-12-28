# Du GeoJSON à une couche {#from-geojson-to-a-layer}

**Le problème.** Les portails de données ouvertes, comme Données Québec, publient leurs couches sous forme de fichiers
GeoJSON. Le développeur qui en ouvre un y trouve un seul document JSON, alors qu'il voudrait des lignes : une école,
une municipalité ou une route par ligne, avec ses attributs et sa géométrie côte à côte.

## Trois niveaux {#three-levels}

[GeoJSON](https://datatracker.ietf.org/doc/html/rfc7946) (RFC 7946) imbrique trois genres d'objets :
- une **Geometry**, la forme seule, `{type:"Point", coordinates:[-71.208, 46.813]}`, de l'un des sept genres décrits à
  la [page précédente](adm-values.md) ;
- une **Feature**, un objet du monde réel, dont les attributs logent dans un enregistrement `properties` et la forme
  dans un membre `geometry`, `{type:"Feature", properties:{name:"School A"}, geometry:{…}}` ;
- une **FeatureCollection**, qui regroupe toutes les entités d'une couche dans un seul tableau,
  `{type:"FeatureCollection", features:[…]}`.

Ces niveaux rappellent ceux des données ordinaires. Le parallèle aide, à condition d'y voir une analogie et non une
équivalence :

| Données ordinaires | GeoJSON | Limite de l'analogie |
|---|---|---|
| une valeur | une coordonnée | une coordonnée n'a de sens qu'avec sa partenaire et son système de référence : `-71.208` seul ne désigne aucun lieu |
| un enregistrement, une ligne | une Feature | les attributs se trouvent un niveau plus bas, dans `properties`, et la géométrie est une valeur imbriquée, et non une colonne |
| une table, une collection | une FeatureCollection | il s'agit d'un seul document JSON : on ne peut rien lire avant son crochet fermant, et chaque entité peut porter des propriétés différentes |

## Une FeatureCollection en lignes {#a-featurecollection-as-rows}

Prenons trois écoles, telles qu'un portail les publierait, dans `schools.geojson` :

```mdtest-input schools.geojson
{"type":"FeatureCollection","features":[
{"type":"Feature","properties":{"name":"School A","level":"primary"},"geometry":{"type":"Point","coordinates":[-71.208,46.813]}},
{"type":"Feature","properties":{"name":"School B","level":"secondary"},"geometry":{"type":"Point","coordinates":[-71.195,46.812]}},
{"type":"Feature","properties":{"name":"School C","level":"primary"},"geometry":{"type":"Point","coordinates":[-71.222,46.801]}}
]}
```

SuperDB lit le fichier comme une seule valeur. `unnest features` déplie le tableau en une ligne par entité, et
`{...properties, geometry}` remonte les attributs au même niveau que la géométrie :

```mdtest-command dir=lib
super -s -i json -c "unnest features | values {...properties, geometry}" ~/schools.geojson
```
```mdtest-output
{name:"School A",level:"primary",geometry:{type:"Point",coordinates:[-71.208,46.813]}}
{name:"School B",level:"secondary",geometry:{type:"Point",coordinates:[-71.195,46.812]}}
{name:"School C",level:"primary",geometry:{type:"Point",coordinates:[-71.222,46.801]}}
```

On obtient ainsi une couche : des enregistrements ordinaires, dont le champ `geometry` côtoie les autres. Rien n'a été
aplati. La géométrie reste une seule valeur, avec ses tableaux imbriqués, et la requête suivante peut filtrer sur un
attribut et tester la forme dans la même expression. Cherchons les écoles primaires situées dans un petit rectangle,
en typant les géométries à l'entrée :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -i json -c "
  unnest features
  | values {...properties, geometry:geo_typed(geometry)}
  | where level == 'primary'
  | values {name, in_rectangle:st_within(geometry, st_makeenvelope(-71.215, 46.808, -71.2, 46.818))}" ~/schools.geojson
```
```mdtest-output
{name:"School A",in_rectangle:true}
{name:"School C",in_rectangle:false}
```

## Une entité par ligne {#one-feature-per-line}

Il faut lire une FeatureCollection en entier avant de pouvoir utiliser sa première entité. *GeoJSONSeq* (RFC 8142)
écrit plutôt une Feature par ligne : on peut alors lire, filtrer et écrire une couche en flux, comme du JSON délimité
par des sauts de ligne. Le livre recommande ce format d'échange. L'outil `ogr2ogr` de GDAL y convertit les autres
formats, et la page [Formats de fichiers](../super-sql/preparer/formats.md) donne les commandes.

Pour réécrire une couche en GeoJSON, reconstruisez la Feature, et ramenez chaque géométrie typée à sa forme GeoJSON
avec `geo_untyped` :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -i json -c "
  unnest features
  | values {type:'Feature', properties:{name:properties.name}, geometry:geo_untyped(geo_typed(geometry))}
  | head 1" ~/schools.geojson
```
```mdtest-output
{type:"Feature",properties:{name:"School A"},geometry:{type:"Point",coordinates:[-71.208,46.813]}}
```

Voir aussi : [Formats de fichiers](../super-sql/preparer/formats.md) (GeoJSONSeq, GDAL, WKT et WKB),
[Requêtes sur les géométries typées](../super-sql/typed-geometries.md), entité et couche dans le
[Glossaire](../glossary.md#data).

Suivant : [Relations](relations.md).
