# Shared by the scripts of scripts/: read with ". geo-lib.sh", never run.  It sets
#   H  the directory of the scripts
#   S  the SuperDB binary: $SUPER, else super on the PATH
#   P  the library: $GEO_LIB, else ../lib next to the scripts
# and gives
#   geo_work               T, the work directory: $GEO_WORK, else a temporary one removed at the end
#   geo_libs FILE...       I, the -I options of these files of the library and of the files they need (lib/DEPENDS)
#   run ARGS...            super with the files of I
#   geo_count FILTER FILE  the number of rows of FILE that pass FILTER (a query that fails: exit 1, never 0)
#   geo_repeat NAME MAX FILTER FILE QUERY
#                          QUERY on FILE, in place, while a row passes FILTER, at most MAX times (else an error)
# A query that fails stops the driver (exit 1, its message on stderr): a loop never reads a failure as "nothing left
# to do" (the condition of a while ignores set -e, so the loops test each count themselves).
#   geo_sub [VAR=VALUE...] SCRIPT ARGS...
#                          another script of scripts/, with the same binary and library, in a work directory of its own
#   geo_form FILE...       GF, the form of the geometries of the files (their field geometry): geojson when one of
#                          them is in the GeoJSON form (a record with a "type" field), else typed (also with none,
#                          and whatever the values that are not geometries: a string, a number)
#   geo_emit QUERY OUTPUT FILE...
#                          QUERY on the files, every geometry then in the form GF (geo_untyped or geo_typed), to
#                          OUTPUT: a driver gives the form of its input, GeoJSON or typed, never a mix (needs
#                          geo-types.spq in I)
#   geo_bad INPUT OUTPUT [KEY [area]]
#                          the rows {fid, geometry} of INPUT whose geometry is not valid (the error of geo_typed, or an
#                          error stored in a typed layer), the error in geometry: a driver gives them, never drops them;
#                          KEY: the name of fid in OUTPUT (default fid); area: a null geometry, or one that is not a
#                          Polygon or a MultiPolygon, is an error too (the overlay reads polygons only)
H=$(cd "$(dirname "$0")" && pwd)
S=${SUPER:-super}
P=${GEO_LIB:-$(cd "$H/../lib" && pwd)}
geo_work() {
  T=${GEO_WORK:-$(mktemp -d)}
  [ -n "${GEO_WORK:-}" ] || trap 'rm -rf "$T"' EXIT
  mkdir -p "$T"
}
geo_libs() {
  _gl_set=" $* "
  while :; do
    _gl_new=$_gl_set
    for _gl_f in $_gl_set; do
      for _gl_d in $(awk -v f="$_gl_f.spq:" '$1 == f { for (i = 2; i <= NF; i++) print $i }' "$P/DEPENDS"); do
        case $_gl_new in *" ${_gl_d%.spq} "*) ;; *) _gl_new="$_gl_new${_gl_d%.spq} " ;; esac
      done
    done
    [ "$_gl_new" != "$_gl_set" ] || break
    _gl_set=$_gl_new
  done
  I=
  for _gl_f in $_gl_set; do I="$I -I $P/$_gl_f.spq"; done
}
# shellcheck disable=SC2086
run() { "$S" $I "$@"; }
geo_count() { run -f line -c "where $1 | count()" "$2" || { echo "geo_count: the query failed: where $1" >&2; exit 1; }; }
geo_repeat() {
  _gr_i=0
  while :; do
    _gr_n=$(geo_count "$3" "$4") || { echo "$1: a query of the loop failed (where $3)" >&2; exit 1; }
    [ -n "$_gr_n" ] && [ "$_gr_n" != 0 ] || break
    [ "$_gr_i" -lt "$2" ] || { echo "$1: no end after $2 passes" >&2; exit 1; }
    run -o "$4.next" -c "$5" "$4"
    mv "$4.next" "$4"
    _gr_i=$((_gr_i + 1))
  done
}
geo_sub() {
  _gs_e=
  while :; do case $1 in *=*) _gs_e="$_gs_e $1"; shift ;; *) break ;; esac; done
  _gs_s=$1; shift
  _gs_k=$((${_gs_k:-0} + 1))
  # shellcheck disable=SC2086
  env $_gs_e SUPER="$S" GEO_LIB="$P" GEO_WORK="$T/${_gs_s%.sh}.$_gs_k" sh "$H/$_gs_s" "$@"
}
geo_form() {
  _gf_n=$(run -f line -c "where not is_error(geometry) and kind(geometry) == 'record' and has(geometry, 'type')
                          | head 1 | count()" "$@") || { echo "geo_form: the query failed" >&2; exit 1; }
  case ${_gf_n:-0} in 0) GF=typed ;; *) GF=geojson ;; esac
}
geo_emit() {
  _ge_q=$1 _ge_o=$2; shift 2
  case ${GF:-typed} in geojson) _ge_f=geo_untyped ;; *) _ge_f=geo_typed ;; esac
  run -o "$_ge_o" -c "$_ge_q
    | values {...this, geometry:geometry is null or is_error(geometry) ? geometry : $_ge_f(geometry)}" "$@"
}
geo_bad() {
  _gb_k=${3:-fid} _gb_m="$(basename "$0" .sh): a Polygon or a MultiPolygon expected"
  case ${4:-} in
    area) _gb_w="is_error(g0) or g0 is null or is_error(gt) or not _gt_is_area(gt)"
          _gb_e="is_error(g0) ? g0 : g0 is null ? error({message:'st: null geometry', on:g0})
                   : is_error(gt) ? gt : error({message:'$_gb_m', on:g0})" ;;
    *) _gb_w="is_error(g0) or (g0 is not null and is_error(gt))"; _gb_e="is_error(g0) ? g0 : gt" ;;
  esac
  run -o "$2" -c "values {fid, g0:geometry, gt:_gt_in(geometry)} | where $_gb_w | values {$_gb_k:fid, geometry:$_gb_e}" "$1"
}
