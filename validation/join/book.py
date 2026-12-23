# usage: python3 -I validation/join/book.py doc/book-spatial/src ops.txt workdir
# Every query of the book run with super db that calls an operator reading a table (ops.txt, from tables.py): the
# same query under super -c, each table of the database in a file of its name in the working directory, must stop
# with the error of "from t@main" (unknown argument "commit") and print nothing.  Before the fix, 24 of them printed
# a wrong result (the table reread once per input row).  The book's runner checks the output under super db.
import re, glob, os, subprocess, sys, shutil, tempfile
src, opsf, work = sys.argv[1], sys.argv[2], sys.argv[3]
ops = [l.split()[1] for l in open(opsf) if l.strip()]
env0 = dict(os.environ, LC_ALL='C')
n = bad = 0
for f in sorted(glob.glob(src + '/**/*.md', recursive=True)):
    rel = os.path.relpath(f, src)
    t = open(f).read()
    if 'super db' not in t:
        continue
    home = tempfile.mkdtemp(dir=work)
    env = dict(env0, HOME=home)
    for m in re.finditer(r'```mdtest-input ([^\n]+)\n(.*?)```', t, re.S):
        p = os.path.join(home, m.group(1).strip())
        os.makedirs(os.path.dirname(p), exist_ok=True)
        open(p, 'w').write(m.group(2))
    for m in re.finditer(r'```mdtest-command([^\n]*)\n(.*?)```', t, re.S):
        d = re.search(r'dir=(\S+)', m.group(1))
        cwd = os.path.join(src, d.group(1)) if d else src
        cmd, line = m.group(2), t[:m.start()].count('\n') + 1
        subprocess.run(['sh', '-c', cmd], cwd=cwd, env=env, capture_output=True)
        stm, cur = [], ''
        for l in cmd.split('\n'):
            cur = cur + ('\n' if cur else '') + l
            if cur.count('"') % 2 == 0 and not cur.endswith('\\'):
                stm.append(cur)
                cur = ''
        pre = '\n'.join(x for x in stm if re.match(r'^\w+=', x))
        for q in stm:
            if not q.startswith('super db -attach ~/lake') or ' -c ' not in q or re.search(r'\b(load|create|init|drop)\b', q):
                continue
            # an operator called (a table of the same name read at the head, as from geo_contacts, is not one)
            if not any(re.search(r'(?<!from )\b' + o + r'\b(?!@)', q) for o in ops):
                continue
            lake = os.path.join(home, 'lake')
            D = os.path.join(home, 'files')
            shutil.rmtree(D, ignore_errors=True)
            shutil.copytree(cwd, D)
            ls = subprocess.run(['super', 'db', '-attach', lake, 'ls'], env=env, capture_output=True, text=True).stdout
            for p in [l.split()[0] for l in ls.splitlines() if l.strip()]:
                with open(os.path.join(D, p), 'w') as o:
                    subprocess.run(['super', 'db', '-attach', lake, '-s', '-c', 'from ' + p], env=env, stdout=o)
            qc = q.replace('super db -attach ~/lake', 'super -i sup', 1)
            b = subprocess.run(['sh', '-c', pre + '\n' + qc], cwd=D, env=env, capture_output=True, text=True, timeout=600)
            n += 1
            ok = b.returncode != 0 and b.stdout == '' and 'unknown argument "commit"' in b.stderr
            if not ok:
                bad += 1
                print(f"FAILED  {rel}:{line}: super -c gives {'output' if b.stdout else 'another error'}: "
                      f"{(b.stdout or b.stderr).strip().splitlines()[0][:120] if (b.stdout or b.stderr).strip() else ''}")
print(f"{'ok' if bad == 0 else 'FAILED'}      {n} queries of the book, {bad} not refused under super -c")
sys.exit(1 if bad else 0)
