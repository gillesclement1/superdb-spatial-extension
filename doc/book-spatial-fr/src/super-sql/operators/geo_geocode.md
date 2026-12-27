# geo_address_parse, geo_geocode, geo-geocode.sh {#geo_address_parse-geo_geocode-geo-geocodesh}

*Fonctions, un opérateur et une opération en plusieurs étapes*

Géocodage des adresses civiques du Québec à partir d'une copie locale du référentiel des adresses

## Synopsis {#synopsis}

```
geo_address_parse(text string) -> {raw, civic, suffix, unit, street, direction, municipality, postal, fsa}
geo_address_key(name string) -> string
geo_geocode                              entrée {id, address}   sortie {id, address, muni, seqodo, street, score, how, level, lon, lat, quality, unit, suffix}
sh scripts/geo-geocode.sh prepare RQA DATABASE [RQRR]
sh scripts/geo-geocode.sh DATABASE INPUT OUTPUT
sh scripts/geo-geocode-ai.sh DATABASE INPUT OUTPUT
```

Bibliothèque : `geo-geocode.spq` (seule).  Équivalents dans PostGIS : l'extension `postgis_tiger_geocoder`, `geocode(address)`
et `normalize_address(address)`, qui couvrent les États-Unis ; ici, les adresses du Québec.

La base est le **Référentiel québécois des adresses** (RQA) du ministère des Ressources naturelles et des Forêts :
5,3 millions d'adresses certifiées, chacune avec son numéro civique, son suffixe, son unité, son code postal, sa rue
(générique, particule, spécifique, point cardinal), sa municipalité et sa position, mis à jour chaque mois, sous licence
CC BY 4.0.  Source à citer :
« Référentiel québécois des adresses, ministère des Ressources naturelles et des Forêts (MRNF), CC BY 4.0 ».  Son
GeoPackage se télécharge une fois par mois (environ 1 Go) et se prépare en une base de données SuperDB ; les adresses
sont ensuite appariées sur la machine, et aucune n'est envoyée à un service Web.  En option, le **Référentiel québécois
du réseau routier** (RQRR, même éditeur et même licence) ajoute les plages de numéros des segments de route et les
9 537 rues qui n'ont encore aucune adresse dans le RQA (« Référentiel québécois du réseau routier, MRNF, CC BY 4.0 »).

## geo_address_parse, geo_address_key {#geo_address_parse-geo_address_key}

*Fonctions*

La normalisation, la première étape.  `geo_address_key` uniformise un nom : en minuscules, sans accents, sans
ponctuation, les abréviations usuelles écrites au long (« St » saint, « boul » boulevard, « ch » chemin, « mtée »
montée…), les ordinaux en chiffres (« 1re » 1).  `geo_address_parse` découpe une adresse civique écrite librement :

- le code postal est trouvé n'importe où, et donne la région de tri d'acheminement (RTA) ;
- les unités (« app. », « bureau », « # ») sont retirées ;
- « 12-345 » est l'unité 12 au numéro civique 345, mais « 345-347 » (au plus 10 d'écart) est le numéro civique 345 ;
  « 593 1/2 » a le suffixe 1/2 ; « 8e Rue » est une rue sans numéro civique ;
- les virgules séparent la rue, la municipalité et le reste ; sans virgule, la municipalité reste à la fin de
  `street`, et `geo_geocode` la trouve parmi les noms de la base ;
- le point cardinal est le dernier mot de la rue quand il en nomme un (« E. », « Ouest »).

```mdtest-command dir=lib
super -I geo-geocode.spq -s -c "values geo_address_parse('app. 4, 1234 boul. St-Joseph E., Québec (Qc) G1K 3B2'), geo_address_parse('12-345 1re Avenue, Ste-Foy') | drop raw"
```
```mdtest-output
{civic:1234,suffix:null,unit:"4",street:"boulevard saint joseph",direction:"est",municipality:"quebec",postal:"G1K 3B2",fsa:"G1K"}
{civic:345,suffix:null,unit:"12",street:"1 avenue",direction:null,municipality:"sainte foy",postal:null,fsa:null}
```

## geo_geocode {#geo_geocode}

*Opérateur*

L'appariement, la deuxième étape, à partir des tables de la base dans la base de données attachée.  Une adresse dont la
rue est ambiguë reçoit dans `level` une valeur d'erreur qui énumère les candidats ; une adresse sans candidat ne donne
aucune ligne.

1. **La municipalité** : le nom écrit (une municipalité, un arrondissement ou un ancien nom), sinon les derniers mots
   de la rue, sinon les municipalités de la RTA.  La municipalité écrite l'emporte : les rues trouvées par le seul code
   postal ne comptent que si la municipalité du texte n'a aucune rue assez proche.
2. **La rue** : les rues de la municipalité qui partagent un mot du nom, un mot identique à une lettre près (deux à
   partir de six lettres) avec la même première lettre, les nombres seulement s'ils sont égaux (« 9e Avenue » n'est
   jamais la 7e).  Le score est la similarité des noms (Levenshtein, 1 s'ils sont égaux), avec le générique, le point
   cardinal, le code postal de la rue (complet +0,15, RTA +0,05), et +0,1 quand le numéro civique existe dans la rue
   (+0,1 de plus avec le même code postal) : un nom exact sans le numéro l'emporte encore sur un nom à deux lettres près
   qui l'a (« 450 rue St-Jean, Québec » est la rue Saint-Jean, pas la rue Saint-Léon).
3. **Aucune supposition** : d'autres rues à moins de 0,05 de la meilleure donnent la valeur d'erreur « ambiguous street »
   avec les candidats.
4. **Le point** (`level`), dans cet ordre : `address`, le point de l'adresse (le même suffixe et la même unité d'abord,
   puis le mieux positionné : bâtiment, façade du lot, centre du lot…, donné dans `quality`) ; `interpolated`, entre les
   deux voisins de même parité dans la rue ; `range`, le long du segment du réseau routier dont la plage de numéros du
   côté de cette parité contient le numéro (les segments sont orientés dans le sens des numéros croissants) ;
   `interpolated` de nouveau, au plus proche voisin de même parité ; `street`, le milieu de la rue.

Les coordonnées sont celles du RQA : NAD83(SCRS), à environ 1,5 m du WGS 84 au Québec (voir
[Projections](../functions/st_transform.md)).

**Comparé au RQA lui-même** (une mesure faite une fois ; son jeu d'essai n'est pas dans le dépôt).  3 000 adresses réelles tirées au hasard, écrites de six façons (500 chacune) : propre ; abrégée
sans accents ; avec une faute de frappe dans le nom de la rue ; sans municipalité (code postal seulement) ; sans virgule ;
sans générique.  2 982 à moins de 50 m de leur vraie position, 3 plus loin dans la bonne rue, aucune dans une mauvaise rue,
7 ambiguës (plusieurs « 2e Avenue » à Montréal sans code postal), 8 introuvables (des fautes de frappe qui collent ou
coupent des mots, comme « DeC ontrecoeur »).  300 de plus avec un numéro civique
qui n'existe pas (le vrai + 2) : 299 placées, dont 195 interpolées, à une médiane de 5 m de la vraie adresse voisine,
90 % à moins de 22 m.  (Temps : environ 1,5 s pour les 3 000 adresses.)  Les rues ajoutées depuis le RQRR portent rarement une plage (la plupart
n'en ont encore aucune) : sur 14 numéros tirés dans les plages de telles rues, 11 placés par `range` dans la bonne rue, 2
ambigus, 1 dans une autre rue qui a l'adresse.

## geo-geocode.sh {#geo-geocodesh}

*Opération en plusieurs étapes*

`prepare` transforme le RQA (`RQA.gpkg`, lu avec `ogr2ogr` de GDAL, ou son CSV) en une nouvelle base de données SuperDB :
adresses certifiées, rues, mots de leurs noms, municipalités, arrondissements et anciens noms, codes postaux ; avec le
RQRR (`RQRR.gpkg`) en quatrième argument, les segments et leurs plages, et les rues sans adresse ; environ deux
minutes pour tout le Québec.  La deuxième forme géocode ensuite des lignes `{id, address}`.  Les adresses sans
aucun candidat ne sont pas dans la sortie.

L'exemple construit une base de cinq adresses (les colonnes du RQA, quelques valeurs) :

```mdtest-command dir=lib
printf '%s\n' code_municipalite,nom_municipalite,nom_arrondissement,discriminant_odonyme,seqodo,numero_municipal,numero_municipal_suffixe,numero_unite,code_postal,generique_odonyme,particule_odonyme,specifique_odonyme,point_cardinal_odonyme,qualite_positionnement_geometrique,etat,date_fin,longitude,latitude \
  23027,Québec,,,11639,400,,,G1K3B2,Rue,,Saint-Joseph,Est,Bâtiment,Certifiée,,-71.2270,46.8135 \
  23027,Québec,,,11639,404,,,G1K3B2,Rue,,Saint-Joseph,Est,Bâtiment,Certifiée,,-71.2266,46.8137 \
  23027,Québec,,,11639,410,,,G1K3B2,Rue,,Saint-Joseph,Est,Bâtiment,Certifiée,,-71.2260,46.8140 \
  23027,Québec,,,11640,400,,,G1K3A9,Rue,,Saint-Joseph,Ouest,Bâtiment,Certifiée,,-71.2300,46.8120 \
  25213,Lévis,,,16410,55,,,G6V1A1,Rue,du,Pont,,Bâtiment,Certifiée,,-71.1800,46.8000 > ~/rqa.csv
echo '{id:1,address:"406 rue St-Joseph E., Québec"} {id:2,address:"400 St-Joseph Est Quebec"} {id:3,address:"55, rue du Pont, Lévis"} {id:4,address:"400 rue Saint-Joseph, Québec"}' > ~/in.sup
rm -rf ~/gc && sh ../scripts/geo-geocode.sh prepare ~/rqa.csv ~/gc
sh ../scripts/geo-geocode.sh ~/gc ~/in.sup ~/out.bsup
super -s -c "sort id | values {id, street:ok(street), level, lon:ok(lon), lat:ok(lat)}" ~/out.bsup
```
```mdtest-output
{id:1,street:"rue saint joseph est",level:"interpolated",lon:-71.2264,lat:46.8138}
{id:2,street:"rue saint joseph est",level:"address",lon:-71.227,lat:46.8135}
{id:3,street:"rue du pont",level:"address",lon:-71.18,lat:46.8}
{id:4,level:error({message:"ambiguous street",on:[{muni:23027,seqodo:11639,street:"rue saint joseph est",score:1.17},{muni:23027,seqodo:11640,street:"rue saint joseph ouest",score:1.17}]})}
```

Le 406 se trouve entre le 404 et le 410, du même côté ; « 400 rue Saint-Joseph » sans point cardinal pourrait être la rue
Est ou la rue Ouest, qui ont toutes deux un numéro 400 : les candidats reviennent au lieu d'une supposition.

Le 406 n'est pas dans la base : il est placé au tiers du chemin du 404 au 410, sur la droite entre leurs
points.  L'interpolation est linéaire selon le numéro : elle ne suit pas la rue, et rien ne vérifie que le
bâtiment existe.  L'adresse 2 n'a ni virgule, ni générique, ni accent, et atteint quand même le point du 400 rue
Saint-Joseph Est.

## geo-geocode-ai.sh {#geo-geocode-aish}

*Opération en plusieurs étapes, facultative*

Une dernière étape, facultative : les adresses pour lesquelles la base ne trouve aucun candidat sont confiées à un modèle de langage (Claude, par
l'API Messages d'Anthropic, avec un schéma JSON pour la réponse) qui ne fait que récrire chacune en ses parties : numéro
civique, suffixe, unité, rue telle qu'elle s'écrit officiellement, municipalité, code postal.  Le modèle ne donne jamais de position :
sa réécriture est géocodée de nouveau à partir de la base, et n'est gardée que si la base la trouve, avec `how` « ai: » suivi de
la réécriture.  Les adresses ambiguës ne sont pas envoyées : la base a déjà rendu leurs candidats.

**Ces adresses quittent la machine.**  Ne l'exécutez que sur des adresses qui peuvent être envoyées à Anthropic ; les étapes 1 à 3
n'envoient rien.  Identifiants : `ANTHROPIC_API_KEY`, sinon la connexion de l'outil en ligne de commande d'Anthropic (`ant auth login`).
Modèle : `GEO_AI_MODEL`, par défaut `claude-opus-5-5`, avec un effort bas, 50 adresses par requête.

```
sh scripts/geo-geocode-ai.sh DATABASE INPUT OUTPUT
```

## Voir aussi {#see-also}

- [WKT, SVG, KML, GML, Geohash](../functions/st_formats.md) pour les positions trouvées
- Le RQA : [Données Québec](https://www.donneesquebec.ca/recherche/dataset/referentiel-quebecois-des-adresses)
