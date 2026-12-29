# spatial.address_parse, spatial.geocode, geo-geocode.sh

*Functions, an operator and a multi-step operation*

geocoding of Québec civic addresses against a local copy of the address register

## Synopsis

```
spatial.address_parse(text string) -> {raw, civic, suffix, unit, street, direction, municipality, postal, fsa}
spatial.address_key(name string) -> string
spatial.geocode                              input {id, address}   output {id, address, muni, seqodo, street, score, how, level, lon, lat, quality, unit, suffix}
sh scripts/geo-geocode.sh prepare RQA DATABASE [RQRR]
sh scripts/geo-geocode.sh DATABASE INPUT OUTPUT
sh scripts/geo-geocode-ai.sh DATABASE INPUT OUTPUT
```

Library: `geo-geocode.spq` (alone).  PostGIS equivalents: the extension `postgis_tiger_geocoder`, `geocode(address)`
and `normalize_address(address)`, which cover the United States; here the addresses of Québec.

The base is the **Référentiel québécois des adresses** (RQA) of the ministère des Ressources naturelles et des Forêts:
5.3 million certified addresses, each with its civic number, suffix, unit, postal code, street (generic, particle,
specific, direction), municipality and position, updated every month, under the CC BY 4.0 licence.  Source to cite:
« Référentiel québécois des adresses, ministère des Ressources naturelles et des Forêts (MRNF), CC BY 4.0 ».  Its
GeoPackage is downloaded once a month (about 1 GB) and prepared into a SuperDB database; the addresses are then
matched on the machine, none is sent to a web service.  Optionally, the **Référentiel québécois du réseau routier**
(RQRR, same publisher and licence) adds the ranges of numbers of the road segments and the 9,537 streets that have no
address yet in the RQA (« Référentiel québécois du réseau routier, MRNF, CC BY 4.0 »).

## spatial.address_parse, spatial.address_key

*Functions*

Normalisation, the first step.  `spatial.address_key` folds a name: lower case, no accents, no punctuation, the usual
abbreviations written out (« St » saint, « boul » boulevard, « ch » chemin, « mtée » montée…), ordinals as numbers
(« 1re » 1).  `spatial.address_parse` splits a civic address written freely:

- the postal code is found anywhere, and gives the FSA;
- the units (« app. », « bureau », « # ») are taken out;
- « 12-345 » is unit 12, civic number 345, but « 345-347 » (at most 10 apart) is the civic number 345; « 593 1/2 »
  has the suffix 1/2; « 8e Rue » is a street without civic number;
- the commas separate the street, the municipality and the rest; without a comma the municipality stays at the end
  of `street`, and `spatial.geocode` finds it among the names of the base;
- the direction is the last word of the street when it names one (« E. », « Ouest »).

```mdtest-command dir=lib
super -s -c "import spatial values spatial.address_parse('app. 4, 1234 boul. St-Joseph E., Québec (Qc) G1K 3B2'), spatial.address_parse('12-345 1re Avenue, Ste-Foy') | drop raw"
```
```mdtest-output
{civic:1234,suffix:null,unit:"4",street:"boulevard saint joseph",direction:"est",municipality:"quebec",postal:"G1K 3B2",fsa:"G1K"}
{civic:345,suffix:null,unit:"12",street:"1 avenue",direction:null,municipality:"sainte foy",postal:null,fsa:null}
```

## spatial.geocode

*Operator*

Matching, the second step, from the tables of the base in the database attached.  An address whose street is
ambiguous gets an error value in `level` that lists the candidates; an address with no candidate gives no row.

1. **The municipality**: the name written (a municipality, a borough or a former name), else the last words of the
   street, else the municipalities of the FSA.  The municipality written wins: the streets found from the postal code
   alone count only when the municipality of the text has no street close enough.
2. **The street**: the streets of the municipality sharing a word of the name, a word matching within one letter
   (two from six letters) with the same first letter, numbers only when equal (« 9e Avenue » is never the 7th).  The
   score is the similarity of the names (Levenshtein, 1 when equal), with the generic, the direction, the postal code
   of the street (full +0.15, FSA +0.05), and +0.1 when the civic number exists on the street (+0.1 more with the same
   postal code): an exact name without the number still beats a name two letters off that has it (« 450 rue
   St-Jean, Québec » is rue Saint-Jean, not rue Saint-Léon).
3. **No guess**: other streets within 0.05 of the best give the error value « ambiguous street » with the candidates.
4. **The point** (`level`), in this order: `address`, the point of the address (the same suffix and unit first, then
   the best positioned: building, front of lot, centre of lot…, given in `quality`); `interpolated`, between the two
   neighbours of the same parity on the street; `range`, along the segment of the road network whose range of numbers
   on the side of that parity holds the number (the segments are oriented in the direction of increasing numbers);
   `interpolated` again, at the nearest neighbour of the same parity; `street`, the middle of the street.

Coordinates as in the RQA: NAD83(CSRS), about 1.5 m from WGS 84 in Québec (see
[Projections](../functions/st_transform.md)).

**Against the RQA itself** (a measure made once; its test set is not in the repository).  3,000 real addresses drawn at random, written six ways (500 each): clean; abbreviated
without accents; with a typing error in the street name; without municipality (postal code only); without comma;
without generic.  2,982 within 50 m of their true position, 3 farther on the right street, no wrong street,
7 ambiguous (several « 2e Avenue » in Montréal without postal code), 8 not found (typing errors that glue or cut
words, such as « DeC ontrecoeur »).  300 more with a civic number
that does not exist (the true one + 2): 299 placed, 195 of them interpolated, median 5 m from the neighbouring true
address, 90 % within 22 m.  (Time: about 1.5 s for the 3,000 addresses.)  The streets added from the RQRR rarely carry a range (most
have none yet): of 14 numbers drawn inside the ranges of such streets, 11 placed by `range` on the right street, 2
ambiguous, 1 on another street that has the address.

## geo-geocode.sh

*Multi-step operation*

`prepare` turns the RQA (`RQA.gpkg`, read with GDAL's `ogr2ogr`, or its CSV) into a new SuperDB database: certified
addresses, streets, the words of their names, municipalities, boroughs and former names, postal codes; with the
RQRR (`RQRR.gpkg`) as fourth argument, the segments and their ranges, and the streets without address; about two
minutes for the whole of Québec.  Then the second form geocodes rows `{id, address}`.  Addresses without
any candidate are not in the output.

The example builds a base of five addresses (the columns of the RQA, a few values):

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

406 lies between 404 and 410 on the same side; « 400 rue Saint-Joseph » without direction could be the East or the
West street, both with a number 400: the candidates come back instead of a guess.

406 is not in the base: it is placed a third of the way from 404 to 410, on the straight line between their
points.  The interpolation is linear in the number: it does not follow the street, and nothing checks that the
building exists.  Address 2 has no comma, no generic and no accent, and still reaches the point of 400 rue
Saint-Joseph Est.

## geo-geocode-ai.sh

*Multi-step operation, optional*

A last, optional step: the addresses for which the base finds no candidate are given to a language model (Claude, through the
Messages API of Anthropic, with a JSON schema for the answer) that only rewrites each one into its parts: civic
number, suffix, unit, street as officially written, municipality, postal code.  The model never gives a position:
its rewrite is geocoded again against the base, and kept only when the base finds it, with `how` « ai: » followed by
the rewrite.  The ambiguous addresses are not sent: the base already returned their candidates.

**These addresses leave the machine.**  Run it only on addresses that may be sent to Anthropic; stages 1 to 3 send
nothing.  Credentials: `ANTHROPIC_API_KEY`, else the sign-in of Anthropic's command-line tool (`ant auth login`).
Model: `GEO_AI_MODEL`, by default `claude-opus-5-5`, at low effort, 50 addresses a request.

```
sh scripts/geo-geocode-ai.sh DATABASE INPUT OUTPUT
```

## See also

- [WKT, SVG, KML, GML, Geohash](../functions/st_formats.md) for the positions found
- The RQA: [Données Québec](https://www.donneesquebec.ca/recherche/dataset/referentiel-quebecois-des-adresses)
