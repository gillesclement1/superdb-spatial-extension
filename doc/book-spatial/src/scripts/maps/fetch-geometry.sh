#!/bin/sh
# usage: sh fetch-geometry.sh RAW DATA
# Downloads the sources of the five maps of the pages st_* predicates, geo_overlay, geo_buffer, spatial.voronoi and
# spatial.hex_bin into RAW (one folder per source, never in the repository), then writes to DATA (the repository's
# data/) the small extracts the maps are drawn from, in longitude and latitude (EPSG:4326):
#   data/bdzi/maniwaki.jsonl            flood zones around Maniwaki: {fid, zone, geometry}
#   data/meq/maniwaki.jsonl             schools around Maniwaki: {lon, lat, level}
#   data/sda/maniwaki.jsonl             municipalities there: {fid, code, name, mrc, geometry}
#   data/aires-protegees/estrie.jsonl   protected areas of Estrie: {fid, group, iucn, geometry}
#   data/sda/estrie.jsonl               the municipalities of Estrie: {fid, code, name, geometry}
#   data/grhq/saint-charles.jsonl       the Rivière Saint-Charles (Strahler order 5 and more): {fid, geometry}
#   data/sda/quebec-city.jsonl          municipalities around it: {fid, code, name, geometry}
#   data/msss/bas-saint-laurent.jsonl   public general hospitals of Bas-Saint-Laurent: {name, lon, lat}
#   data/sda/bas-saint-laurent.jsonl    municipalities in and around Bas-Saint-Laurent: {fid, region, name, water, geometry}
#                                       (water: a TNO aquatique, the estuary)
#   data/sda/bas-saint-laurent-region.jsonl   the region itself, its part of the estuary included: {code, geometry}
#   data/sda/montreal.jsonl             the municipalities of the region of Montréal: {fid, code, name, geometry}
#   data/osm/montreal-shops-hex.jsonl   shops of OpenStreetMap in Montréal: {c, r, n} per hexagon of 0.25 km²
#   data/grhq/*-water.jsonl             water bodies of the backgrounds: {geometry}
# Only the fields listed are read: no address, no name of a person or a company, no OpenStreetMap name or
# identifier, no name of a protected area.  Geometries are generalised by the servers (maxAllowableOffset) and
# snapped to 1e-5 or 1e-4 degree.  SuperDB binary: $SUPER, else super on the PATH; ogr2ogr turns the Esri JSON of the
# servers into GeoJSON.  MAP_OFFLINE=1: RAW is already there.
set -eu
[ $# -eq 2 ] || { echo "usage: fetch-geometry.sh RAW DATA" >&2; exit 2; }
GEO_LIB=${GEO_LIB:-$(cd "$(dirname "$0")/../../lib" && pwd)}
. "$(dirname "$0")/../geo-lib.sh"
R=$1 D=$2
for s in sda bdzi meq aires grhq msss osm-hex; do mkdir -p "$R/$s"; done
for s in sda bdzi meq aires-protegees grhq msss osm; do mkdir -p "$D/$s"; done
SDA=https://servicescarto.mern.gouv.qc.ca/pes/rest/services/Territoire/SDA_WMS/MapServer
ENV=https://www.servicesgeo.enviroweb.gouv.qc.ca/donnees/rest/services/Public/Themes_publics/MapServer
MEQ=https://infogeo.education.gouv.qc.ca/arcgis/rest/services/DonneesOuvertes/SW_MEES/MapServer
MW=-76.12,46.28,-75.84,46.47 ES=-73.140,45.004,-70.384,45.957 QC=-71.45,46.79,-71.20,46.93 MTL=-73.98,45.40,-73.47,45.71
# an ArcGIS layer: LAYER-URL OUT.geojson BOX WHERE FIELDS OFFSET, in Esri JSON, then GeoJSON
esri() {
  curl -sf -m 600 "$1/query" --data-urlencode "geometry=$3" --data-urlencode "geometryType=esriGeometryEnvelope" \
    --data-urlencode "inSR=4326" --data-urlencode "outSR=4326" --data-urlencode "where=$4" --data-urlencode "outFields=OBJECTID,$5" \
    --data-urlencode "maxAllowableOffset=$6" --data-urlencode "geometryPrecision=6" --data-urlencode "f=json" -o "$2.json"
  ogr2ogr -f GeoJSON "$2" "ESRIJSON:$2.json"
}
if [ -z "${MAP_OFFLINE:-}" ]; then
  esri "$ENV/22" "$R/bdzi/mw.geojson" $MW "1=1" Description 0.00005
  for l in 3 5 9; do esri "$MEQ/$l" "$R/meq/l$l.geojson" $MW "1=1" ORDRE_ENS 0; done
  esri "$SDA/2" "$R/sda/mun-mw.geojson" $MW "1=1" MUS_CO_GEO,MUS_NM_MUN,MUS_CO_MRC 0.0003
  esri "$ENV/75" "$R/aires/estrie.geojson" $ES "1=1" DESIG_GR,UICN 0.0002
  esri "$SDA/2" "$R/sda/mun-estrie.geojson" $ES "MUS_CO_REG='05'" MUS_CO_GEO,MUS_NM_MUN 0.0005
  esri "$ENV/101" "$R/grhq/stcharles-lines.geojson" $QC "NO_BV='0509' AND O_STRAHLER>=5" O_STRAHLER 0.00005
  esri "$SDA/2" "$R/sda/mun-quebec.geojson" $QC "1=1" MUS_CO_GEO,MUS_NM_MUN 0.0003
  esri "$SDA/0" "$R/sda/reg-bsl.geojson" -70.6,46.7,-65.5,49.6 "RES_CO_REG='01'" RES_CO_REG 0.001
  esri "$SDA/2" "$R/sda/mun-bsl.geojson" -70.6,46.7,-65.5,49.6 "1=1" MUS_CO_REG,MUS_NM_MUN 0.003
  esri "$SDA/2" "$R/sda/mun-montreal.geojson" $MTL "MUS_CO_REG='06'" MUS_CO_GEO,MUS_NM_MUN 0.0002
  esri "$ENV/104" "$R/grhq/mw-eau.geojson" $MW "SUP_HA>=5" SUP_HA 0.0002
  esri "$ENV/104" "$R/grhq/stcharles-eau.geojson" $QC "SUP_HA>=2" SUP_HA 0.0003
  esri "$ENV/104" "$R/grhq/estrie-eau.geojson" $ES "SUP_HA>=500" SUP_HA 0.002
  esri "$ENV/104" "$R/grhq/mtl-eau.geojson" $MTL "SUP_HA>=10" SUP_HA 0.0005
  # M02 of the MSSS: the CSV of the installations (the fields kept are chosen below)
  curl -sf -m 300 -o "$R/msss/installations.csv" \
    https://www.donneesquebec.ca/recherche/dataset/51998b55-7d4c-4381-8c20-0ac1cd9c1b87/resource/2aa06e66-c1d0-4e2f-bf3c-c2e413c3f84d/download/installationscsv.csv
  # shops of OpenStreetMap (Overpass): latitude, longitude and the value of shop only (the centre of a way)
  printf '%s\n' '[out:csv(::lat,::lon,shop;true;",")][timeout:180];' 'nwr["shop"](45.40,-73.98,45.71,-73.47);' 'out center;' > "$R/osm-hex/query.overpassql"
  curl -sf -m 300 -A "map-example" --data-urlencode "data@$R/osm-hex/query.overpassql" \
    -o "$R/osm-hex/shops.csv" https://overpass-api.de/api/interpreter
fi

geo_libs st-extra geo-hex
G="spatial.snaptogrid(spatial.force2d(geometry), 0.00001)"
run -j -o "$D/bdzi/maniwaki.jsonl" -i json -c "unnest features | values {fid:properties.OBJECTID, zone:properties.Description == 'Zone de grand courant' ? '0-20 years' : '20-100 years', geometry:$G}" "$R/bdzi/mw.geojson"
run -j -o "$D/meq/maniwaki.jsonl" -i json -c "
  unnest features | values {lon:round(geometry.coordinates[0] * 1e5) / 1e5, lat:round(geometry.coordinates[1] * 1e5) / 1e5,
                            level:properties.ORDRE_ENS}
  | sort lon, lat, level" "$R/meq/l3.geojson" "$R/meq/l5.geojson" "$R/meq/l9.geojson"
run -j -o "$D/sda/maniwaki.jsonl" -i json -c "unnest features | values {fid:properties.OBJECTID, code:properties.MUS_CO_GEO, name:properties.MUS_NM_MUN, mrc:properties.MUS_CO_MRC, geometry:$G}" "$R/sda/mun-mw.geojson"
run -j -o "$D/aires-protegees/estrie.jsonl" -i json -c "unnest features | values {fid:properties.OBJECTID, group:properties.DESIG_GR, iucn:properties.UICN, geometry:$G}" "$R/aires/estrie.geojson"
run -j -o "$D/sda/estrie.jsonl" -i json -c "unnest features | values {fid:properties.OBJECTID, code:properties.MUS_CO_GEO, name:properties.MUS_NM_MUN, geometry:$G}" "$R/sda/mun-estrie.geojson"
run -j -o "$D/grhq/saint-charles.jsonl" -i json -c "unnest features | values {fid:properties.OBJECTID, geometry:$G}" "$R/grhq/stcharles-lines.geojson"
run -j -o "$D/sda/quebec-city.jsonl" -i json -c "unnest features | values {fid:properties.OBJECTID, code:properties.MUS_CO_GEO, name:properties.MUS_NM_MUN, geometry:$G}" "$R/sda/mun-quebec.geojson"
run -j -o "$D/sda/bas-saint-laurent.jsonl" -i json -c "unnest features | values {fid:properties.OBJECTID, region:properties.MUS_CO_REG, name:properties.MUS_NM_MUN, water:grep('aquatique', properties.MUS_NM_MUN), geometry:spatial.snaptogrid(geometry, 0.0001)}" "$R/sda/mun-bsl.geojson"
run -j -o "$D/sda/bas-saint-laurent-region.jsonl" -i json -c "unnest features | values {code:properties.RES_CO_REG, geometry:spatial.snaptogrid(geometry, 0.0001)}" "$R/sda/reg-bsl.geojson"
run -j -o "$D/sda/montreal.jsonl" -i json -c "unnest features | values {fid:properties.OBJECTID, code:properties.MUS_CO_GEO, name:properties.MUS_NM_MUN, geometry:$G}" "$R/sda/mun-montreal.geojson"
for w in mw:maniwaki stcharles:quebec-city estrie:estrie mtl:montreal; do
  run -j -o "$D/grhq/${w#*:}-water.jsonl" -i json -c "unnest features | values {geometry:spatial.snaptogrid(geometry, 0.0001)}" "$R/grhq/${w%%:*}-eau.geojson"
done
# public general hospitals of the region 01: CHSGS on the permit, status 2 (a private establishment) left out, and
# the CLSC, CHSLD and clinics that also hold a CHSGS permit left out by their name; installations at the same place once
tail -c +4 "$R/msss/installations.csv" > "$R/msss/installations-nobom.csv"
run -j -o "$D/msss/bas-saint-laurent.jsonl" -i csv -c "
  where RSS_CODE == 1 and CHSGS == 'Oui' and STATUT_COD != 2
    and grep('^(HÔPITAL|CENTRE HOSPITALIER|CENTRE DE SANTÉ|CENTRE MULTISERVICES)', INSTAL_NOM)
  | aggregate name:=min(INSTAL_NOM) by lon:=round(LONGITUDE * 1e5) / 1e5, lat:=round(LATITUDE * 1e5) / 1e5
  | sort name | values {name, lon, lat}" "$R/msss/installations-nobom.csv"
# the shops of the region of Montréal (in one of its municipalities), counted per hexagon of 0.25 km²
run -o "$R/osm-hex/pts.bsup" -i csv -c "values {lon:this['@lon'], lat:this['@lat']}" "$R/osm-hex/shops.csv"
run -j -o "$D/osm/montreal-shops-hex.jsonl" -c "
  from '$R/osm-hex/pts.bsup' | values {...this, side:'p'}
  | join (from '$D/sda/montreal.jsonl' | values {box:spatial.extent([geometry]), geometry}) as {p, m}
      on true
  | where p.lon >= m.box.xmin and p.lon <= m.box.xmax and p.lat >= m.box.ymin and p.lat <= m.box.ymax
      and spatial.contains(m.geometry, spatial.point(p.lon, p.lat))
  | values p | spatial.hex_bin 0.25 | values {c, r, n} | sort c, r"
