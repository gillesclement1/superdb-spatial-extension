"""A parameter of a SuperSQL function is visible only in the first stage of a subquery written in the function
([unnest ... | ...]): in the later stages a name is a field of the incoming record, and a parameter that was not put
there (unnest [{p, ...}], with p, values {p, ...}) silently becomes an error "missing" (the defect L10 of
geo-concave.spq).  This check lists every such reference.
usage: python3 -I validation/params/check.py lib      (exit 1 when a reference is found)"""
import glob, re, sys

def strip_comments(s):
    out = []
    for line in s.split('\n'):
        q, res, i = None, '', 0
        while i < len(line):
            c = line[i]
            if q:
                res += c
                if c == '\\':
                    res += line[i + 1:i + 2]; i += 2; continue
                if c == q: q = None
            elif c in '"\'':
                q = c; res += c
            elif line.startswith('--', i):
                break
            else:
                res += c
            i += 1
        out.append(res)
    return '\n'.join(out)

def mask_strings(s):
    return re.sub(r'"(\\.|[^"\\])*"|\'(\\.|[^\'\\])*\'', lambda m: '"' + '_' * (len(m.group()) - 2) + '"', s)

def match(s, i):
    d = 0
    for j in range(i, len(s)):
        if s[j] in '([{': d += 1
        elif s[j] in ')]}': d -= 1
        if d == 0: return j

def split_top(s, ch):
    parts, d, cur = [], 0, ''
    for c in s:
        if c in '([{': d += 1
        if c in ')]}': d -= 1
        if c == ch and d == 0:
            parts.append(cur); cur = ''
        else:
            cur += c
    parts.append(cur)
    return parts

def rec_fields(r):
    out = set()
    for part in split_top(r, ','):
        part = part.strip()
        if not part: continue
        if part.startswith('...'): out.add('*'); continue
        m = re.match(r'(\w+)\s*:(?!=)', part)
        if m: out.add(m.group(1))
        elif re.fullmatch(r'\w+', part): out.add(part)
        else:
            m = re.fullmatch(r'[\w.]+\.(\w+)', part)
            out.add(m.group(1) if m else '?')
    return out

def top_records(t):
    """the record literals at the top level of an expression (the branches of a conditional)"""
    recs, i = [], 0
    while i < len(t):
        if t[i] in '([':
            i = match(t, i) + 1; continue
        if t[i] == '{':
            j = match(t, i); recs.append(rec_fields(t[i + 1:j])); i = j + 1; continue
        i += 1
    return recs

def stage_fields(st, prev):
    """the fields of the records a stage outputs, None when unknown"""
    t = st.strip()
    if t.startswith('values'):
        e = t[len('values'):].strip()
        if e.startswith('{') and match(e, 0) == len(e) - 1:
            return rec_fields(e[1:-1])
        recs = top_records(e)
        if recs and not re.search(r'[?:]\s*[^{\s]', re.sub(r'\{[^{}]*\}|\[[^\[\]]*\]|\([^()]*\)', '', e).replace('? {', '').replace(': {', '')):
            return set.intersection(*recs) | ({'*'} if all('*' in r for r in recs) else set())
        return set.intersection(*recs) if recs else None
    if t.startswith('unnest'):
        m = re.match(r'unnest\s+(?:(\w+)\s*:=)?.*?\bwith\b(.*)$', t, re.S)
        if not m: return None
        return {x.strip() for x in m.group(2).split(',')} | ({m.group(1)} if m.group(1) else set())
    if re.match(r'(where|sort|head|tail|uniq|distinct|pass)\b', t):
        return prev
    m = re.match(r'aggregate\s+(.*?)(?:\bby\b(.*))?$', t, re.S)
    if m:
        out = set()
        for part in split_top(m.group(1) + (',' + m.group(2) if m.group(2) else ''), ','):
            mm = re.match(r'\s*(\w+)\s*:=', part)
            if mm: out.add(mm.group(1))
            elif re.fullmatch(r'\s*\w+\s*', part): out.add(part.strip())
        return out
    return None

found = []
for f in sorted(glob.glob(sys.argv[1] + '/*.spq')):
    s = mask_strings(strip_comments(open(f).read()))
    for m in re.finditer(r'(?m)^fn\s+(\w+)\s*\(([^)]*)\)\s*:\s*\(', s):
        params = [p.strip() for p in m.group(2).split(',') if p.strip()]
        b0 = m.end() - 1
        body = s[b0 + 1:match(s, b0)]
        for sm in re.finditer(r'[\[(]\s*(unnest|from|values|fork)\b', body):
            i = sm.start()
            stages = split_top(body[i + 1:match(body, i)], '|')
            if len(stages) < 2: continue
            st0 = stages[0].strip()
            m0 = re.match(r'unnest\s+\[\s*\{(.*)\}\s*\]\s*$', st0, re.S)
            fields = rec_fields(m0.group(1)) if m0 else (None if st0.startswith('unnest') else stage_fields(st0, None))
            for k, st in enumerate(stages[1:], 1):
                for p in params:
                    for um in re.finditer(r'(?<![\w.])%s(?!\w)' % re.escape(p), st):
                        rest = st[um.end():].lstrip()
                        if rest.startswith(':'): continue          # a record key or an assignment
                        if fields is None or not (p in fields or '*' in fields):
                            line = s[:b0 + 1 + i].count('\n') + 1
                            found.append('%s:%d: fn %s: parameter %s read in stage %d of a subquery'
                                         % (f.split('/')[-1], line, m.group(1), p, k + 1))
                        break
                fields = stage_fields(st, fields)
for x in found: print(x)
print('parameters in subqueries: %d reference(s) found' % len(found))
sys.exit(1 if found else 0)
