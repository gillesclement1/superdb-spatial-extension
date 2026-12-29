#!/bin/sh
# shellcheck disable=SC2086  # $I is split on purpose (super -I options)
# usage: sh geo-build.sh [-dissolve] SEGMENTS OUTPUT
#        sh geo-build.sh -polygons POLYGONS OUTPUT     (the polygons' own segments: a round trip)
# Polygons built from oriented segments, in SuperSQL only (lib/geo-build.spq, with geo.spq and geo-rel.spq), no
# native function:
#   SEGMENTS   {g, x1, y1, x2, y2}: int64 on the 1e-7 degree grid, interior on the left; g the result they belong to
#   POLYGONS   {g, geometry}: with -polygons, their segments are taken (spatial.build_segments); with -dissolve, a segment
#              and its exact reverse in the same g cancel out first (neighbours of the same g merge: a union of a
#              coverage)
#   OUTPUT     in BSUP, {g, geometry (MultiPolygon, degrees)}: typed; with -polygons, in the form of POLYGONS
#              (GeoJSON or typed), and a geometry null or absent, not valid, empty or not a polygon gives, after the
#              polygons, {g, geometry: the error}, never a lost row (geo_check)
# Rings come from pointer doubling (about log2 of the longest ring rounds, one query each), holes go to the smallest
# shell of their g that holds a point of them (spatial.locate).
# SuperDB binary: $SUPER, else super on the PATH (any build).  Library: $GEO_LIB, else ../lib next to this script.
# GEO_WORK=DIR keeps the work files there.  GEO_RECURSIVE=1 builds the rings in one recursive query
# (lib/geo-build-rec.spq) instead of the rounds: needs a SuperDB build with get() (#7816).  The g's whose rings are
# degenerate (a segment with two predecessors) still go to the rounds, so that the output is the same.
set -eu
. "$(dirname "$0")/geo-lib.sh"
geo_libs geo-build
# the rounds need geo-build.spq alone: compiling the other files would be paid again at each round
IB="-I $P/geo-build.spq"
M=segments
case $1 in -dissolve) M=dissolve; shift ;; -polygons) M=polygons; shift ;; esac
geo_work
# the output in the form of the polygons given (-polygons); built from segments: typed
if [ "$M" = polygons ]; then geo_form "$1"; else GF=typed; fi
L=$T/lake
"$S" db init -q "$L"
for t in "sid geo_bseg" "sid geo_bnode" "key geo_bands" "fid geo_boxes" "hole geo_bholes" "lab geo_brings"; do
  "$S" db -attach "$L" create -q -orderby $t
done
q() { c=$1; shift; "$S" db -attach "$L" $IB "$@" -o /dev/null -c "$c" < /dev/null; }
case $M in
  # (-polygons: a geometry null or absent, not valid, empty, or not a polygon gives {g, geometry: the error}, at the
  # end; geo_check)
  polygons) geo_check "$1" "$T/p.bsup" "$T/pbad.bsup" g=g area,nonempty
            "$S" $I -o "$T/s.bsup" -c "spatial.build_segments" "$T/p.bsup" ;;
  dissolve) "$S" $IB -o "$T/s.bsup" -c "spatial.build_cancel" "$1" ;;
  segments) "$S" -o "$T/s.bsup" -c "values {g, x1, y1, x2, y2}" "$1" ;;
esac
# sids in a fixed order, so that every ring starts at the same point from run to run
"$S" -o "$T/sid.bsup" -c "sort g, x1, y1, x2, y2 | count {...this, sid}" "$T/s.bsup"
# no segment (an empty input, or segments that all cancel out): no polygon, an empty output
m=$("$S" -f line -c "aggregate count()" "$T/sid.bsup")
if [ -z "$m" ] || [ "$m" = 0 ]; then
  if [ -s "$T/pbad.bsup" ]; then "$S" -o "$2" -c "sort g" "$T/pbad.bsup"; else "$S" -o "$2" -c "values 1 | where false"; fi
  echo "geo-build: 0 segments, no polygon" >&2
  exit 0
fi
"$S" db -attach "$L" load -q -use geo_bseg "$T/sid.bsup"
q "spatial.build_succ | load geo_bnode"
# a segment without successor: the boundary is not closed (an error in the segments, not a gap to hide)
n=$("$S" db -attach "$L" -f line -c "from geo_bseg | values sid | join (from geo_bnode | values sid) as {A, B} on A = B | aggregate count()")
m=$("$S" db -attach "$L" -f line -c "from geo_bseg | aggregate count()")
[ "$n" = "$m" ] || { echo "geo-build: $((m - n)) segments without a successor (open boundary)" >&2; exit 1; }
setnodes() {  # FILE: geo_bnode replaced by the nodes of FILE
  "$S" -o "$T/n2.bsup" -c "values {sid, g, x, y, nxt, lab, p, d}" "$1"
  "$S" db -attach "$L" drop -q -f geo_bnode > /dev/null
  "$S" db -attach "$L" create -q -orderby sid geo_bnode
  "$S" db -attach "$L" load -q -use geo_bnode "$T/n2.bsup"
}
tour() {  # OP: rounds until no change, the table replaced each time
  i=0
  while :; do
    i=$((i + 1))
    "$S" db -attach "$L" $IB -o "$T/n.bsup" -c "$1" < /dev/null
    c=$("$S" -f line -c "where ch | aggregate count()" "$T/n.bsup")
    setnodes "$T/n.bsup"
    [ -n "$c" ] && [ "$c" != 0 ] || break
    [ $i -lt 64 ] || { echo "geo-build: $1 does not converge" >&2; exit 1; }
  done
  echo "$i"
}
split() {  # geo_bnode labelled -> $T/sp.bsup (spatial.build_split) and $T/aff.bsup (the labels of the rings cut);
           # prints the number of segments whose successor changed
  "$S" db -attach "$L" $IB -o "$T/sp.bsup" -c "spatial.build_split" < /dev/null
  "$S" -o "$T/aff.bsup" -c "where ch | values {lab:old} | distinct this" "$T/sp.bsup"
  c=$("$S" -f line -c "aggregate count()" "$T/aff.bsup")
  [ -z "$c" ] || [ "$c" = 0 ] || c=$("$S" -f line -c "where ch | aggregate count()" "$T/sp.bsup")
  echo "${c:-0}"
}
ns=0  # segments whose successor changed at a pinch (spatial.build_split)
rounds() {  # steps 2-4 by pointer doubling, on the rings of geo_bnode -> geo_brings (appended)
  r1=$(tour spatial.build_lab_round)
  # rings that pass a vertex more than once are cut there, then labelled again (once is enough; at most 4 times)
  j=0
  while :; do
    c=$(split) || { echo "geo-build: spatial.build_split failed" >&2; exit 1; }
    [ "$c" != 0 ] || break
    j=$((j + 1)); [ $j -le 4 ] || { echo "geo-build: spatial.build_split does not converge" >&2; exit 1; }
    ns=$((ns + c))
    # only the rings cut are labelled again: the others keep their label (p := nxt, in the same ring)
    "$S" -o "$T/n.bsup" -c "from '$T/sp.bsup'
      | left join (from '$T/aff.bsup' | values {lab, a:true}) as {N, A} on N.old = A.lab
      | values {...N, lab:coalesce(A?.a, false) ? N.sid : N.old}" < /dev/null
    setnodes "$T/n.bsup"
    r1=$((r1 + $(tour spatial.build_lab_round)))
  done
  "$S" db -attach "$L" $IB -o "$T/n.bsup" -c "spatial.build_cut" < /dev/null
  setnodes "$T/n.bsup"
  r2=$(tour spatial.build_rank_round)
  q "spatial.build_rings | load geo_brings"
}
rec() {  # geo_bnode -> $T/rec.bsup (spatial.build_rings_rec), stops on a failed walk
  "$S" db -attach "$L" $IB -I "$P/geo-build-rec.spq" -o "$T/rec.bsup" -c "spatial.build_rings_rec" < /dev/null
  e=$("$S" -f line -c "values is_error(this) ? true : is_error(ring) or is_error(a2) or is_error(sids)
    | where this | aggregate count()" "$T/rec.bsup")
  [ -z "$e" ] || [ "$e" = 0 ] || { echo "geo-build: $e walks failed in the recursive query (no output)" >&2; exit 1; }
}
r1=0 r2=0
if [ -n "${GEO_RECURSIVE:-}" ]; then
  # steps 2-4 in one recursive query (lib/geo-build-rec.spq: needs a SuperDB build with get()) for the rings it can
  # build: every ring of a g whose successor graph is degenerate (a segment with two predecessors) is left to the
  # rounds below
  "$S" db -attach "$L" -o "$T/all.bsup" -c "from geo_bnode" < /dev/null
  rec
  # rings that pass a vertex more than once: their segments get the labels of the walk, spatial.build_split cuts them,
  # and the walk runs again on the segments of those rings only (the other rings are kept as they are)
  j=0 RK=
  while [ -s "$T/rec.bsup" ]; do
    "$S" -o "$T/lab.bsup" -c "unnest s:=sids with lab | values {sid:s, lab}" "$T/rec.bsup"
    "$S" -o "$T/n.bsup" -c "from '$T/all.bsup'
      | join (from '$T/lab.bsup') as {N, B} on N.sid = B.sid | values {...N, lab:B.lab}" < /dev/null
    setnodes "$T/n.bsup"
    c=$(split)
    j=$((j + 1)); cp "$T/rec.bsup" "$T/rk$j.bsup"
    [ "$c" != 0 ] || { RK="$RK $T/rk$j.bsup"; break; }
    [ $j -le 4 ] || { echo "geo-build: spatial.build_split does not converge" >&2; exit 1; }
    ns=$((ns + c))
    "$S" -o "$T/rk$j.bsup" -c "from '$T/rec.bsup'
      | left join (from '$T/aff.bsup' | values {lab, a:true}) as {R, A} on R.lab = A.lab
      | where not coalesce(A?.a, false) | values R" < /dev/null
    RK="$RK $T/rk$j.bsup"
    "$S" -o "$T/n.bsup" -c "from '$T/sp.bsup'
      | join (from '$T/aff.bsup') as {N, A} on N.old = A.lab | values N" < /dev/null
    setnodes "$T/n.bsup"
    rec
  done
  "$S" db -attach "$L" create -q -orderby sid geo_bcov
  if [ -n "$RK" ]; then
    "$S" -o "$T/rr.bsup" -c "values {g, lab, a2, ring}" $RK
    "$S" db -attach "$L" load -q -use geo_brings "$T/rr.bsup"
    "$S" -o "$T/cov.bsup" -c "unnest sids | values {sid:this}" $RK
    "$S" db -attach "$L" load -q -use geo_bcov "$T/cov.bsup"
  fi
  setnodes "$T/all.bsup"
  "$S" db -attach "$L" -o "$T/n.bsup" -c "from geo_bnode
    | left join (from geo_bcov | values {sid, c:true}) as {N, C} on N.sid = C.sid
    | where not coalesce(C?.c, false) | values N" < /dev/null
  nr=$("$S" -f line -c "aggregate count()" "$T/n.bsup")
  if [ -n "$nr" ] && [ "$nr" != 0 ]; then
    echo "geo-build: $nr segments of degenerate groups (a segment with two predecessors) left to the rounds" >&2
    setnodes "$T/n.bsup"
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
  "$S" db -attach "$L" $I -o /dev/null -c "from shells | spatial.prepare_locate" < /dev/null
  "$S" db -attach "$L" -o "$T/hp.bsup" -c "from geo_brings | where a2 < 0.0
    | values {pid:lab, lon:(ring[0][0] + ring[1][0])::float64 / 2e7, lat:(ring[0][1] + ring[1][1])::float64 / 2e7}"
  "$S" db -attach "$L" create -q -orderby pid pts
  "$S" db -attach "$L" load -q -use pts "$T/hp.bsup"
  "$S" db -attach "$L" $I -o "$T/loc.bsup" -c "from pts | spatial.locate 's'" < /dev/null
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
"$S" db -attach "$L" $I -o "$T/out.bsup" -c "spatial.build_polygons" < /dev/null
geo_emit "values this" "$T/out2.bsup" "$T/out.bsup"
# the polygons, then the rows of -polygons that were not polygons (sorted by g)
if [ -s "$T/pbad.bsup" ]; then
  "$S" -o "$2" -c "fork ( from '$T/out2.bsup' | count {r:this, k} | values {e:0, k, r} )
                       ( from '$T/pbad.bsup' | sort g | count {r:this, k} | values {e:1, k, r} )
                  | sort e, k | values r"
else
  mv "$T/out2.bsup" "$2"
fi
echo "geo-build: $m segments, $r1 label rounds, $r2 rank rounds, $ns successors changed at pinches" >&2
