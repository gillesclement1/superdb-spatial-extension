#!/bin/sh
# shellcheck disable=SC2086  # $I is split on purpose (super -I options)
# usage: sh geo-build.sh [-dissolve] SEGMENTS OUTPUT
#        sh geo-build.sh -polygons POLYGONS OUTPUT     (the polygons' own segments: a round trip)
# Polygons built from oriented segments, in SuperSQL only (lib/geo-build.spq, with geo.spq and geo-rel.spq), no
# native function:
#   SEGMENTS   {g, x1, y1, x2, y2}: int64 on the 1e-7 degree grid, interior on the left; g the result they belong to
#   POLYGONS   {g, geometry}: with -polygons, their segments are taken (geo_build_segments); with -dissolve, a segment
#              and its exact reverse in the same g cancel out first (neighbours of the same g merge: a union of a
#              coverage)
#   OUTPUT     in BSUP, {g, geometry (MultiPolygon, degrees)}
# Rings come from pointer doubling (about log2 of the longest ring rounds, one query each), holes go to the smallest
# shell of their g that holds a point of them (geo_locate).
# SuperDB binary: $SUPER, else super on the PATH (any build).  Library: $GEO_LIB, else ../lib next to this script.
# GEO_WORK=DIR keeps the work files there.  GEO_RECURSIVE=1 builds the rings in one recursive query
# (lib/geo-build-rec.spq) instead of the rounds: needs a SuperDB build with get() (#7816).  The g's whose rings are
# degenerate (a segment with two predecessors) still go to the rounds, so that the output is the same.
set -eu
S=${SUPER:-super}
P=${GEO_LIB:-$(cd "$(dirname "$0")/../lib" && pwd)}
I="-I $P/geo.spq -I $P/geo-rel.spq -I $P/geo-build.spq"
# the rounds need geo-build.spq alone: compiling the other files would be paid again at each round
IB="-I $P/geo-build.spq"
M=segments
case $1 in -dissolve) M=dissolve; shift ;; -polygons) M=polygons; shift ;; esac
T=${GEO_WORK:-$(mktemp -d)}; [ -n "${GEO_WORK:-}" ] || trap 'rm -rf "$T"' EXIT
L=$T/lake
"$S" db init -q "$L"
for t in "sid geo_bseg" "sid geo_bnode" "key geo_bands" "fid geo_boxes" "hole geo_bholes" "lab geo_brings"; do
  "$S" db -attach "$L" create -q -orderby $t
done
q() { c=$1; shift; "$S" db -attach "$L" $IB "$@" -o /dev/null -c "$c" < /dev/null; }
case $M in
  polygons) "$S" $I -o "$T/s.bsup" -c "geo_build_segments" "$1" ;;
  dissolve) "$S" $IB -o "$T/s.bsup" -c "geo_build_cancel" "$1" ;;
  segments) "$S" -o "$T/s.bsup" -c "values {g, x1, y1, x2, y2}" "$1" ;;
esac
# sids in a fixed order, so that every ring starts at the same point from run to run
"$S" -o "$T/sid.bsup" -c "sort g, x1, y1, x2, y2 | count {...this, sid}" "$T/s.bsup"
"$S" db -attach "$L" load -q -use geo_bseg "$T/sid.bsup"
q "geo_build_succ | load geo_bnode"
# a segment without successor: the boundary is not closed (an error in the segments, not a gap to hide)
n=$("$S" db -attach "$L" -f line -c "from geo_bseg | values sid | join (from geo_bnode | values sid) as {A, B} on A = B | aggregate count()")
m=$("$S" db -attach "$L" -f line -c "from geo_bseg | aggregate count()")
[ "$n" = "$m" ] || { echo "geo-build: $((m - n)) segments without a successor (open boundary)" >&2; exit 1; }
tour() {  # OP: rounds until no change, the table replaced each time
  i=0
  while :; do
    i=$((i + 1))
    "$S" db -attach "$L" $IB -o "$T/n.bsup" -c "$1" < /dev/null
    c=$("$S" -f line -c "where ch | aggregate count()" "$T/n.bsup")
    "$S" -o "$T/n2.bsup" -c "values {sid, g, x, y, nxt, lab, p, d}" "$T/n.bsup"
    "$S" db -attach "$L" drop -q -f geo_bnode > /dev/null
    "$S" db -attach "$L" create -q -orderby sid geo_bnode
    "$S" db -attach "$L" load -q -use geo_bnode "$T/n2.bsup"
    [ -n "$c" ] && [ "$c" != 0 ] || break
    [ $i -lt 64 ] || { echo "geo-build: $1 does not converge" >&2; exit 1; }
  done
  echo "$i"
}
rounds() {  # steps 2-4 by pointer doubling, on the rings of geo_bnode -> geo_brings (appended)
  r1=$(tour geo_build_lab_round)
  "$S" db -attach "$L" $IB -o "$T/n.bsup" -c "geo_build_cut" < /dev/null
  "$S" db -attach "$L" drop -q -f geo_bnode > /dev/null; "$S" db -attach "$L" create -q -orderby sid geo_bnode
  "$S" db -attach "$L" load -q -use geo_bnode "$T/n.bsup"
  r2=$(tour geo_build_rank_round)
  q "geo_build_rings | load geo_brings"
}
r1=0 r2=0
if [ -n "${GEO_RECURSIVE:-}" ]; then
  # steps 2-4 in one recursive query (lib/geo-build-rec.spq: needs a SuperDB build with get()) for the rings it can
  # build: every ring of a g whose successor graph is degenerate (a segment with two predecessors) is left to the
  # rounds below
  "$S" db -attach "$L" $IB -I "$P/geo-build-rec.spq" -o "$T/rec.bsup" -c "geo_build_rings_rec" < /dev/null
  e=$("$S" -f line -c "values is_error(this) ? true : is_error(ring) or is_error(a2) or is_error(sids)
    | where this | aggregate count()" "$T/rec.bsup")
  [ -z "$e" ] || [ "$e" = 0 ] || { echo "geo-build: $e walks failed in the recursive query (no output)" >&2; exit 1; }
  "$S" db -attach "$L" create -q -orderby sid geo_bcov
  if [ -s "$T/rec.bsup" ]; then
    "$S" -o "$T/rr.bsup" -c "values {g, lab, a2, ring}" "$T/rec.bsup"
    "$S" db -attach "$L" load -q -use geo_brings "$T/rr.bsup"
    "$S" -o "$T/cov.bsup" -c "unnest sids | values {sid:this}" "$T/rec.bsup"
    "$S" db -attach "$L" load -q -use geo_bcov "$T/cov.bsup"
  fi
  "$S" db -attach "$L" -o "$T/n.bsup" -c "from geo_bnode
    | left join (from geo_bcov | values {sid, c:true}) as {N, C} on N.sid = C.sid
    | where not coalesce(C?.c, false) | values N" < /dev/null
  nr=$("$S" -f line -c "aggregate count()" "$T/n.bsup")
  if [ -n "$nr" ] && [ "$nr" != 0 ]; then
    echo "geo-build: $nr segments of degenerate groups (a segment with two predecessors) left to the rounds" >&2
    "$S" db -attach "$L" drop -q -f geo_bnode > /dev/null; "$S" db -attach "$L" create -q -orderby sid geo_bnode
    "$S" db -attach "$L" load -q -use geo_bnode "$T/n.bsup"
    rounds
  fi
else
  rounds
fi
# every segment in exactly one ring: never lose a ring without a word
k=$("$S" db -attach "$L" -f line -c "from geo_brings | aggregate sum(len(ring) - 1)")
[ "$k" = "$m" ] || { echo "geo-build: ${k:-0} segments in the rings, $m expected" >&2; exit 1; }
# holes: a point of each (the middle of its first edge) located in the shells
"$S" db -attach "$L" -o "$T/shells.bsup" -c "from geo_brings | where a2 > 0.0
  | values {lab, r:[unnest ring | values [this[0]::float64 / 1e7, this[1]::float64 / 1e7]]}
  | values {layer:'s', fid:lab, geometry:{type:'MultiPolygon', coordinates:[[r]]}}"
nh=$("$S" db -attach "$L" -f line -c "from geo_brings | where a2 < 0.0 | aggregate count()")
if [ -n "$nh" ] && [ "$nh" != 0 ]; then
  "$S" db -attach "$L" create -q -orderby fid shells
  "$S" db -attach "$L" load -q -use shells "$T/shells.bsup"
  "$S" db -attach "$L" $I -o /dev/null -c "from shells | geo_prepare_locate" < /dev/null
  "$S" db -attach "$L" -o "$T/hp.bsup" -c "from geo_brings | where a2 < 0.0
    | values {pid:lab, lon:(ring[0][0] + ring[1][0])::float64 / 2e7, lat:(ring[0][1] + ring[1][1])::float64 / 2e7}"
  "$S" db -attach "$L" create -q -orderby pid pts
  "$S" db -attach "$L" load -q -use pts "$T/hp.bsup"
  "$S" db -attach "$L" $I -o "$T/loc.bsup" -c "from pts | geo_locate 's'" < /dev/null
  "$S" db -attach "$L" create -q -orderby pid loc
  "$S" db -attach "$L" load -q -use loc "$T/loc.bsup"
  "$S" db -attach "$L" -o "$T/holes.bsup" -c "from loc | where loc == 1
    | join (from geo_brings | values {lab, g, a2}) as {L, S} on L.fid = S.lab
    | join (from geo_brings | values {lab, g}) as {X, H} on X.L.pid = H.lab
    | where X.S.g == H.g
    | aggregate best:=min(X.S.a2), c:=collect({a2:X.S.a2, shell:X.S.lab}) by hole:=X.L.pid
    | unnest e:=c with hole, best
    | where e.a2 == best
    | aggregate shell:=min(e.shell) by hole"
  "$S" db -attach "$L" load -q -use geo_bholes "$T/holes.bsup"
fi
"$S" db -attach "$L" $I -o "$2" -c "geo_build_polygons" < /dev/null
echo "geo-build: $m segments, $r1 label rounds, $r2 rank rounds" >&2
