# usage: python3 -I dgeq-turnout.py RESULTS.zip SECTIONS.zip OUT.jsonl SHPDIR
# Reads the results by polling station of Élections Québec (general election of 2022, one CSV per riding, in Latin-1
# or UTF-8) and writes, for each row, only the riding code, the section (S.V.), the electors on the list (É.I.) and
# the valid (B.V.) and rejected (B.R.) ballots: the columns of the candidates are never read out.  Extracts the
# shapefile of the polling sections into SHPDIR.  Used by fetch-stats.sh.
import csv, io, json, os, sys, zipfile

res, sec, dst, shp = sys.argv[1:5]
n = 0
with zipfile.ZipFile(res) as z, open(dst, 'w') as out:
    for name in sorted(z.namelist()):
        if not name.lower().endswith('.csv'):
            continue
        raw = z.read(name)
        try:
            text = raw.decode('utf-8-sig')
        except UnicodeDecodeError:
            text = raw.decode('latin1')
        rows = csv.reader(io.StringIO(text), delimiter=';')
        hdr = [c.strip() for c in next(rows)]
        hdr[0] = 'Code'   # (one file names its first column "S")
        ix = {k: hdr.index(k) for k in ('Code', 'S.V.', 'É.I.', 'B.V.', 'B.R.')}
        for row in rows:
            if len(row) < len(hdr):
                continue
            out.write(json.dumps({'cep': row[ix['Code']], 'sv': row[ix['S.V.']], 'ei': row[ix['É.I.']],
                                  'bv': row[ix['B.V.']], 'br': row[ix['B.R.']]}) + '\n')
            n += 1
os.makedirs(shp, exist_ok=True)
with zipfile.ZipFile(sec) as z:
    for name in z.namelist():
        if name.startswith('Section_de_vote.'):
            with open(os.path.join(shp, os.path.basename(name)), 'wb') as f:
                f.write(z.read(name))
print(n, file=sys.stderr)
