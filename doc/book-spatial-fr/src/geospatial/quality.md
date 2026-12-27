# Qualité des données {#data-quality}

**Le problème.**  Une couche se charge sans erreur, les requêtes s'exécutent, et une superficie sort à zéro, ou un
point ne tombe dans aucune municipalité.  Un ingénieur de données vérifie les types, les null et les doublons ; les
données spatiales ajoutent leurs propres vérifications, car une géométrie peut être bien formée comme JSON sans pour
autant décrire une forme que les fonctions peuvent mesurer.  Cette page distingue les trois sens que peut avoir
« correct » pour une géométrie, et nomme les outils de chacun.

## Trois niveaux de correction {#three-levels-of-correct}

| Niveau | La question | Qui répond |
|---|---|---|
| **structure** | est-ce bien une géométrie : un genre connu, des coordonnées imbriquées à la bonne profondeur? | `geo_typed`, quand une couche est typée |
| **validité** | décrit-elle une forme convenable : anneaux fermés, aucune arête qui en croise une autre, trous à l'intérieur de leur anneau extérieur? | [geo_validate](../super-sql/operators/geo_validate.md), qui en donne la raison |
| **fidélité** | correspond-elle au terrain : au bon endroit, au bon niveau de détail? | aucune fonction : la documentation de la source, et un coup d'œil à une carte |

Le premier niveau est une affaire de types, comme pour toute donnée.  `geo_typed` refuse ce qui n'est pas une
géométrie, et accepte ce qui est une géométrie, mais pas une géométrie valide :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  values {name:'closed square', g:{type:'Polygon', coordinates:[[[0.,0.],[1.,0.],[1.,1.],[0.,1.],[0.,0.]]]}},
         {name:'ring not closed', g:{type:'Polygon', coordinates:[[[0.,0.],[1.,0.],[1.,1.],[0.,1.]]]}},
         {name:'bow tie', g:{type:'Polygon', coordinates:[[[0.,0.],[1.,1.],[1.,0.],[0.,1.],[0.,0.]]]}},
         {name:'brackets missing', g:{type:'Polygon', coordinates:[[0.,0.],[1.,0.],[1.,1.],[0.,1.],[0.,0.]]}},
         {name:'unknown kind', g:{type:'Circle', coordinates:[0.,0.]}}
  | values {name, structure:is_error(geo_typed(g)) ? 'refused' : 'accepted'}"
```
```mdtest-output
{name:"closed square",structure:"accepted"}
{name:"ring not closed",structure:"accepted"}
{name:"bow tie",structure:"accepted"}
{name:"brackets missing",structure:"refused"}
{name:"unknown kind",structure:"refused"}
```

L'anneau non fermé et le nœud papillon passent la vérification de types : ils relèvent du niveau suivant.  Comme dans
PostGIS, les lecteurs de WKT et de WKB sont plus stricts que le GeoJSON sur une règle : `st_geomfromtext` et
`st_geomfromwkb` refusent un anneau non fermé ou de moins de quatre positions, avec une erreur qui nomme la fonction.

## Validité {#validity}

Les règles d'un polygone valide sont celles des [pages précédentes](adm-values.md#what-makes-a-polygon-valid) : chaque
anneau fermé, d'au moins quatre positions, aucune arête qui en croise une autre, chaque trou à l'intérieur de son
anneau extérieur.  Les mesures et les tests ne les vérifient pas, pour la vitesse : sur un nœud papillon, `st_area`
renvoie 0 sans erreur, et sur un anneau non fermé, le résultat n'est pas fiable.  Les constructeurs vérifient l'anneau
qu'ils construisent (`st_polygon` et `st_makepolygon` refusent une ligne non fermée), les lecteurs de WKT et de WKB
aussi, mais un polygone lu à partir de GeoJSON est pris tel quel.  Vérifiez une couche une fois, à son arrivée,
plutôt qu'à chaque requête :
- [geo_validate](../super-sql/operators/geo_validate.md) vérifie chaque polygone d'une couche et donne la raison de la
  première règle enfreinte (`Ring is not closed`, `Self-intersection`, `Hole lies outside shell`…), comme le fait
  `ST_IsValidReason` de PostGIS ;
- [geo_makevalid](../super-sql/multi-step/geo_makevalid.md) répare les polygones non valides, comme le fait
  `ST_MakeValid` de PostGIS : un nœud papillon devient deux triangles.  Une réparation change les données : gardez la
  raison, et regardez ce qui a changé.

## Fidélité et niveau de détail {#fidelity-and-level-of-detail}

Une frontière dans un fichier est un dessin de la frontière au sol, fait à une certaine échelle et à une certaine date.
Les couches de données ouvertes sont souvent *généralisées* : leurs frontières sont tracées avec moins de sommets que
le levé, pour qu'elles se chargent et se dessinent vite.  Les cartes de ce livre le disent dans leurs mentions de
source (« généralisé par le serveur »).  Une mesure sur une couche généralisée est une mesure du dessin : un périmètre
rétrécit à mesure qu'on retire des sommets, et un point près d'une frontière peut changer de côté.  Aucune fonction ne
peut dire à quelle distance du terrain se trouve un dessin ; la documentation de la source dit à quelle échelle il a
été fait.

Simplifier soi-même une couche, c'est la même opération, mais maîtrisée.  L'algorithme de Douglas-Peucker retire chaque
sommet qui se trouve plus près qu'une *tolérance* de la ligne qui passe par ses voisins.  Appliqué polygone par
polygone, il simplifie chaque frontière commune deux fois, différemment, et ouvre des interstices et des chevauchements
entre voisins.  [geo_simplify](../super-sql/operators/geo_simplify.md) simplifie une couche comme une *couverture* :
chaque frontière commune une seule fois, pour qu'elle reste commune.

![Trois cartes des 73 municipalités de la basse vallée du Richelieu : l'entrée, 5 839 sommets ; simplifiées polygone par polygone à 500 m, où 265 segments de frontières communes, en rouge, ne concordent plus avec ceux de la voisine et ouvrent des interstices et des chevauchements ; simplifiées par geo_simplify à 500 m, 1 577 sommets, où chaque frontière commune reste commune](../images/maps/simplify-richelieu.svg)

<small>Données : Découpages administratifs (SDA), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25. Modifié : géométrie, code et nom seulement ; généralisé par le serveur et aligné sur une grille de 1e-5°.</small>

À regarder : sur la carte du milieu, les segments rouges sont les endroits où deux voisines ne concordent plus.  Une
tolérance a une unité : `geo_simplify` la prend en degrés, ou en mètres sur demande, et un degré de longitude n'est pas
un degré de latitude (voir [Comprendre les distances, les superficies et les unités](units.md)).

## Précision des calculs {#precision-of-the-computations}

Les tests exacts de l'extension travaillent sur des entiers, les coordonnées arrondies à une grille de 1e-7 degré,
environ 1 cm.  Deux positions plus proches que cela sont la même position ; un point à moins d'un centimètre d'une
frontière est sur elle.  C'est bien en deçà de l'exactitude de la plupart des données ouvertes, dont les frontières
sont souvent tracées au mètre près, ou plus grossièrement.  La grille est en degrés : les opérateurs qui préparent une
couche (`geo_prepare` et ses semblables) refusent un polygone ou une ligne en coordonnées projetées, avec une erreur
qui le nomme, plutôt que de donner une réponse fausse ; convertissez-le d'abord avec
[st_transform](../super-sql/functions/st_transform.md).  La précision des coordonnées, l'exactitude des tests et
l'exactitude des mesures sont mises côte à côte dans [Précision](../super-sql/types.md#precision).

Voir aussi : [Ce qui rend un polygone valide](adm-values.md#what-makes-a-polygon-valid),
[Requêtes sur les géométries typées](../super-sql/typed-geometries.md) (les erreurs gardées comme valeurs, jamais une
ligne perdue), [Erreurs](../super-sql/types.md#errors).

Suivant : [Étude de cas : écoles et zones inondables](case-study.md).
