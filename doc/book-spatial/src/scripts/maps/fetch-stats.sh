#!/bin/sh
# usage: sh fetch-stats.sh RAW DATA
# Downloads the sources of the five maps of the pages spatial.relrisk, spatial.moran (spatial.lisa), spatial.eb_rate, spatial.gwr and
# spatial.clark_evans into RAW (one folder per source, never in the repository), then writes to DATA (the repository's
# data/) the small extracts the maps are drawn from:
#   data/gtc/estrie-municipalities.jsonl  contaminated sites and population per municipality of Estrie:
#                                         {code, pop, sites}
#   data/collisions/montreal-hex.jsonl    road collisions of Montréal, 2012-2021, per hexagon of 0.25 km²
#                                         (spatial.hex_cell): {c, r, ped (with a pedestrian victim), other}
#   data/dgeq/quebec-sections.jsonl       polling sections of six ridings of Québec City, general election of
#                                         2022: {riding, section, electors, votes (election day), geometry}
#   data/statcan/quebec-da.jsonl          dissemination areas of the CMA of Québec, census of 2021:
#                                         {dauid, income, owner_cost, geometry}
#   data/grhq/quebec-cma-water.jsonl      water bodies of 20 ha or more around Québec City: {geometry}
#   data/montreal/trees-plateau.jsonl     public trees of a square of 1 km² of the Plateau-Mont-Royal: {lon, lat}
# Only the fields listed are kept: of the registry of contaminated sites its coordinates, of the collisions their
# coordinates and their number of pedestrian victims (no street, no date, no hour, no point in DATA), of the
# results of the election the counts (no candidate, no party), of the trees their coordinates (no address).
# SuperDB binary: $SUPER, else super on the PATH; ogr2ogr reads the shapefile of the sections; python3 decodes the
# files of results (dgeq-turnout.py).  MAP_OFFLINE=1: RAW is already there.
set -eu
[ $# -eq 2 ] || { echo "usage: fetch-stats.sh RAW DATA" >&2; exit 2; }
GEO_LIB=${GEO_LIB:-$(cd "$(dirname "$0")/../../lib" && pwd)}
. "$(dirname "$0")/../geo-lib.sh"
R=$1 D=$2
for s in gtc mamh collisions dgeq statcan grhq arbres; do mkdir -p "$R/$s"; done
for s in gtc collisions dgeq statcan grhq montreal; do mkdir -p "$D/$s"; done
UA="Mozilla/5.0 (compatible; map-example)"
ENV=https://www.servicesgeo.enviroweb.gouv.qc.ca/donnees/rest/services/Public/Themes_publics/MapServer
CBF=https://geo.statcan.gc.ca/geo_wa/rest/services/2021/Cartographic_boundary_files/MapServer
MTL=https://donnees.montreal.ca/dataset

if [ -z "${MAP_OFFLINE:-}" ]; then
# 1. contaminated sites (GTC, point layer), coordinates only, in the box of Estrie; population (MAMH)
off=0
while :; do
  curl -sf -o "$R/gtc/p$off.geojson" "$ENV/12/query?where=1%3D1&geometry=-73.15,45.0,-70.38,45.96&geometryType=esriGeometryEnvelope&inSR=4326&spatialRel=esriSpatialRelIntersects&outFields=LATITUDE,LONGITUDE&returnGeometry=false&orderByFields=OBJECTID&resultOffset=$off&resultRecordCount=1000&f=geojson"
  n=$(grep -o '"LATITUDE"' "$R/gtc/p$off.geojson" | wc -l)
  [ "$n" -lt 1000 ] && break
  off=$((off + 1000))
done
curl -sf -o "$R/mamh/MUN.csv" https://donneesouvertes.affmunqc.net/repertoire/MUN.csv
# 2. road collisions (Ville de Montréal)
curl -sfL -A "$UA" -o "$R/collisions/collisions.csv" \
  "$MTL/cd722e22-376b-4b89-9bc2-7c7ab317ef6b/resource/05deae93-d9fc-4acb-9779-e0942b5e962f/download/collisions_routieres.csv"
# 3. results by polling station and polling sections of 2022 (Élections Québec)
curl -sfL -A "$UA" -o "$R/dgeq/resultats-bureau-vote.zip" \
  https://donnees.electionsquebec.qc.ca/production/provincial/resultats/archives/gen2022-10-03/resultats-bureau-vote.zip
curl -sfL -A "$UA" -o "$R/dgeq/sections_vote_2022_shapefile.zip" \
  https://donnees.electionsquebec.qc.ca/autres/provincial/sections_vote_2022_shapefile.zip
# 4. census of 2021 (Statistics Canada): three characteristics of the Census Profile for every dissemination area
#    (SDMX API: 229 median total income of households, 1472 median monthly shelter costs of owned dwellings, 1480
#    of rented dwellings), the CMA of Québec and the dissemination areas around it (cartographic boundary files)
curl -sf -m 900 -H "Accept: application/vnd.sdmx.data+csv;version=1.0.0" -o "$R/statcan/profile-da.csv" \
  "https://api.statcan.gc.ca/census-recensement/profile/sdmx/rest/data/STC_CP,DF_DA/A5..1.229+1472+1480.1"
curl -sf -o "$R/statcan/cma421.geojson" "$CBF/6/query?where=CMAUID%3D%27421%27&outFields=CMAUID&outSR=4326&maxAllowableOffset=0.0005&f=geojson"
curl -sf -o "$R/statcan/da-quebec.geojson" "$CBF/12/query" --data-urlencode "where=PRUID='24'" \
  --data-urlencode "geometry=-71.8146,46.5287,-70.7114,47.3073" --data-urlencode "geometryType=esriGeometryEnvelope" \
  --data-urlencode "inSR=4326" --data-urlencode "outSR=4326" --data-urlencode "outFields=DAUID" \
  --data-urlencode "maxAllowableOffset=0.0008" --data-urlencode "geometryPrecision=4" --data-urlencode "f=geojson"
curl -sf -m 600 -o "$R/grhq/quebec-cma-eau.geojson" "$ENV/104/query" --data-urlencode "geometry=-71.60,46.66,-70.95,47.00" \
  --data-urlencode "geometryType=esriGeometryEnvelope" --data-urlencode "inSR=4326" --data-urlencode "outSR=4326" \
  --data-urlencode "where=SUP_HA>=20" --data-urlencode "outFields=OBJECTID" --data-urlencode "maxAllowableOffset=0.0008" \
  --data-urlencode "geometryPrecision=4" --data-urlencode "f=geojson"
# 5. public trees (Ville de Montréal)
curl -sfL -A "$UA" -o "$R/arbres/arbres-publics.csv" \
  "$MTL/b89fd27d-4b49-461b-8e54-fa2b34a628c4/resource/64e28fe6-ef37-437a-972d-d1d3f1f7d891/download/arbres-publics.csv"
fi

geo_libs geo-hex st-extra
# contaminated sites per municipality of Estrie (spatial.contains on data/sda/estrie.jsonl), with the population of the
# Répertoire des municipalités (its code and population only); the two aquatic TNO, without population, are left out
tail -c +4 "$R/mamh/MUN.csv" > "$R/mamh/MUN-nobom.csv"
run -o "$R/mamh/pop.bsup" -i csv -c "values {code:f'{100000 + mcode::int64}'[1:], pop:mpopul::int64}" "$R/mamh/MUN-nobom.csv"
run -o "$R/gtc/pts.bsup" -i json -c "unnest features | values {lon:properties.LONGITUDE, lat:properties.LATITUDE}" "$R"/gtc/p*.geojson
run -j -o "$D/gtc/estrie-municipalities.jsonl" -c "
  fork
    ( from '$D/sda/estrie.jsonl' | values {code, n:0} )
    ( from '$R/gtc/pts.bsup'
      | join (from '$D/sda/estrie.jsonl' | values {code, box:spatial.extent([geometry]), geometry}) as {p, m} on true
      | where p.lon >= m.box.xmin and p.lon <= m.box.xmax and p.lat >= m.box.ymin and p.lat <= m.box.ymax
          and spatial.contains(m.geometry, spatial.point(p.lon, p.lat))
      | values {code:m.code, n:1} )
  | aggregate sites:=sum(n) by code
  | join (from '$R/mamh/pop.bsup') as {s, p} on s.code == p.code
  | values {code:s.code, pop:p.pop, sites:s.sites} | sort code"
# collisions: per hexagon of 0.25 km², those with a pedestrian victim and the others
run -j -o "$D/collisions/montreal-hex.jsonl" -i csv -c "
  where LOC_LONG is not null and LOC_LAT is not null
  | values {h:spatial.hex_cell(LOC_LONG, LOC_LAT, 0.25), p:NB_VICTIMES_PIETON > 0 ? 1 : 0}
  | aggregate ped:=sum(p), other:=sum(1 - p) by c:=h.c, r:=h.r | sort c, r" "$R/collisions/collisions.csv"
# turnout on election day per polling section (split sections, 28A and 28B, added up), six ridings of Québec City
rm -rf "$R/dgeq/res" "$R/dgeq/shp"
python3 -I "$H/dgeq-turnout.py" "$R/dgeq/resultats-bureau-vote.zip" "$R/dgeq/sections_vote_2022_shapefile.zip" \
  "$R/dgeq/turnout.jsonl" "$R/dgeq/shp"
ogr2ogr -f GeoJSON -t_srs EPSG:4326 -select NO_SV_VG,CO_CEP_VG -simplify 20 -lco COORDINATE_PRECISION=4 \
  -where "NM_CEP_VG IN ('Taschereau','Jean-Lesage','Jean-Talon','Louis-Hébert','Vanier-Les Rivières','Charlesbourg')" \
  "$R/dgeq/qc.geojson" "$R/dgeq/shp/Section_de_vote.shp"
run -j -o "$D/dgeq/quebec-sections.jsonl" -c "
  from '$R/dgeq/qc.geojson' (format json) | unnest features | values {cep:properties.CO_CEP_VG, sv:properties.NO_SV_VG::int64, geometry}
  | join (from '$R/dgeq/turnout.jsonl' | where sv != ''
          | values {cep:cep::int64, sv:replace(replace(replace(sv, 'A', ''), 'B', ''), 'C', '')::int64, ei:ei::int64,
                    v:bv::int64 + br::int64}
          | aggregate ei:=sum(ei), v:=sum(v) by cep, sv) as {g, t}
      on g.cep == t.cep and g.sv == t.sv
  | values {riding:g.cep, section:g.sv, electors:t.ei, votes:t.v, geometry:g.geometry} | sort riding, section"
# dissemination areas whose centroid is in the CMA of Québec, with the median income and the owners' cost
run -j -o "$D/statcan/quebec-da.jsonl" -c "
  from '$R/statcan/da-quebec.geojson' (format json) | unnest features | values {dauid:properties.DAUID, geometry}
  | join (from '$R/statcan/cma421.geojson' (format json) | unnest features | values {g:geometry}) as {d, m} on true
  | where spatial.contains(m.g, spatial.centroid(d.geometry)) | values d
  | join (from '$R/statcan/profile-da.csv' (format csv) | where REF_AREA[0:11] == '2021S051224'
          | values {dauid:f'{ALT_GEO_CODE::int64}', k:CHARACTERISTIC, v:OBS_VALUE}
          | aggregate income:=max(k == 229. ? v : null), owner_cost:=max(k == 1472. ? v : null) by dauid) as {g, p}
      on g.dauid == p.dauid
  | values {dauid:g.dauid, income:p.income, owner_cost:p.owner_cost, geometry:g.geometry} | sort dauid"
run -j -o "$D/grhq/quebec-cma-water.jsonl" -c "from '$R/grhq/quebec-cma-eau.geojson' (format json) | unnest features
  | values {geometry:spatial.force2d(geometry)}"
# the trees of the square {-396900, 183600, -395900, 184600} (Québec Lambert) of the Plateau-Mont-Royal, whose
# inventory holds the trees of streets and of parks; coordinates rounded to 1e-6 degree
run -j -o "$D/montreal/trees-plateau.jsonl" -i csv -c "
  where ARROND_NOM == 'Le Plateau-Mont-Royal' and Longitude is not null and Latitude is not null
  | values {lon:Longitude, lat:Latitude, p:spatial.transform(spatial.point(Longitude, Latitude), 4326, 32198).coordinates}
  | where p[0] >= -396900.0 and p[0] < -395900.0 and p[1] >= 183600.0 and p[1] < 184600.0
  | values {lon:round(lon * 1e6) / 1e6, lat:round(lat * 1e6) / 1e6} | sort lon, lat" "$R/arbres/arbres-publics.csv"
