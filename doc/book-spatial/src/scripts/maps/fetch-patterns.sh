#!/bin/sh
# usage: sh fetch-patterns.sh RAW DATA
# Downloads the sources of the five maps of the pages spatial.std_ellipse, spatial.joincount, spatial.dbscan, geo9_* predicates
# and spatial.delaunay into RAW (one folder per source, never in the repository), then writes to DATA (the repository's
# data/) the small extracts the maps are drawn from, in longitude and latitude (EPSG:4326):
#   data/meq/capitale-nationale.jsonl       public French-language schools of the Capitale-Nationale (preschool,
#                                           elementary, secondary): {lon, lat, level}
#   data/meq/css-capitale-nationale.jsonl   the territories of its five centres de services scolaires: {code, name, geometry}
#   data/inspq/quebec-cma.jsonl             the dissemination areas of the census metropolitan area of Québec, with
#                                           the quintiles of the deprivation index: {fid, da, mat, soc, geometry}
#   data/osm/quebec-city-shops-hex.jsonl    shops of OpenStreetMap in Québec City: {c, r, n} per hexagon of 0.01 km²
#   data/sda/richelieu.jsonl                the municipalities of the lower Richelieu valley: {fid, code, name, geometry}
#   data/grhq/richelieu.jsonl               the Rivière Richelieu, from Chambly to the St. Lawrence: {fid, geometry}
# The stations of the map of spatial.delaunay are those of the map of geo_krige (data/eccc, made by fetch.sh).
# Only the fields listed are read: no address, no name of a person or a company, no name of a school, no
# OpenStreetMap name or identifier.  The dissemination areas are simplified once per shared boundary (geo_simplify,
# 30 m), then rounded to 1e-4 degree.  SuperDB binary: $SUPER, else super on the PATH; ogr2ogr turns the Esri JSON of
# the servers and the shapefile of the index into GeoJSON.  MAP_OFFLINE=1: RAW is already there.
set -eu
[ $# -eq 2 ] || { echo "usage: fetch-patterns.sh RAW DATA" >&2; exit 2; }
GEO_LIB=${GEO_LIB:-$(cd "$(dirname "$0")/../../lib" && pwd)}
. "$(dirname "$0")/../geo-lib.sh"
geo_work
R=$1 D=$2
for s in meq inspq osm sda grhq; do mkdir -p "$R/$s" "$D/$s"; done
SDA=https://servicescarto.mern.gouv.qc.ca/pes/rest/services/Territoire/SDA_WMS/MapServer
ENV=https://www.servicesgeo.enviroweb.gouv.qc.ca/donnees/rest/services/Public/Themes_publics/MapServer
MEQ=https://infogeo.education.gouv.qc.ca/arcgis/rest/services/DonneesOuvertes/SW_MEES/MapServer
IDX=https://www.donneesquebec.ca/recherche/dataset/152ec6a1-8091-4b56-beac-f40789f34481/resource/77f297a1-ab33-414a-8379-1a8d0775f98f/download/ad2021inddef.zip
CN=-73.0,46.5,-69.5,48.4 RI=-73.45,45.38,-72.95,46.07
# an ArcGIS layer: LAYER-URL OUT.geojson BOX WHERE FIELDS OFFSET, in Esri JSON, then GeoJSON
esri() {
  curl -sf --compressed -m 600 "$1/query" --data-urlencode "geometry=$3" --data-urlencode "geometryType=esriGeometryEnvelope" \
    --data-urlencode "inSR=4326" --data-urlencode "outSR=4326" --data-urlencode "where=$4" --data-urlencode "outFields=OBJECTID,$5" \
    --data-urlencode "maxAllowableOffset=$6" --data-urlencode "geometryPrecision=6" --data-urlencode "f=json" -o "$2.json"
  rm -f "$2" && ogr2ogr -f GeoJSON "$2" "ESRIJSON:$2.json"
}
if [ -z "${MAP_OFFLINE:-}" ]; then
  esri "$MEQ/34" "$R/meq/css-cn.geojson" $CN "CD_CS_FRA IN ('731000','732000','733000','734000','735000')" CD_CS_FRA,NOM_OFFCL_CS_FRA 0.001
  esri "$MEQ/3" "$R/meq/schools-cn.geojson" $CN "1=1" ORDRE_ENS 0
  esri "$SDA/2" "$R/sda/richelieu.geojson" $RI "1=1" MUS_CO_GEO,MUS_NM_MUN 0.0002
  # the Richelieu: the four water bodies of the GRHQ along it, from Chambly to Sorel (by their OBJECTID)
  esri "$ENV/104" "$R/grhq/richelieu.geojson" $RI "OBJECTID IN (28919, 28970, 28971)" SUP_HA 0.0002
  # the deprivation index of 2021 by dissemination area (INSPQ, BIESP), the shapefile published on Données Québec
  curl -sfL -m 900 -o "$R/inspq/ad2021inddef.zip" "$IDX"
  rm -rf "$R/inspq/shp" && mkdir -p "$R/inspq/shp" && unzip -q -o "$R/inspq/ad2021inddef.zip" -d "$R/inspq/shp"
  # shops of OpenStreetMap (Overpass): latitude and longitude only (the centre of a way)
  printf '%s\n' '[out:csv(::lat,::lon;true;",")][timeout:180];' 'nwr["shop"](46.74,-71.40,46.88,-71.15);' 'out center;' > "$R/osm/quebec-city.overpassql"
  curl -sf -m 300 -A "map-example" --data-urlencode "data@$R/osm/quebec-city.overpassql" \
    -o "$R/osm/quebec-city-shops.csv" https://overpass-api.de/api/interpreter
fi
# the census metropolitan area of Québec (CSSCODE 421): the code of the area and the two national quintiles only
rm -f "$R/inspq/quebec-cma.geojson"
ogr2ogr -f GeoJSON -where "CSSCODE = 421" -select ADIDU,QuintMat,QuintSoc -lco COORDINATE_PRECISION=6 \
  "$R/inspq/quebec-cma.geojson" "$R/inspq/shp/Ad_2021_IndDef.shp"

geo_libs st-extra geo-hex geo-simplify
G="spatial.snaptogrid(spatial.force2d(geometry), 0.00001)"
run -i json -j -o "$D/meq/css-capitale-nationale.jsonl" -c "unnest features
  | values {code:properties.CD_CS_FRA, name:properties.NOM_OFFCL_CS_FRA, geometry:spatial.snaptogrid(spatial.force2d(geometry), 0.0001)}
  | sort code" "$R/meq/css-cn.geojson"
# the schools of preschool, elementary or secondary level (not adult education, not vocational training) inside the
# five territories
run -i json -o "$T/schools.bsup" -c "unnest features | where grep('Préscolaire|Primaire|Secondaire', properties.ORDRE_ENS)
  | values {lon:round(geometry.coordinates[0] * 1e5) / 1e5, lat:round(geometry.coordinates[1] * 1e5) / 1e5, level:properties.ORDRE_ENS}" "$R/meq/schools-cn.geojson"
run -j -o "$D/meq/capitale-nationale.jsonl" -c "
  from '$T/schools.bsup' | values {...this, side:'s'}
  | join (from '$D/meq/css-capitale-nationale.jsonl') as {s, c} on true
  | where spatial.contains(c.geometry, spatial.point(s.lon, s.lat)) | values s | values {lon, lat, level} | sort lon, lat, level"
run -i json -j -o "$D/sda/richelieu.jsonl" -c "unnest features | values {fid:properties.OBJECTID, code:properties.MUS_CO_GEO, name:properties.MUS_NM_MUN, geometry:$G} | sort fid" "$R/sda/richelieu.geojson"
run -i json -j -o "$D/grhq/richelieu.jsonl" -c "unnest features | values {fid:properties.OBJECTID, geometry:$G} | sort fid" "$R/grhq/richelieu.geojson"
run -i csv -j -o "$D/osm/quebec-city-shops-hex.jsonl" -c "values spatial.hex_cell(this['@lon'], this['@lat'], 0.01)
  | aggregate n:=count() by c, r | sort c, r" "$R/osm/quebec-city-shops.csv"

# the dissemination areas: numbered in the order of their code, simplified with geo_simplify (each shared boundary
# once, 30 m), then rounded to 1e-4 degree
run -i json -o "$T/da.bsup" -c "unnest features | sort properties.ADIDU | aggregate a:=collect(this)
  | unnest i:=spatial._st_range(len(a)) with a
  | values {fid:i + 1, da:a[i].properties.ADIDU, mat:a[i].properties.QuintMat, soc:a[i].properties.QuintSoc, geometry:a[i].geometry}" \
  "$R/inspq/quebec-cma.geojson"
L=$T/dplake
"$S" db init -q "$L"
for t in "fid geo_dp_v" "fid geo_dp_deg" "fid geo_dp_ch" "c geo_dp_keep" "fid geo_dp_pts" "c geo_dp_drop" "c st0"; do
  "$S" db -attach "$L" create -q -orderby $t
done
run -o "$T/v.bsup" -c "values {fid, geometry} | spatial.dp_vertices" "$T/da.bsup"
"$S" db -attach "$L" load -q -use geo_dp_v "$T/v.bsup"
# shellcheck disable=SC2086
"$S" db -attach "$L" $I -o /dev/null -c "from geo_dp_v | spatial.dp_degrees | load geo_dp_deg"
# shellcheck disable=SC2086
"$S" db -attach "$L" $I -o /dev/null -c "
  fork (from geo_dp_v | where not is_error(this)) (from geo_dp_deg)
  | join as {V, D} on V.X = D.X and V.Y = D.Y
  | values {...V, node:D.deg != 2}
  | spatial.dp_chains | count {...this, c} | values {c, fr, ch} | load geo_dp_ch"
# shellcheck disable=SC2086
"$S" db -attach "$L" $I -o /dev/null -c "from geo_dp_ch | values {c, fr, coordinates:[unnest ch | values [x, y]]} | spatial.dp_start | load st0"
r=0
while :; do
  n=$((r + 1))
  "$S" db -attach "$L" create -q -orderby c st$n
  # shellcheck disable=SC2086
  "$S" db -attach "$L" $I -o /dev/null -c "from st$r | where not keep and not drop | spatial.dp_round 30.0, true | load st$n" 2> /dev/null || break
  r=$n
  [ $r -lt 60 ] || { echo "fetch-patterns.sh: no end to the rounds of spatial.dp_round" >&2; exit 1; }
done
"$S" db -attach "$L" -o /dev/null -c "fork $(for i in $(seq 0 $r); do printf '(from st%d | where keep) ' "$i"; done) | values {c, k} | load geo_dp_keep"
"$S" db -attach "$L" -o /dev/null -c "fork $(for i in $(seq 1 $r); do printf '(from st%d | where drop) ' "$i"; done)
  | values {c, s, e, k, u, v, su, sv, eu, ev} | load geo_dp_drop"
# shellcheck disable=SC2086
"$S" db -attach "$L" $I -o /dev/null -c "spatial.dp_kept_points | load geo_dp_pts"
# shellcheck disable=SC2086
"$S" db -attach "$L" $I -o "$T/das.bsup" -c "spatial.dp_rebuild"
run -j -o "$D/inspq/quebec-cma.jsonl" -c "
  fn rd_p(p): ([round(p[0] * 10000.0) / 10000.0, round(p[1] * 10000.0) / 10000.0])
  fn rd_r(r): (map(r, &rd_p))
  fn rd_pl(pl): (map(pl, &rd_r))
  fn rd_g(g): (g.type == 'Polygon' ? {type:'Polygon', coordinates:rd_pl(g.coordinates)} : {type:'MultiPolygon', coordinates:map(g.coordinates, &rd_pl)})
  from '$T/das.bsup' | values {...this, side:'g'}
  | join (from '$T/da.bsup') as {g, a} on g.fid == a.fid
  | values {fid:g.fid, da:a.da, mat:a.mat, soc:a.soc, geometry:rd_g(spatial.snaptogrid(spatial.untyped(g.geometry), 0.0001))}
  | sort fid"
