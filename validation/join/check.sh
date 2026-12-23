#!/bin/sh
# usage: sh validation/join/check.sh WORKDIR   (about 4 minutes)
# The operators that read a table of the database run only under super db, and read its branch main.
#   - the cases of tables.py (test-tables.sh);
#   - every read of a table in lib/ is "from <table>@main" (tables.py check);
#   - each operator that reads a table, directly or through another (tables.py): under super -c, one error,
#     unknown argument "commit", and nothing printed; under super db, not that error;
#   - each query of the book that calls one, under super -c on files of the tables' names: refused (book.py).
# Before: super -c read a file of the table's name and reread it once per input row (wrong results).
set -eu
export LC_ALL=C
cd "$(dirname "$0")/../.."
S=${SUPER:-super}
W=$1/join; rm -rf "$W"; mkdir -p "$W/empty" "$W/book"
failed=0
sh validation/join/test-tables.sh "$W" || failed=1
if python3 -I validation/join/tables.py lib check > "$W/static.txt"; then echo "ok      every table read in lib/ is from <table>@main"
else echo "FAILED  table reads without @main: $(wc -l < "$W/static.txt" | tr -d ' ') ($(head -1 "$W/static.txt"))"; failed=1; fi
python3 -I validation/join/tables.py lib > "$W/ops.txt"
I=""; for f in lib/*.spq; do I="$I -I $PWD/$f"; done
$S db init -q "$W/lake" > /dev/null
n=0; nb=0
while read -r file op np tables; do
  a=""; k=0; while [ $k -lt "$np" ]; do a="$a${a:+, }null"; k=$((k + 1)); done
  q="values {} | $op $a"
  (cd "$W/empty" && $S -i sup $I -s -c "$q" > "$W/out.txt" 2> "$W/err.txt") && rc=0 || rc=$?
  db=$($S db -attach "$W/lake" $I -s -c "$q" 2>&1 | grep -c 'unknown argument "commit"' || true)
  n=$((n + 1))
  if [ $rc = 0 ] || [ -s "$W/out.txt" ] || ! grep -q 'unknown argument "commit"' "$W/err.txt" || [ "$db" != 0 ]; then
    echo "FAILED  $op ($file): super -c not refused with unknown argument \"commit\", or super db refused"; nb=$((nb + 1))
  fi
done < "$W/ops.txt"
if [ $nb = 0 ]; then echo "ok      $n operators that read a table: refused under super -c, compiled under super db"
else failed=1; fi
python3 -I validation/join/book.py doc/book-spatial/src "$W/ops.txt" "$W/book" || failed=1
exit $failed
