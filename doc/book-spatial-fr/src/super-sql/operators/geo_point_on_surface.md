# spatial.point_on_surface {#spatialpoint_on_surface}

*Opérateur*

Calcule, pour chaque polygone, un point situé à l'intérieur de celui-ci, qui peut servir à placer une étiquette ou un
marqueur

## Synopsis {#synopsis}

```
spatial.point_on_surface
```
```
entrée:  {pid: any, geometry: Polygon | MultiPolygon}
sortie:  {pid: any, x: float64, y: float64}
```

Bibliothèque : `geo.spq` (avec `geo-types.spq`). Équivalent PostGIS : `ST_PointOnSurface(geom)`.

## Description {#description}

L'opérateur `spatial.point_on_surface` renvoie, pour chaque polygone, un point situé à l'intérieur. Le centroïde n'offre
pas cette garantie : celui d'un polygone en forme de croissant se situe à l'extérieur du polygone. L'opérateur
reproduit, opération par opération, l'algorithme `InteriorPointArea` de GEOS, celui qu'emploie PostGIS :
- pour chaque polygone, la ligne de balayage est la droite horizontale située à mi-chemin entre les deux latitudes de
  sommets les plus proches du centre de son rectangle englobant ;
- le point est le milieu de la plus large section intérieure de cette ligne ;
- dans un multipolygone, le premier polygone qui offre la plus large section est retenu.

Une géométrie null ou vide ne produit aucune ligne. Un polygone que la ligne de balayage ne croise pas renvoie son
premier sommet. Une valeur qui n'est pas une géométrie valide produit la ligne `{pid, x, y}`, avec dans `x` et `y`
l'erreur de `spatial.typed`, `{message, on}`. Une géométrie d'un autre type produit l'erreur « spatial.point_on_surface : a
Polygon or a MultiPolygon is expected » (depuis la 2.0 ; la 1.x renvoyait `{x: null, y: null}` pour une ligne ou un
polygone vide, et écartait un polygone non valide). Chaque géométrie est traitée par une fonction appliquée à sa
seule ligne, sans jointure : le traitement des lignes peut donc être réparti entre plusieurs fils d'exécution.

Différences avec PostGIS : `spatial.point_on_surface` est un opérateur qui traite un flux de lignes, et non une fonction
scalaire ; pour conserver les autres champs, joignez de nouveau la sortie sur `pid`. Les résultats sont identiques à
ceux de GEOS (même ligne de balayage, même section).

## Exemples {#examples}

---

Considérons un polygone en forme de U, dont le centroïde se situe dans l'échancrure :

```mdtest-input u.json
{"pid":1,"geometry":{"type":"Polygon","coordinates":[[[0.0,0.0],[3.0,0.0],[3.0,3.0],[2.0,3.0],[2.0,1.0],[1.0,1.0],[1.0,3.0],[0.0,3.0],[0.0,0.0]]]}}
```

```mdtest-command dir=lib
super -s -c "import spatial
  from '$HOME/u.json'
  | fork (spatial.point_on_surface | values {what:'point on surface', p:[x, y]})
         (values {what:'centroid', p:spatial.centroid(geometry).coordinates})
  | sort what"
```
```mdtest-output
{what:"centroid",p:[1.5,1.3571428571428572]}
{what:"point on surface",p:[0.5,2.]}
```

Le centroïde (1,5 ; 1,36) se situe dans l'échancrure, hors du polygone, alors que le point sur la surface (0,5 ; 2) se
trouve à l'intérieur.

La ligne de balayage est y = 2, à mi-chemin entre les latitudes de sommets 1 et 3, situées de part et d'autre du centre
du rectangle englobant (1,5). Elle croise les deux branches en deux sections de largeur 1 ; entre sections égales, la
plus à gauche est retenue. L'opérateur garantit seulement que le point est à l'intérieur, et non qu'il est éloigné de la
frontière : là où la plus large section est étroite, le point se trouve près d'une arête.

---

En SQL, placez l'opérateur dans une sous-requête :

```mdtest-command dir=lib
super -s -c "import spatial SELECT pid, x, y FROM (FROM '$HOME/u.json' | spatial.point_on_surface)"
```
```mdtest-output
{pid:1,x:0.5,y:2.}
```

## Voir aussi {#see-also}

- PostGIS [ST_PointOnSurface](https://postgis.net/docs/ST_PointOnSurface.html)
- [spatial.centroid](../functions/st_centroid.md)
