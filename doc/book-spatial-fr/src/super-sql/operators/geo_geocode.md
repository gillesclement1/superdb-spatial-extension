# spatial.address_parse, spatial.geocode, geo-geocode.sh {#spatialaddress_parse-spatialgeocode-geo-geocodesh}

*Fonctions, un opérateur et une opération en plusieurs étapes*

Géocodent les adresses civiques du Québec à partir d'une copie locale du référentiel des adresses

## Synopsis {#synopsis}

```
spatial.address_parse(text string) -> {raw, civic, suffix, unit, street, direction, municipality, postal, fsa}
spatial.address_key(name string) -> string
spatial.geocode                              entrée {id, address}   sortie {id, address, muni, seqodo, street, score, how, level, lon, lat, quality, unit, suffix}
sh scripts/geo-geocode.sh prepare RQA DATABASE [RQRR]
sh scripts/geo-geocode.sh DATABASE INPUT OUTPUT
sh scripts/geo-geocode-ai.sh DATABASE INPUT OUTPUT
```

Bibliothèque : `geo-geocode.spq` (seule). Équivalents PostGIS : l'extension `postgis_tiger_geocoder`, avec
`geocode(address)` et `normalize_address(address)`, qui couvrent les États-Unis ; l'extension, elle, couvre les
adresses du Québec.

La base repose sur le **Référentiel québécois des adresses** (RQA) du ministère des Ressources naturelles et des
Forêts : 5,3 millions d'adresses certifiées, chacune avec son numéro civique, son suffixe, son unité, son code
postal, sa rue (générique, particule, spécifique, point cardinal), sa municipalité et sa position. Le RQA est mis à
jour chaque mois et diffusé sous licence CC BY 4.0. Source à citer :
« Référentiel québécois des adresses, ministère des Ressources naturelles et des Forêts (MRNF), CC BY 4.0 ». Son
GeoPackage (environ 1 Go) se télécharge une fois par mois, puis se prépare sous forme de base de données SuperDB.
L'appariement des adresses s'effectue ensuite localement : aucune adresse n'est envoyée à un service Web. En
option, le **Référentiel québécois du réseau routier** (RQRR, même éditeur, même licence) ajoute les plages de
numéros des segments de route, ainsi que les 9 537 rues qui n'ont encore aucune adresse dans le RQA (« Référentiel
québécois du réseau routier, MRNF, CC BY 4.0 »).

## spatial.address_parse, spatial.address_key {#spatialaddress_parse-spatialaddress_key}

*Fonctions*

Normalisent les adresses : c'est la première étape. `spatial.address_key` uniformise un nom : minuscules, sans accents
ni ponctuation, abréviations usuelles écrites au long (« St » donne saint, « boul » boulevard, « ch » chemin, « mtée »
montée…), ordinaux en chiffres (« 1re » donne 1). `spatial.address_parse` découpe une adresse civique écrite librement :

- la fonction repère le code postal n'importe où dans l'adresse et en tire la région de tri d'acheminement (RTA) ;
- elle retire les unités (« app. », « bureau », « # ») ;
- « 12-345 » désigne l'unité 12 au numéro civique 345, mais « 345-347 » (écart de 10 au plus) désigne le numéro
  civique 345 ; « 593 1/2 » porte le suffixe 1/2 ; « 8e Rue » est une rue sans numéro civique ;
- les virgules séparent la rue, la municipalité et le reste. Sans virgule, la municipalité reste à la fin de
  `street`, et `spatial.geocode` la reconnaît parmi les noms de la base ;
- le point cardinal est le dernier mot de la rue, quand ce mot en désigne un (« E. », « Ouest »).

```mdtest-command dir=lib
super -s -c "import spatial values spatial.address_parse('app. 4, 1234 boul. St-Joseph E., Québec (Qc) G1K 3B2'), spatial.address_parse('12-345 1re Avenue, Ste-Foy') | drop raw"
```
```mdtest-output
{civic:1234,suffix:null,unit:"4",street:"boulevard saint joseph",direction:"est",municipality:"quebec",postal:"G1K 3B2",fsa:"G1K"}
{civic:345,suffix:null,unit:"12",street:"1 avenue",direction:null,municipality:"sainte foy",postal:null,fsa:null}
```

## spatial.geocode {#spatialgeocode}

*Opérateur*

Apparie les adresses : c'est la deuxième étape. L'opérateur s'appuie sur les tables de la base, dans la base de
données attachée. Une adresse dont la rue est ambiguë reçoit dans `level` une valeur d'erreur qui énumère les
candidats ; une adresse sans candidat ne produit aucune ligne.

1. **La municipalité** : le nom écrit (une municipalité, un arrondissement ou un ancien nom), sinon les derniers
   mots de la rue, sinon les municipalités de la RTA. La municipalité écrite l'emporte : les rues trouvées par le
   seul code postal ne comptent que si la municipalité du texte n'a aucune rue assez proche.
2. **La rue** : les rues de la municipalité qui partagent un mot du nom, ou un mot identique à une lettre près (à deux
   lettres près à partir de six lettres) et de même première lettre ; les nombres doivent être égaux (« 9e Avenue »
   n'est jamais la 7e). Le score combine la similarité des noms (Levenshtein, 1 si les noms sont égaux), le générique,
   le point cardinal, le code postal de la rue (+0,15 s'il est complet, +0,05 pour la RTA) et +0,1 quand le numéro
   civique existe dans la rue (+0,1 de plus avec le même code postal). Un nom exact dont la rue ne comporte pas le
   numéro l'emporte donc encore sur un nom à deux lettres près dont la rue le comporte : « 450 rue St-Jean, Québec »
   désigne la rue Saint-Jean, et non la rue Saint-Léon.
3. **Aucune supposition** : si d'autres rues se trouvent à moins de 0,05 de la meilleure, l'opérateur renvoie la
   valeur d'erreur « ambiguous street » avec les candidats.
4. **Le point** (`level`), dans cet ordre : `address`, le point de l'adresse (de même suffixe et de même unité
   d'abord, puis le mieux positionné : bâtiment, façade du lot, centre du lot…, indiqué dans `quality`) ;
   `interpolated`, entre les deux voisins de même parité dans la rue ; `range`, le long du segment du réseau routier
   dont la plage de numéros, du côté de cette parité, contient le numéro (les segments sont orientés dans le sens
   des numéros croissants) ; `interpolated` de nouveau, au plus proche voisin de même parité ; enfin `street`, le
   milieu de la rue.

Les coordonnées sont celles du RQA : NAD83(SCRS), à environ 1,5 m du WGS 84 au Québec (voir
[Projections](../functions/st_transform.md)).

**Comparaison avec le RQA lui-même** (une mesure faite une seule fois ; son jeu d'essai ne se trouve pas dans le dépôt).
Nous avons tiré au hasard 3 000 adresses réelles et les avons écrites de six façons, 500 par façon : propre ; abrégée,
sans accents ; avec une faute de frappe dans le nom de la rue ; sans municipalité (code postal seulement) ; sans
virgule ; sans générique. Résultat : 2 982 adresses à moins de 50 m de leur vraie position, 3 plus loin mais dans la
bonne rue, aucune dans une mauvaise rue, 7 ambiguës (plusieurs « 2e Avenue » à Montréal, sans code postal) et 8
introuvables (des fautes de frappe qui fusionnent ou scindent des mots, comme « DeC ontrecoeur »). Nous avons ajouté 300
adresses dont le numéro civique n'existe pas (le vrai numéro + 2) : 299 ont été placées, dont 195 par interpolation, à
une distance médiane de 5 m de la vraie adresse voisine, et 90 % à moins de 22 m. Le tout prend environ 1,5 s pour les
3 000 adresses. Les rues ajoutées depuis le RQRR portent rarement une plage, car la plupart n'en ont encore aucune. Sur
14 numéros tirés dans les plages de telles rues, 11 ont été placés par `range` dans la bonne rue, 2 sont ambigus et 1 a
été placé dans une autre rue qui possède cette adresse.

## geo-geocode.sh {#geo-geocodesh}

*Opération en plusieurs étapes*

`prepare` transforme le RQA (`RQA.gpkg`, lu avec `ogr2ogr` de GDAL, ou son CSV) en une nouvelle base de données
SuperDB : adresses certifiées, rues, mots de leurs noms, municipalités, arrondissements et anciens noms, codes
postaux. Avec le RQRR (`RQRR.gpkg`) en quatrième argument, il ajoute les segments et leurs plages, ainsi que les rues
sans adresse. La préparation prend environ deux minutes pour tout le Québec. La deuxième forme géocode ensuite des
lignes `{id, address}`. Les adresses sans aucun candidat n'apparaissent pas dans la sortie.

L'exemple construit une base de cinq adresses, avec les colonnes du RQA et quelques valeurs :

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

Le 406 se trouve entre le 404 et le 410, du même côté de la rue. « 400 rue Saint-Joseph », sans point cardinal,
pourrait désigner la rue Est ou la rue Ouest, qui ont toutes deux un numéro 400 : l'opérateur renvoie les candidats
plutôt que de deviner.

Le 406 ne figure pas dans la base : l'opérateur le place au tiers du chemin entre le 404 et le 410, sur la droite qui
relie leurs points. L'interpolation est linéaire selon le numéro : elle ne suit pas le tracé de la rue, et rien ne
vérifie que le bâtiment existe. L'adresse 2 n'a ni virgule, ni générique, ni accent, et atteint pourtant le point du
400 rue Saint-Joseph Est.

## geo-geocode-ai.sh {#geo-geocode-aish}

*Opération en plusieurs étapes, facultative*

Cette dernière étape, facultative, confie à un modèle de langage les adresses pour lesquelles la base ne trouve
aucun candidat. Le modèle (Claude, par l'API Messages d'Anthropic, avec un schéma JSON pour la réponse) se limite à
décomposer chaque adresse en ses éléments : numéro civique, suffixe, unité, rue sous sa forme officielle,
municipalité, code postal. Il ne donne jamais de position : le script géocode de nouveau sa réécriture à partir de la
base, et ne la garde que si la base la trouve, avec dans `how` « ai : » suivi de la réécriture. Les adresses ambiguës
ne sont pas envoyées, puisque la base a déjà renvoyé leurs candidats.

**Ces adresses quittent la machine.** N'exécutez cette étape que sur des adresses qui peuvent être transmises à
Anthropic ; les étapes 1 à 3 n'envoient rien. Identifiants : `ANTHROPIC_API_KEY`, sinon la connexion de l'outil en
ligne de commande d'Anthropic (`ant auth login`). Modèle : `GEO_AI_MODEL`, par défaut `claude-opus-5-5`, avec un
effort bas et 50 adresses par requête.

```
sh scripts/geo-geocode-ai.sh DATABASE INPUT OUTPUT
```

## Voir aussi {#see-also}

- [WKT, SVG, KML, GML, Geohash](../functions/st_formats.md) : pour exporter les positions trouvées
- Le RQA : [Données Québec](https://www.donneesquebec.ca/recherche/dataset/referentiel-quebecois-des-adresses)
