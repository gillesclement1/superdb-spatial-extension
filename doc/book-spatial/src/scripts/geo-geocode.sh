#!/bin/sh
# usage: sh geo-geocode.sh prepare RQA DATABASE
#        sh geo-geocode.sh DATABASE INPUT OUTPUT
# Geocoding of Québec civic addresses in SuperSQL only (lib/geo-geocode.spq), against a local copy of the
# Référentiel québécois des adresses (RQA, MRNF, CC BY 4.0): no address leaves the machine.
#   prepare   RQA: the RQA GeoPackage (RQA.gpkg) or its CSV; DATABASE: a new SuperDB database, the tables of the
#             base (gc_addr, gc_street, gc_word, gc_muni, gc_fsa, gc_post); about a minute, rebuilt at each monthly
#             version of the RQA
#   geocode   INPUT: rows {id, address}, any format super reads; OUTPUT: BSUP, one row an address found:
#             {id, address, muni, seqodo, street, score, how, level, lon, lat, quality, unit, suffix},
#             level "address", "interpolated" or "street", or an error value ("ambiguous street" with the candidates);
#             addresses without any candidate are not in the output
# GDAL (ogr2ogr) reads the GeoPackage.  SuperDB binary: $SUPER, else super on the PATH.  Library: $GEO_LIB, else
# ../lib next to this script.
set -eu
H=$(cd "$(dirname "$0")" && pwd)
S=${SUPER:-super}
P=${GEO_LIB:-$(cd "$H/../lib" && pwd)}
I="-I $P/geo-geocode.spq"
usage() { echo "usage: geo-geocode.sh prepare RQA DATABASE | geo-geocode.sh DATABASE INPUT OUTPUT" >&2; exit 2; }
if [ $# -eq 3 ] && [ "$1" = prepare ]; then
  R=$2 D=$3
  [ ! -e "$D" ] || { echo "geo-geocode: $D exists" >&2; exit 1; }
  T=${GEO_WORK:-$(mktemp -d)}; [ -n "${GEO_WORK:-}" ] || trap 'rm -rf "$T"' EXIT
  mkdir -p "$T"
  case $R in
    *.gpkg) ogr2ogr -f CSV "$T/rqa.csv" "$R" -sql "SELECT code_municipalite, nom_municipalite, nom_arrondissement, \
discriminant_odonyme, seqodo, numero_municipal, numero_municipal_suffixe, numero_unite, code_postal, generique_odonyme, \
particule_odonyme, specifique_odonyme, point_cardinal_odonyme, qualite_positionnement_geometrique, etat, date_fin, \
longitude, latitude FROM RQA WHERE etat = 'Certifiée'"
            C=$T/rqa.csv ;;
    *) C=$R ;;
  esac
  # shellcheck disable=SC2086
  "$S" -i csv -o "$T/rqa.bsup" -c "pass" "$C"
  # shellcheck disable=SC2086
  {
    "$S" $I -o "$T/addresses.bsup" -c "geo_gc_addresses" "$T/rqa.bsup"
    "$S" $I -o "$T/streets.bsup" -c "geo_gc_streets" "$T/rqa.bsup"
    "$S" $I -o "$T/munis.bsup" -c "geo_gc_munis" "$T/rqa.bsup"
    "$S" $I -o "$T/fsa.bsup" -c "geo_gc_fsa" "$T/rqa.bsup"
    "$S" $I -o "$T/words.bsup" -c "geo_gc_words" "$T/streets.bsup"
    "$S" $I -o "$T/post.bsup" -c "geo_gc_post" "$T/addresses.bsup"
  }
  "$S" db init -q "$D"
  for t in "muni gc_addr addresses" "muni gc_street streets" "muni gc_word words" "key gc_muni munis" "fsa gc_fsa fsa" \
           "muni gc_post post"; do
    # shellcheck disable=SC2086
    set -- $t
    "$S" db -attach "$D" create -q -orderby "$1" "$2"
    "$S" db -attach "$D" load -q -use "$2" "$T/$3.bsup"
  done
  exit 0
fi
[ $# -eq 3 ] || usage
D=$1 IN=$2 O=$3
[ -d "$D" ] || { echo "geo-geocode: no database $D (geo-geocode.sh prepare)" >&2; exit 1; }
# the input goes to a pool of the database for the time of the query
Q=gc_in_$$
"$S" db -attach "$D" create -q -orderby id "$Q"
trap '"$S" db -attach "$D" drop -f "$Q" >/dev/null 2>&1 || true' EXIT
"$S" -o "${O}.in.bsup" -c "values {id, address}" "$IN"
"$S" db -attach "$D" load -q -use "$Q" "${O}.in.bsup"
rm -f "${O}.in.bsup"
# shellcheck disable=SC2086
"$S" db -attach "$D" $I -o "$O" -c "from $Q | geo_geocode"
