# Shared by the scripts of the maps: read with ". map-lib.sh", never run.  After geo-lib.sh (H, S, P, run, geo_libs),
# it gives
#   map_cells LAYER S OUT   the hexagons of geo_hex of area S km² whose centre is in the polygons of LAYER (EPSG:32198):
#                           spatial.scan of the polygons on the grid of geo_hex, from an even row so that the rows keep
#                           their parity; OUT gets {c, r}, the column and row of spatial.hex_cell
#   map_lake                L, a database in the work directory T, and rundb ARGS... (super db on L with the files of I)
GEO_LIB=${GEO_LIB:-$(cd "$(dirname "$0")/../../lib" && pwd)}
. "$(dirname "$0")/../geo-lib.sh"
map_cells() {
  # shellcheck disable=SC2046
  set -- "$1" "$2" "$3" $(run -f line -c "
    values {e:spatial.extent([geometry]), a:sqrt($2 * 2000000.0 / (3.0 * sqrt(3.0)))}
    | aggregate xmin:=min(e.xmin), ymin:=min(e.ymin), xmax:=max(e.xmax), ymax:=max(e.ymax), a:=any(a)
    | values {w:a * sqrt(3.0), h:1.5 * a, xmin, ymin, xmax, ymax}
    | values {c0:floor(xmin / w)::int64 - 1, r0:2 * floor(ymin / h / 2.0)::int64 - 2, w, h, xmax, ymax}
    | values f'{c0} {r0} {c0 * w} {r0 * h} {w} {h} {w / 2.0} {ceil((xmax - c0 * w) / w)::int64 + 2} {ceil((ymax - r0 * h) / h)::int64 + 2}'" "$1")
  run -o "$3" -c "values {id:0, geometry} | spatial.scan $6, $7, $8, $9, ${10}, ${11}, ${12}
    | unnest k:=spatial.SEQ[0:n] with r, c
    | values {c:$4 + c + k, r:$5 + r} | sort c, r | uniq" "$1"
}
# shellcheck disable=SC2086
rundb() { "$S" db -attach "$L" $I "$@"; }
map_lake() {
  L=$T/lake
  rm -rf "$L"
  "$S" db init -q "$L"
}
