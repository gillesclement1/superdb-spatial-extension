# L'indexation spatiale à la manière de l'ADM {#spatial-indexing-the-adm-way}

La plupart des requêtes spatiales commencent par se demander : « Quelles entités se trouvent dans cette boîte ? »
C'est le filtre qui précède le test exact (voir [Boîtes, index et jointures spatiales](geospatial/boxes.md)). Sur une
grande couche, la requête ne devrait même pas lire les entités éloignées de la boîte. L'extension y répond à la
manière du [modèle de données algébrique](adm.md) : aucune structure à côté des données, seulement des valeurs que
toute requête peut lire. Trois pièces ordinaires, une fois assemblées, font le travail d'un index spatial grossier :

1. **la boîte englobante enregistrée dans chaque géométrie**, le membre `bbox` du GeoJSON ;
2. **une couche triée par une clé spatiale**, pour que les entités voisines au sol soient voisines dans le fichier ;
3. **les cartes de zones (*zone maps*) du stockage**, qui permettent à un filtre de sauter les parties d'un fichier
   qui ne peuvent pas correspondre.

La première pièce est déjà offerte (avec le moteur expérimental ; voir [Installation](getting-started/install.md)).
La deuxième se fait à la main dès aujourd'hui. La troisième fonctionne sur les champs d'un enregistrement, mais pas
encore sur les éléments d'un tableau. Cette page décrit ce que chaque pièce apporte aujourd'hui, et ce qui reste à
faire.

> [!NOTE]
> **Pour les utilisateurs de PostGIS.** PostGIS répond à la même question avec un index GiST : un arbre R de boîtes,
> tenu à côté de la table et mis à jour avec elle, que le planificateur parcourt avant de lire la moindre ligne. Ici,
> rien ne se trouve à côté de la table : les boîtes sont dans les valeurs, l'ordre est celui du fichier, et le stockage
> tient les plages. Dans PostGIS, l'équivalent le plus proche des cartes de zones décrites plus bas est un index BRIN
> sur une table ordonnée selon une clé spatiale.

## La boîte englobante enregistrée {#the-stored-bounding-box}

La RFC 7946 (section 5) permet à une géométrie GeoJSON de porter sa boîte, `[west, south, east, north]`. Les types
nommés de l'extension ont le même champ (`bbox?:BBox`, avec `type BBox = [float64]`).
[st_addbbox](super-sql/functions/st_bbox.md#st_addbbox) calcule la boîte une seule fois, au chargement de la couche,
et les prédicats la lisent ensuite : pour un point situé hors de la boîte d'un polygone, la réponse tombe sans
parcourir les anneaux (la liste des fonctions concernées figure dans
[La boîte englobante enregistrée](super-sql/functions/st_bbox.md#the-stored-bounding-box)). Un point ne reçoit pas
de boîte : il est sa propre boîte.

La boîte est une donnée comme une autre : une requête peut la lire, filtrer sur elle ou l'écrire. Cherchons, dans
une couche de cours d'eau (des lignes simplifiées pour l'exemple), ceux dont la boîte rencontre une boîte tracée
autour de la ville de Québec :

```mdtest-input rivers.json
{"rid":1,"name":"River A","g":{"type":"LineString","coordinates":[[-71.40,46.70],[-71.30,46.78],[-71.21,46.82]]}}
{"rid":2,"name":"River B","g":{"type":"LineString","coordinates":[[-73.70,45.45],[-73.60,45.50],[-73.52,45.56]]}}
{"rid":3,"name":"River C","g":{"type":"LineString","coordinates":[[-71.25,46.88],[-71.15,46.95]]}}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -o $HOME/rivers.bsup -c "
  from '$HOME/rivers.json' | values {rid, name, g:st_addbbox(g)}" &&
super -s -c "
  from '$HOME/rivers.bsup'
  | where g.bbox[0] <= -71.1 and g.bbox[2] >= -71.3 and g.bbox[1] <= 46.9 and g.bbox[3] >= 46.7
  | values {rid, name, bbox:g.bbox}"
```
```mdtest-output
{rid:1,name:"River A",bbox:[-71.4,46.7,-71.21,46.82]}
{rid:3,name:"River C",bbox:[-71.25,46.88,-71.15,46.95]}
```

La seconde requête se passe de la bibliothèque : la boîte n'est qu'un champ. Les boîtes qui se rencontrent
désignent des candidats, et non des réponses ; le test exact vient ensuite, sur les candidats seulement. Ce filtre ne
gère pas une boîte à cheval sur l'antiméridien (ouest plus grand qu'est), contrairement aux prédicats de la
bibliothèque.

## Une couche triée par une clé spatiale {#a-layer-sorted-by-a-spatial-key}

Une courbe de remplissage attribue à chaque position un nombre, de sorte que des positions voisines au sol
reçoivent le plus souvent des nombres voisins. La courbe d'ordre Z (la clé de Morton) entrelace les bits de la
longitude et de la latitude ; la courbe de Hilbert fait de même avec moins de sauts, mais elle coûte plus cher à
calculer. Une couche triée selon une telle clé est enregistrée région par région, plutôt que dans l'ordre de sa
source.

Un geohash est une clé d'ordre Z écrite en base 32 ; [st_geohash](super-sql/functions/st_formats.md#st_geohash) la
calcule. Triées selon cette clé, les écoles d'une couche (noms et positions inventés pour l'exemple) sortent
regroupées par ville :

```mdtest-input schools.json
{"sid":1,"name":"School 1","lon":-71.2210,"lat":46.8120}
{"sid":2,"name":"School 2","lon":-73.5670,"lat":45.5080}
{"sid":3,"name":"School 3","lon":-71.2150,"lat":46.8060}
{"sid":4,"name":"School 4","lon":-73.5810,"lat":45.5220}
{"sid":5,"name":"School 5","lon":-71.2420,"lat":46.8200}
{"sid":6,"name":"School 6","lon":-73.6010,"lat":45.5150}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "
  from '$HOME/schools.json' | sort st_geohash(st_point(lon, lat)) | values {sid, lon, lat}"
```
```mdtest-output
{sid:6,lon:-73.601,lat:45.515}
{sid:2,lon:-73.567,lat:45.508}
{sid:4,lon:-73.581,lat:45.522}
{sid:5,lon:-71.242,lat:46.82}
{sid:3,lon:-71.215,lat:46.806}
{sid:1,lon:-71.221,lat:46.812}
```

Les trois écoles de Montréal sortent d'abord, puis les trois de la ville de Québec. Sur une couche entière, une
boîte tracée autour d'une ville ne touche alors que quelques parties consécutives du fichier.

## Cartes de zones {#zone-maps}

SuperDB écrit un fichier BSUP par trames. Pour chaque trame, il retient la plus petite et la plus grande valeur de
chaque champ : c'est la *carte de zones*. Un `where` qui compare un champ à des constantes saute alors, sans les
décoder, les trames dont la plage ne peut pas correspondre. Le moteur expérimental élague aussi quand la comparaison
se trouve dans une fonction définie par l'utilisateur. Les trames sautées ne sont pas lues, et la réponse reste la
même.

Sur une couche triée, les plages des trames sont étroites, et une requête par boîte saute la plupart d'entre elles.
Voici la mesure, sur 300 000 points `{pid, lon, lat}` et une boîte autour de Montréal :

| Couche | Trames lues |
|---|---:|
| dans l'ordre de sa source | 30 sur 30 |
| triée selon une clé de Morton (16 bits de longitude et 16 de latitude) | 2 sur 30 (17 sautées grâce aux cartes de zones) |

Le résultat est le même pour une boîte autour de la ville de Québec. Voilà tout l'index : les boîtes englobantes
sont dans les valeurs, l'ordre est celui du fichier, et le stockage tient les plages. Rien à construire, à mettre à
jour ni à synchroniser avec la table.

## Ce qui manque encore {#what-is-not-there-yet}

- **Les cartes de zones ne regardent pas dans les tableaux.** Elles retiennent la plage d'un champ, mais pas celle des
  éléments d'un tableau : un filtre sur `g.bbox[0]` à `g.bbox[3]` donne la bonne réponse, mais lit chaque trame. La
  mesure ci-dessus porte sur des points dont la longitude et la latitude sont des champs de l'enregistrement. Pour les
  lignes et les polygones, les boîtes se trouvent dans le tableau `bbox`, et aucune trame n'est sautée. Prochaine
  étape : étendre les cartes de zones aux éléments d'un tableau, de façon générale (format et élagage).
- **Les couches ne sont pas triées au chargement.** Aucun opérateur de l'extension ne calcule de clé de Morton ou de
  Hilbert, ni ne trie une couche selon une telle clé. Une couche garde l'ordre dans lequel elle a été écrite, à moins
  que la requête qui l'écrit ne la trie (avec `st_geohash`, comme plus haut).
- **Un index grossier, pas une jointure.** Les cartes de zones servent une requête qui filtre une couche par une
  boîte fixe. Pour mettre deux couches en relation (chaque point face à chaque polygone), passez plutôt par les jeux de
  données préparés de [geo_prepare](super-sql/operators/geo_prepare.md) et par les jointures sur des clés égales
  (voir [Joindre sur un prédicat spatial](joins.md)).
- **La boîte fait foi.** Une boîte qui ne contient pas sa géométrie fausse les réponses, dans les prédicats comme
  dans un filtre sur la boîte (voir [La boîte fait foi](super-sql/functions/st_bbox.md#the-box-is-trusted)).

Les mesures de la boîte enregistrée se trouvent dans les [Bancs d'essai](benchmarks.md#bbox).
