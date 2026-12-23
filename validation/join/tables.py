# usage: python3 -I validation/join/tables.py lib [check | pin]
# The operators of lib/ that read a table of the database, directly or through another operator: one line each,
# "file op nparams tables".  With check: every read of a table in lib/ is "from <table>@main", else exit 1.  With
# pin: rewrites every "from <table>" of lib/*.spq as "from <table>@main", or, if a from has another form, rewrites
# nothing and exits 1.
# Why: super -c reads a file of the table's name instead, and reruns a from that follows the input (in the body of
# an op, in a branch of fork, on the right of a join) once per input row: wrong results.  "from t@main" runs only
# under super db; super -c refuses it at once (unknown argument "commit").
# Both modes read the code the same way, character by character: strings ('…', "…") and comments (-- to the end of
# the line, outside a string) are left out.  A from must be followed, on its line, by the name of a table; these
# are refused, by check and by pin: a from at the end of a line, a from followed by a string, eval(…) or anything
# but a name, a from of a parameter of the operator, and a from of a named query (WITH … AS, let).
import re, sys, glob, os


def parts(line):
    """[(is_code, text)] of a line, and its comment (from -- outside a string to the end of the line)."""
    out, i, start, q = [], 0, 0, None
    while i < len(line):
        ch = line[i]
        if q:
            if ch == '\\':
                i += 2
                continue
            if ch == q:
                out.append((False, line[start:i + 1]))
                start, q = i + 1, None
        elif ch in '"\'':
            out.append((True, line[start:i]))
            start, q = i, ch
        elif line.startswith('--', i):
            out.append((True, line[start:i]))
            return out, line[i:]
        i += 1
    out.append((q is None, line[start:]))
    return out, ''


# the keyword: followed by a space or the end of the code (from: and collect(from) are a field named from)
FROM = re.compile(r'(?<![.\w])from(?=\s|$)', re.I)


def scan(lib):
    """Per file: its lines, split; the reads of tables {file, line, part, start, end, name, pinned}; the problems."""
    files, reads, bad = {}, [], []
    for f in sorted(glob.glob(lib + '/*.spq')):
        base, lines = os.path.basename(f), []
        params, named = set(), set()
        text = open(f).read()
        named |= {m.group(1).lower() for m in re.finditer(r'\bwith\s+(\w+)\s+as\s*\(', text, re.I)}
        named |= {m.group(1).lower() for m in re.finditer(r'^let\s+(\w+)', text, re.M)}
        for n, line in enumerate(text.splitlines(keepends=True), 1):
            m = re.match(r'^op\s+\w+\s*([^:(]*):', line)
            if m:
                params = {p.strip().lower() for p in m.group(1).split(',') if p.strip()}
            elif re.match(r'^(fn|let|const|type)\b', line):
                params = set()
            ps, com = parts(line)
            lines.append((ps, com))
            for k, (is_code, t) in enumerate(ps):
                if not is_code:
                    continue
                for m in FROM.finditer(t):
                    rest = t[m.end():]
                    w = re.match(r'(\s+)(\w+)(@main)?\b', rest)
                    where = f"{base}:{n}"
                    if not rest.strip():
                        nxt = ps[k + 1][1] if k + 1 < len(ps) else ''
                        bad.append(f"{where}: from {'followed by a string' if nxt else 'at the end of a line'}")
                    elif not w or rest[w.end():w.end() + 1] == '(':
                        bad.append(f"{where}: from followed by {rest.strip()[:20]!r}, not the name of a table")
                    elif w.group(2).lower() in params:
                        bad.append(f"{where}: from {w.group(2)}, a parameter of the operator")
                    elif w.group(2).lower() in named:
                        bad.append(f"{where}: from {w.group(2)}, a named query (WITH or let)")
                    else:
                        reads.append({'file': f, 'line': n - 1, 'part': k, 'start': m.end() + len(w.group(1)),
                                      'end': m.end() + w.end(2), 'name': w.group(2), 'pinned': bool(w.group(3))})
        files[f] = lines
    return files, reads, bad


lib = sys.argv[1]
mode = sys.argv[2] if len(sys.argv) > 2 else ''
files, reads, bad = scan(lib)
if mode in ('check', 'pin'):
    for b in bad:
        print(b)
    if mode == 'check':
        for r in reads:
            if not r['pinned']:
                print(f"{os.path.basename(r['file'])}:{r['line'] + 1}: from {r['name']} (not @main)")
        sys.exit(1 if bad or any(not r['pinned'] for r in reads) else 0)
    if bad:
        print("pin: nothing rewritten")
        sys.exit(1)
    todo = {}
    for r in reads:
        if not r['pinned']:
            todo.setdefault((r['file'], r['line'], r['part']), []).append(r['end'])
    for f, lines in files.items():
        out = []
        for n, (ps, com) in enumerate(lines):
            s = ''
            for k, (is_code, t) in enumerate(ps):
                for e in sorted(todo.get((f, n, k), []), reverse=True):
                    t = t[:e] + '@main' + t[e:]
                s += t
            out.append(s + com)
        new = ''.join(out)
        if new != open(f).read():
            open(f, 'w').write(new)
    sys.exit(0)

# the operators, and the tables each reads, directly or through another operator
defs = {}
for f, lines in files.items():
    cur = None
    for ps, com in lines:
        line = ''.join(t for _, t in ps)
        m = re.match(r'^(op|fn|let|const|type)\s+(\w+)\s*([^:]*):', line)
        if m:
            cur = (m.group(2), m.group(1), os.path.basename(f), m.group(3).strip())
            defs[cur] = ''
        if cur:
            defs[cur] += ''.join(t if c else 'S' for c, t in ps)
ops = {k[0]: (k[2], k[3], v) for k, v in defs.items() if k[1] == 'op'}
direct = {n: set(re.findall(r'\bfrom\s+(\w+)', b)) for n, (f, p, b) in ops.items()}
calls = {n: set(x for x in re.findall(r'\b(\w+)\b', b) if x in ops and x != n) for n, (f, p, b) in ops.items()}
reach = {}


def tables(n, seen=()):
    if n in reach:
        return reach[n]
    s = set(direct[n])
    for c in calls[n]:
        if c not in seen:
            s |= tables(c, seen + (n,))
    reach[n] = s
    return s


for n in sorted(ops):
    if tables(n) and not n.startswith('_'):
        f, p, b = ops[n]
        print(f, n, len([x for x in p.split(',') if x.strip()]), ' '.join(sorted(tables(n))))
