#!/bin/sh
# usage: sh fetch.sh RAW DATA
# Downloads the sources of the four maps of the Spatial Statistics pages into RAW (one folder per source, never in
# the repository), then writes to DATA (the repository's data/) the aggregated extracts the maps are drawn from:
#   data/gtc/hex-1km.jsonl       contaminated sites: {c, r, n}, their number per hexagon of 1 km² (spatial.hex_cell)
#   data/osm/hex-01ha.jsonl      shops of OpenStreetMap: {c, r, n} per hexagon of 0.01 km² (about 60 m a side)
#   data/spvm/hex-1km-year.jsonl motor vehicle thefts: {c, r, year, n} per hexagon of 1 km² and per year
#   data/eccc/stations-2026-07.jsonl  mean temperature of July 2026: {sid, lon, lat, t, days} per station
#   data/montreal/land.jsonl, admin.jsonl   the land and the 34 boroughs and cities of Montréal, EPSG:32198, snapped to 40 m
#   data/sda/regions.jsonl       the 17 administrative regions of Québec, EPSG:32198, snapped to 500 m
# Only coordinates are read from the registry of contaminated sites (no address, no file number), and no name or
# identifier of OpenStreetMap is kept.  SuperDB binary: $SUPER, else super on the PATH.
set -eu
[ $# -eq 2 ] || { echo "usage: fetch.sh RAW DATA" >&2; exit 2; }
GEO_LIB=${GEO_LIB:-$(cd "$(dirname "$0")/../../lib" && pwd)}
. "$(dirname "$0")/../geo-lib.sh"
R=$1 D=$2
mkdir -p "$R/gtc" "$R/osm" "$R/spvm" "$R/eccc" "$R/mtl" "$R/sda" "$D/gtc" "$D/osm" "$D/spvm" "$D/eccc" "$D/montreal" "$D/sda"
UA="Mozilla/5.0 (compatible; map-example)"
BOX=45.40,-73.98,45.71,-73.47

if [ -z "${MAP_OFFLINE:-}" ]; then   # MAP_OFFLINE=1: RAW is already there
# 1. contaminated sites (MELCCFP, GTC, point layer): the coordinates only, 1,000 a page
GTC=https://www.servicesgeo.enviroweb.gouv.qc.ca/donnees/rest/services/Public/Themes_publics/MapServer/12/query
off=0
while :; do
  curl -sf -o "$R/gtc/p$off.geojson" "$GTC?where=1%3D1&geometry=-73.99,45.39,-73.46,45.72&geometryType=esriGeometryEnvelope&inSR=4326&spatialRel=esriSpatialRelIntersects&outFields=LATITUDE,LONGITUDE&returnGeometry=false&orderByFields=OBJECTID&resultOffset=$off&resultRecordCount=1000&f=geojson"
  n=$(grep -o '"LATITUDE"' "$R/gtc/p$off.geojson" | wc -l)
  [ "$n" -lt 1000 ] && break
  off=$((off + 1000))
done
# 2. shops of OpenStreetMap (Overpass): latitude and longitude only (the centre of a way)
curl -sf -A "$UA" --data-urlencode "data=[out:csv(::lat,::lon;true;\",\")][timeout:120];(node[\"shop\"]($BOX);way[\"shop\"]($BOX););out center;" \
  -o "$R/osm/shops.csv" https://overpass-api.de/api/interpreter
# 3. crimes of the SPVM (Ville de Montréal)
curl -sfL -A "$UA" -o "$R/spvm/actes-criminels.csv" \
  https://donnees.montreal.ca/dataset/5829b5b0-ea6f-476f-be94-bc2b8797769a/resource/c6f482bf-bf0f-4960-8b2f-9982c211addd/download/actes-criminels.csv
# 4. monthly climate of ECCC (MSC GeoMet API, climate-monthly), July 2026, Québec
curl -sf -o "$R/eccc/monthly-2026-07.json" \
  'https://api.weather.gc.ca/collections/climate-monthly/items?f=json&limit=2000&PROVINCE_CODE=QC&LOCAL_DATE=2026-07&properties=CLIMATE_IDENTIFIER,LOCAL_DATE,MEAN_TEMPERATURE,DAYS_WITH_VALID_MEAN_TEMP'
# 5. backgrounds: land and administrative limits of Montréal; administrative regions of the SDA, generalised by the server (0.01°)
curl -sfL -A "$UA" -o "$R/mtl/limites-terrestres.geojson" \
  https://donnees.montreal.ca/dataset/b628f1da-9dc3-4bb1-9875-1470f891afb1/resource/92cb062a-11be-4222-9ea5-867e7e64c5ff/download/limites-terrestres.geojson
curl -sfL -A "$UA" -o "$R/mtl/limites-admin.geojson" \
  https://donnees.montreal.ca/dataset/9797a946-9da8-41ec-8815-f6b276dec7e9/resource/e18bfd07-edc8-4ce8-8a5a-3b617662a794/download/limites-administratives-agglomeration.geojson
curl -sf -o "$R/sda/reg.geojson" \
  'https://servicescarto.mern.gouv.qc.ca/pes/rest/services/Territoire/SDA_WMS/MapServer/0/query?where=1%3D1&outFields=OBJECTID&returnGeometry=true&outSR=4326&maxAllowableOffset=0.01&f=geojson'

fi

geo_libs geo-hex st-extra
run -j -o "$D/gtc/hex-1km.jsonl" -i json -c "unnest features
  | values spatial.hex_cell(properties.LONGITUDE, properties.LATITUDE, 1.0)
  | aggregate n:=count() by c, r | sort c, r" "$R"/gtc/p*.geojson
run -j -o "$D/osm/hex-01ha.jsonl" -i csv -c "values spatial.hex_cell(this['@lon'], this['@lat'], 0.01)
  | aggregate n:=count() by c, r | sort c, r" "$R/osm/shops.csv"
run -j -o "$D/spvm/hex-1km-year.jsonl" -i csv -c "
  where CATEGORIE == 'Vol de véhicule à moteur' and LONGITUDE is not null and LATITUDE is not null
  | values {h:spatial.hex_cell(LONGITUDE, LATITUDE, 1.0), year:DATE[0:4]::int64} | where year >= 2015 and year <= 2025
  | aggregate n:=count() by c:=h.c, r:=h.r, year | sort c, r, year" "$R/spvm/actes-criminels.csv"
run -j -o "$D/eccc/stations-2026-07.jsonl" -i json -c "unnest features
  | where properties.MEAN_TEMPERATURE is not null
  | values {sid:properties.CLIMATE_IDENTIFIER, lon:round(geometry.coordinates[0] * 1e4) / 1e4,
            lat:round(geometry.coordinates[1] * 1e4) / 1e4, t:round(properties.MEAN_TEMPERATURE * 100) / 100,
            days:properties.DAYS_WITH_VALID_MEAN_TEMP}
  | sort sid" "$R/eccc/monthly-2026-07.json"
run -j -o "$D/montreal/land.jsonl" -i json -c "unnest features | where spatial.area(geometry) > 20000.0
  | values {geometry:spatial.snaptogrid(spatial.transform(geometry, 4326, 32198), 40.0)}" "$R/mtl/limites-terrestres.geojson"
run -j -o "$D/montreal/admin.jsonl" -i json -c "unnest features
  | values {name:properties.NOM, kind:properties.TYPE, geometry:spatial.snaptogrid(spatial.transform(geometry, 4326, 32198), 40.0)}
  | sort name" "$R/mtl/limites-admin.geojson"
run -j -o "$D/sda/regions.jsonl" -i json -c "unnest features
  | values {geometry:spatial.snaptogrid(spatial.transform(geometry, 4326, 32198), 500.0)}" "$R/sda/reg.geojson"
