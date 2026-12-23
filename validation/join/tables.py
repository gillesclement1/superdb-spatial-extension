# usage: python3 -I validation/join/tables.py lib [check | pin]
# The operators of lib/ that read a table of the database, directly or through another operator: one line each,
# "file op nparams tables".  With check: every read of a table in lib/ is "from <table>@main", else exit 1.  With
# pin: rewrites every "from <table>" of lib/*.spq (outside comments and strings) as "from <table>@main".
# Why: super -c reads a file of the table's name instead, and reruns a from that follows the input (in the body of
# an op, in a branch of fork, on the right of a join) once per input row: wrong results.  "from t@main" runs only
# under super db; super -c refuses it at once (unknown argument "commit").
import re, sys, glob, os

def code(line):
    c = line.split('--')[0]
    return re.sub(r'"(\\.|[^"])*"|\'(\\.|[^\'])*\'', 'S', c)

lib = sys.argv[1]
if sys.argv[2:] == ['pin']:
    for f in sorted(glob.glob(lib + '/*.spq')):
        out = []
        for line in open(f):
            i, q, cut = 0, None, len(line)
            while i < len(line):
                ch = line[i]
                if q:
                    if ch == '\\':
                        i += 2
                        continue
                    if ch == q:
                        q = None
                elif ch in '"\'':
                    q = ch
                elif line.startswith('--', i):
                    cut = i
                    break
                i += 1
            parts = re.split(r'("(?:\\.|[^"])*"|\'(?:\\.|[^\'])*\')', line[:cut])
            for k in range(0, len(parts), 2):
                parts[k] = re.sub(r'\bfrom(\s+)(\w+)\b(?![@\w])', r'from\1\2@main', parts[k])
            out.append(''.join(parts) + line[cut:])
        open(f, 'w').write(''.join(out))
    sys.exit(0)
defs, bad = {}, []
for f in sorted(glob.glob(lib + '/*.spq')):
    cur = None
    for n, line in enumerate(open(f), 1):
        m = re.match(r'^(op|fn|let|const|type)\s+(\w+)\s*([^:]*):', line)
        if m:
            cur = (m.group(2), m.group(1), os.path.basename(f), m.group(3).strip())
            defs[cur] = ''
        c = code(line)
        for t in re.finditer(r'\bfrom\s+(\w+)(@main)?', c):
            if not t.group(2):
                bad.append(f"{os.path.basename(f)}:{n}: from {t.group(1)} (not @main)")
        if cur:
            defs[cur] += c
ops = {k[0]: (k[2], k[3], v) for k, v in defs.items() if k[1] == 'op'}
direct = {n: set(re.findall(r'\bfrom\s+(\w+)', b)) for n, (f, p, b) in ops.items()}
calls = {n: set(x for x in re.findall(r'\b(\w+)\b', b) if x in ops and x != n) for n, (f, p, b) in ops.items()}
reads = {}
def tables(n, seen=()):
    if n in reads:
        return reads[n]
    s = set(direct[n])
    for c in calls[n]:
        if c not in seen:
            s |= tables(c, seen + (n,))
    reads[n] = s
    return s
if len(sys.argv) > 2:
    for b in bad:
        print(b)
    sys.exit(1 if bad else 0)
for n in sorted(ops):
    if tables(n) and not n.startswith('_'):
        f, p, b = ops[n]
        print(f, n, len([x for x in p.split(',') if x.strip()]), ' '.join(sorted(tables(n))))
