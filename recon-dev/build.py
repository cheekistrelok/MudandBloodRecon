#!/usr/bin/env python3
"""Recon build: makes the one recon.lua that QuarterMaster loads from the
files in src/ (order: src/MANIFEST.txt).

Each source file is its own scope. Its first line names what it shares:
    --@export name1, name2          (or --@export (none))
The build turns that line into "local name1, name2; do" and closes the file
with "end", so the file's other top-level locals stay private, and the
exported names are visible to every file after it (assign them in the file
without "local": "function name1(...)", "name2 = {...}").
Line N of a source file is line (start + N - 1) of recon.lua; src/LINEMAP.txt
has the starts.

  python build.py               -> ../Recon/recon.lua
                                   (./recon.lua if that folder is not there)
  python build.py --package     -> rebuild and write ../Recon.zip
  python build.py SRC OUT.lua   -> other folders
  python build.py --where 9800  -> which source file and line recon.lua line 9800 is

Before writing, it checks that each file for likely uses of a private name in an earlier
file that is not exported (it would be nil there), and that no file declares
more than 200 locals at its top level.
"""
import os, re, sys, json, zipfile
from io import open
here = os.path.dirname(os.path.abspath(__file__))
argv = sys.argv[1:]
where_n = None
if '--where' in argv:
    i = argv.index('--where'); where_n = int(argv[i + 1]); argv = argv[:i] + argv[i + 2:]
args = [a for a in argv if not a.startswith('--')]
srcdir = args[0] if args else os.path.join(here, 'src')
ws = os.path.join(here, '..', 'Recon')
outfile = args[1] if len(args) > 1 else os.path.join(ws if os.path.isdir(ws) else here, 'recon.lua')

def strip(code):
    """code with comments and strings blanked (line breaks kept)"""
    out, i, n = [], 0, len(code)
    while i < n:
        c = code[i]
        if code.startswith('--', i):
            m = re.match(r'--\[(=*)\[', code[i:i + 20])
            if m:
                j = code.find(']' + m.group(1) + ']', i); j = n if j < 0 else j + len(m.group(1)) + 2
                out.append('\n' * code.count('\n', i, j)); i = j
            else:
                j = code.find('\n', i); i = n if j < 0 else j
            continue
        m = re.match(r'\[(=*)\[', code[i:i + 20])
        if m:
            j = code.find(']' + m.group(1) + ']', i); j = n if j < 0 else j + len(m.group(1)) + 2
            out.append(' "" ' + '\n' * code.count('\n', i, j)); i = j; continue
        if c in '"\'':
            j = i + 1
            while j < n and code[j] != c and code[j] != '\n':
                j += 2 if code[j] == '\\' else 1
            out.append(' "" '); i = j + 1; continue
        out.append(c); i += 1
    return ''.join(out)

def manifest():
    return [l.strip() for l in open(os.path.join(srcdir, 'MANIFEST.txt'), encoding='utf-8')
            if l.strip() and not l.strip().startswith('#')]

def top_locals(code):
    found = []
    for line in code.split('\n'):
        m = re.match(r'local\s+function\s+([A-Za-z_]\w*)', line)
        if m: found.append(m.group(1)); continue
        m = re.match(r'local\s+([A-Za-z_][\w\s,]*?)\s*(=|;|$)', line)
        if m: found += [x.strip() for x in m.group(1).split(',') if x.strip()]
    return found

def check(files):
    errors, active = [], 0
    stripped = {name: strip(text) for name, _, text in files}
    locals_by_file = {name: top_locals(code) for name, code in stripped.items()}
    # Exclude named table keys and locally declared variables/parameters
    # from the cross-module private-name heuristic.
    uses = {}
    for name, code in stripped.items():
        declarations = re.findall(r'\blocal\s+([A-Za-z_]\w*(?:[ \t]*,[ \t]*[A-Za-z_]\w*)*)', code)
        declarations += re.findall(r'\bfunction\s*[\w.:]*\s*\(([^)]*)\)', code)
        code = re.sub(r'([{,;]\s*)[A-Za-z_]\w*\s*=(?!=)', r'\1=', code)
        names = set(re.findall(r'(?<![\w:.])\b[A-Za-z_]\w*', code))
        uses[name] = names - set(re.findall(r'\w+', ' '.join(declarations)))
    for k, (name, exports, text) in enumerate(files):
        code = stripped[name]
        private = [n for n in top_locals(code) if n not in exports]
        active += len(exports)
        if active + len(set(private)) > 190:
            errors.append('%s: %d locals active at once (Lua allows 200)' % (name, active + len(set(private))))
        for n in set(private):
            for other, oex, otext in files[k + 1:]:
                if n in locals_by_file[other] or n in oex: break
                if n in uses[other]:
                    errors.append('%s uses %s, a private local of %s: export it there' % (other, n, name)); break
    return errors

def build():
    files = []
    for name in manifest():
        text = open(os.path.join(srcdir, name), encoding='utf-8', newline='').read()
        first, _, rest = text.partition('\n')
        m = re.match(r'--@export\s*(.*)$', first.strip())
        if not m: sys.exit('%s: the first line must be --@export ...' % name)
        ex = [] if m.group(1).strip() in ('', '(none)') else [x.strip() for x in m.group(1).split(',') if x.strip()]
        files.append((name, ex, rest))
    errors = check(files)
    if errors:
        print('\n'.join(errors)); sys.exit('build stopped: %d problem(s)' % len(errors))
    parts, linemap, line = [], [], 1
    for name, ex, rest in files:
        head = ('local ' + ', '.join(ex) + '; ' if ex else '') + 'do  -- src/' + name
        body = rest if rest.endswith('\n') else rest + '\n'
        chunk = head + '\n' + body + 'end\n'
        n = chunk.count('\n')
        linemap.append((line, line + n - 1, name))
        line += n
        parts.append(chunk)
    open(outfile, 'w', encoding='utf-8', newline='').write(''.join(parts))
    with open(os.path.join(srcdir, 'LINEMAP.txt'), 'w',encoding='utf-8',newline='') as f:
        f.write(u'# recon.lua lines -> source file; line N of the file = start + N - 1 (made by build.py)\n')
        for a, b, name in linemap: f.write(u'%6d-%-6d %s\n' % (a, b, name))
    print('built %s: %d files, %d lines' % (outfile, len(linemap), line - 1))

def where(n):
    for row in open(os.path.join(srcdir, 'LINEMAP.txt')):
        if row.startswith('#'): continue
        rng, name = row.split()
        a, b = map(int, rng.split('-'))
        if a <= n <= b:
            if n == b: print('recon.lua:%d = the end of src/%s' % (n, name))
            else: print('recon.lua:%d = src/%s:%d' % (n, name, n - a + 1))
            return
    print('line %d not found' % n)

def package():
    folder = os.path.abspath(ws)
    with open(os.path.join(folder, 'mod.json'), encoding='utf-8') as f:
        mod = json.load(f)
    with open(os.path.join(folder, 'qm.toml'), encoding='utf-8') as f:
        manifest_text = f.read()
    if mod['id'] != 'recon' or 'version = "' + mod['version'] + '"' not in manifest_text:
        sys.exit('Check Recon ID and version in both manifests')
    if 'asset = "Recon.zip"' not in manifest_text:
        sys.exit('Publish asset must match Recon.zip')
    path = os.path.join(os.path.dirname(folder), 'Recon.zip')
    files = ['mod.json', 'qm.toml', 'recon.lua']
    for base, dirs, names in os.walk(os.path.join(folder, 'assets')):
        for name in names:
            if name.lower().endswith(('.png', '.wav', '.mp3')):
                files.append(os.path.relpath(os.path.join(base, name), folder))
    with zipfile.ZipFile(path, 'w', zipfile.ZIP_DEFLATED) as z:
        for name in sorted(files):
            z.write(os.path.join(folder, name), 'Recon/' + name.replace(os.sep, '/'))
    with zipfile.ZipFile(path) as z:
        if z.testzip() or len(z.namelist()) != len(files):
            sys.exit('Archive verification failed')
    print('Packaged Recon %s (%d files)' % (mod['version'], len(files)))

if where_n is not None:
    where(where_n)
else:
    build()
    if '--package' in argv:
        if args: sys.exit('Use --package without custom paths')
        package()
