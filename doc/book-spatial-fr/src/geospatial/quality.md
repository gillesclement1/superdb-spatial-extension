# Qualité des données {#data-quality}

**Le problème.** Une couche se charge sans erreur, les requêtes s'exécutent, mais une superficie vaut zéro, ou un point
n'appartient à aucune municipalité. Un ingénieur de données vérifie les types, les null et les doublons. Les données
spatiales exigent leurs propres vérifications, car une géométrie peut être du JSON bien formé sans pour autant décrire
une forme que les fonctions savent mesurer. Cette page distingue les trois sens que peut prendre le mot « correct »
pour une géométrie, et présente les outils propres à chacun.

## Trois niveaux de correction {#three-levels-of-correct}

| Niveau | La question | Outil |
|---|---|---|
| **structure** | s'agit-il bien d'une géométrie : un type connu, des coordonnées imbriquées à la bonne profondeur ? | `geo_typed`, quand on type une couche |
| **validité** | décrit-elle une forme conforme aux règles : anneaux fermés, aucune arête qui en croise une autre, trous à l'intérieur de leur anneau extérieur ? | [geo_validate](../super-sql/operators/geo_validate.md), qui en donne la raison |
| **fidélité** | correspond-elle au terrain : au bon endroit, au bon niveau de détail ? | aucune fonction : la documentation de la source, et l'examen visuel d'une carte |

Le premier niveau relève des types, comme pour toute donnée. `geo_typed` refuse ce qui n'est pas une géométrie, mais
accepte une géométrie non valide :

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

L'anneau non fermé et le nœud papillon passent la vérification de types : ils relèvent du niveau suivant. Comme
dans PostGIS, les fonctions de lecture du WKT et du WKB se montrent plus stricts que le GeoJSON sur une règle : `st_geomfromtext`
et `st_geomfromwkb` refusent un anneau non fermé ou de moins de quatre positions, par une erreur qui nomme la
fonction.

## Validité {#validity}

Les [pages précédentes](adm-values.md#what-makes-a-polygon-valid) énoncent les règles d'un polygone valide : chaque
anneau est fermé et compte au moins quatre positions, aucune arête n'en croise une autre, et chaque trou se trouve à
l'intérieur de son anneau extérieur. Pour des raisons de performance, les mesures et les tests ne vérifient pas ces
règles : sur un nœud papillon, `st_area` renvoie 0 sans erreur, et sur un anneau non fermé, le résultat n'est pas
fiable. Les constructeurs vérifient l'anneau qu'ils construisent (`st_polygon` et `st_makepolygon` refusent une ligne
non fermée), tout comme les fonctions de lecture du WKT et du WKB ; un polygone lu en GeoJSON est en revanche accepté tel quel. Il
convient donc de valider chaque couche une fois, à son chargement, plutôt qu'à chaque requête :
- [geo_validate](../super-sql/operators/geo_validate.md) vérifie chaque polygone d'une couche et donne la raison de la
  première règle enfreinte (`Ring is not closed`, `Self-intersection`, `Hole lies outside shell`…), comme
  `ST_IsValidReason` dans PostGIS ;
- [geo_makevalid](../super-sql/multi-step/geo_makevalid.md) répare les polygones non valides, comme `ST_MakeValid`
  dans PostGIS : un nœud papillon devient deux triangles. Une réparation modifie les données : conservez la raison
  signalée, et examinez les modifications apportées.

## Fidélité et niveau de détail {#fidelity-and-level-of-detail}

La frontière enregistrée dans un fichier n'est qu'une représentation de la frontière au sol, établie à une certaine
échelle et à une certaine date. Les couches de données ouvertes sont souvent *généralisées* : leurs frontières comptent
moins de sommets que le levé d'origine, afin d'accélérer leur chargement et leur affichage. Les cartes de ce livre
l'indiquent dans leurs mentions de source (« généralisé par le serveur »). Mesurer une couche généralisée revient à
mesurer cette représentation : un périmètre raccourcit à mesure qu'on retire des sommets, et un point voisin d'une
frontière peut changer de côté. Aucune fonction ne peut évaluer l'écart entre une représentation et le terrain ; c'est
la documentation de la source qui en précise l'échelle.

Simplifier soi-même une couche constitue la même opération, mais contrôlée. L'algorithme de Douglas-Peucker retire
chaque sommet situé à moins d'une certaine *tolérance* de la ligne qui relie ses voisins. Appliqué polygone par
polygone, il simplifie deux fois chaque frontière commune, de deux façons différentes, ce qui ouvre des interstices et
des chevauchements entre voisins. [geo_simplify](../super-sql/operators/geo_simplify.md) simplifie plutôt la couche
comme une *couverture* : il traite chaque frontière commune une seule fois, pour qu'elle reste commune.

![Trois cartes des 73 municipalités de la basse vallée du Richelieu : l'entrée, 5 839 sommets ; simplifiées polygone par polygone à 500 m, où 265 segments de frontières communes, en rouge, ne concordent plus avec ceux de la voisine et ouvrent des interstices et des chevauchements ; simplifiées par geo_simplify à 500 m, 1 577 sommets, où chaque frontière commune reste commune](../images/maps/simplify-richelieu.svg)

<small>Données : Découpages administratifs (SDA), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25. Modifié : géométrie, code et nom seulement ; généralisé par le serveur et aligné sur une grille de 1e-5°.</small>

Sur la carte du milieu, les segments rouges signalent les frontières communes de deux municipalités voisines qui ne
concordent plus. Une tolérance a une unité : `geo_simplify` l'exprime en degrés, ou en mètres sur demande, et un degré
de longitude ne vaut pas un degré de latitude (voir
[Comprendre les distances, les superficies et les unités](units.md)).

## Précision des calculs {#precision-of-the-computations}

Les tests exacts de l'extension calculent sur des entiers, après avoir arrondi les coordonnées à une grille de
1e-7 degré, soit environ 1 cm. Deux positions plus proches que cela se confondent, et un point situé à moins d'un
centimètre d'une frontière est considéré comme situé sur elle. Cette précision dépasse largement l'exactitude de la
plupart des données ouvertes, dont les frontières sont souvent tracées au mètre près, voire plus grossièrement. La
grille s'exprime en degrés : les opérateurs qui préparent une couche (`geo_prepare` et ses semblables) refusent donc un
polygone ou une ligne en coordonnées projetées, par une erreur qui l'identifie, plutôt que de donner une réponse fausse.
Convertissez d'abord ces géométries avec [st_transform](../super-sql/functions/st_transform.md). La page
[Précision](../super-sql/types.md#precision) compare la précision des coordonnées, l'exactitude des tests et celle des
mesures.

Voir aussi : [Ce qui rend un polygone valide](adm-values.md#what-makes-a-polygon-valid),
[Requêtes sur les géométries typées](../super-sql/typed-geometries.md) (les erreurs conservées comme valeurs, sans
jamais perdre de ligne), [Erreurs](../super-sql/types.md#errors).

Suivant : [Étude de cas : écoles et zones inondables](case-study.md).
