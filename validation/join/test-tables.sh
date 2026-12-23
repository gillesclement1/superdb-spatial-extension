#!/bin/sh
# usage: sh validation/join/test-tables.sh WORKDIR
# The cases of tables.py: what check refuses, what pin rewrites, and what pin refuses without rewriting.
set -eu
cd "$(dirname "$0")/../.."
T=$1/tables; rm -rf "$T"; mkdir -p "$T"
failed=0
# case NAME EXPECT_CHECK(0|1) EXPECT_PIN(0|1) EXPECT_AFTER_PIN(file text, or "same") TEXT
case_() {
  name=$1 ec=$2 ep=$3 after=$4 text=$5
  rm -rf "$T/lib"; mkdir -p "$T/lib"; printf '%s\n' "$text" > "$T/lib/a.spq"
  python3 -I validation/join/tables.py "$T/lib" check > "$T/c.txt" 2>&1 && c=0 || c=1
  cp "$T/lib/a.spq" "$T/before.spq"
  python3 -I validation/join/tables.py "$T/lib" pin > "$T/p.txt" 2>&1 && p=0 || p=1
  [ "$after" = same ] && after=$text
  if [ "$c" = "$ec" ] && [ "$p" = "$ep" ] && [ "$(cat "$T/lib/a.spq")" = "$after" ]; then echo "ok      tables.py: $name"
  else echo "FAILED  tables.py: $name (check $c, pin $p, after: $(cat "$T/lib/a.spq"))"; failed=1; fi
}
case_ "pinned: accepted, unchanged" 0 0 same "op a: ( from geo_z@main | count() )"
case_ "not pinned: refused by check, pinned by pin" 1 0 "op a: ( from geo_z@main | count() )" "op a: ( from geo_z | count() )"
case_ "-- inside a string is not a comment" 1 0 "op a: ( values 'a -- b' | from geo_z@main )" "op a: ( values 'a -- b' | from geo_z )"
case_ "from inside a string or a comment: left alone" 0 0 same "op a: ( values 'from geo_z' | values \"from x\" ) -- from geo_y"
case_ "a field named from: not a read" 0 0 same "op a: ( values {to:1, from:null} | aggregate nb:=collect(from) | values r.from )"
case_ "from at the end of a line" 1 1 same "op a: ( values 1 | from
  geo_z )"
case_ "from eval(...)" 1 1 same "op a: ( from eval('geo_z') )"
case_ "from a string" 1 1 same "op a: ( from 'geo_z' )"
case_ "from a parameter of the operator" 1 1 same "op a T, U: ( from T | count() )"
case_ "from a named query (WITH)" 1 1 same "op a: ( WITH t AS (SELECT 1 AS x) SELECT x FROM t )"
case_ "from a named query (let)" 1 1 same "let q = (values 1)
op a: ( from q )"
case_ "one bad from: pin rewrites nothing" 1 1 same "op a: ( from geo_z | count() )
op b T: ( from T )"
exit $failed
