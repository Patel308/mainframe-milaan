#!/usr/bin/env python3
"""Small JCL runner. PC ONLY: this is a simulation, not JES2.

  python3 sim/jclrun.py submit src/jcl/EBMONTH.jcl     run a job
  python3 sim/jclrun.py upload FILE DATASET            copy a text file into an 80 byte dataset

It supports only what this project uses. Anything else is a JCL error with a line number.
Datasets are files in run/dsn, the catalog is run/catalog.json, job output goes to spool/.
"""
import json
import os
import re
import subprocess
import sys

DSNDIR, CATALOG, SPOOL = 'run/dsn', 'run/catalog.json', 'spool'
LIBRARIES = {'EBILL.CNTL': 'src/cntl/{}.txt', 'EBILL.PROCLIB': 'src/proc/{}.jcl'}
IGNORED = {'SPACE', 'UNIT'}                       # checked by a mainframe, no meaning on a PC
UTILITIES = {'IDCAMS', 'SORT', 'IEBGENER', 'IEFBR14', 'IKJEFT01'}
NAME = r'[A-Z$#@][A-Z0-9$#@]{0,7}'
DSNAME = rf'{NAME}(?:\.{NAME})*'


class JclError(Exception):
    pass


def fail(line, text):
    raise JclError(f'line {line}: {text}')


# ---------------------------------------------------------------- reading JCL

def split_commas(text):
    """Split at commas that are not inside brackets or quotes."""
    parts, depth, quoted, word = [], 0, False, ''
    for ch in text:
        if ch == "'":
            quoted = not quoted
        if not quoted:
            depth += (ch == '(') - (ch == ')')
            if ch == ',' and depth == 0:
                parts.append(word)
                word = ''
                continue
        word += ch
    return parts + [word] if text else []


def cut_comment(text):
    """Operands end at the first blank that is not inside quotes."""
    quoted = False
    for i, ch in enumerate(text):
        if ch == "'":
            quoted = not quoted
        if ch == ' ' and not quoted:
            return text[:i]
    return text


def read_statements(path):
    """Return a list of dicts: line, name, op, args, data."""
    lines = open(path).read().split('\n')
    out, i = [], 0
    while i < len(lines):
        number, text = i + 1, lines[i].rstrip()
        i += 1
        if not text or text.startswith('//*') or text == '/*':
            continue
        if text == '//':
            break
        if not text.startswith('//'):
            fail(number, f'expected a // statement, found "{text}"')
        if len(text) > 71:
            fail(number, 'text goes past column 71')
        m = re.match(r'//(\S*)\s+(\S+)\s*(.*)$', text)
        if not m:
            fail(number, 'statement has no operation')
        name, op, args = m.groups()
        if op != 'IF':
            args = cut_comment(args)
            while args.endswith(','):
                if i >= len(lines) or not re.match(r'//\s+\S', lines[i]):
                    fail(number, 'a continuation line is missing')
                if len(lines[i].rstrip()) > 71:
                    fail(i + 1, 'text goes past column 71')
                args += cut_comment(lines[i][2:].strip())
                i += 1
        st = dict(line=number, name=name, op=op, args=args, data=None)
        if op == 'DD' and split_commas(args)[:1] == ['*']:
            st['data'] = []
            while i < len(lines) and not lines[i].startswith(('//', '/*')):
                st['data'].append(lines[i].rstrip())
                i += 1
            while st['data'] and not st['data'][-1]:
                st['data'].pop()
        out.append(st)
    return out


def keywords(st):
    """Split 'A,B=C' into positional values and a keyword dictionary."""
    pos, kw = [], {}
    for part in split_commas(st['args']):
        m = re.match(r'([A-Z0-9$#@]+)=(.*)$', part)
        if m:
            kw[m[1]] = m[2]
        else:
            pos.append(part)
    return pos, kw


def expand_proc(call, proc, pos_kw):
    """Return the statements of a cataloged procedure with its symbols filled in."""
    path = LIBRARIES['EBILL.PROCLIB'].format(proc)
    if not os.path.exists(path):
        fail(call['line'], f'procedure {proc} not found')
    body = read_statements(path)
    if not body or body[0]['op'] != 'PROC':
        fail(call['line'], f'procedure {proc} does not start with PROC')
    symbols = keywords(body[0])[1]
    for key, value in pos_kw.items():
        if key == 'COND':
            continue
        if key not in symbols:
            fail(call['line'], f'procedure {proc} has no symbolic parameter {key}')
        symbols[key] = value

    def fill(m):
        if m[1] not in symbols:
            fail(call['line'], f'symbol &{m[1]} in {proc} has no value')
        return symbols[m[1]]
    result = []
    for st in body[1:]:
        if st['op'] == 'PEND':
            break
        result.append({**st, 'line': call['line'], 'args': re.sub(rf'&({NAME})\.?', fill, st['args'])})
    return result


def make_step(st, name, pgm, cond):
    return dict(kind='STEP', line=st['line'], name=name, pgm=pgm, cond=cond, dds={})


def add_dd(step, st, name):
    if not re.fullmatch(NAME, name):
        fail(st['line'], f'bad DD name "{name}"')
    if name in step['dds']:
        fail(st['line'], f'DD {name} appears twice in step {step["name"]}')
    step['dds'][name] = st


def parse_job(path):
    """Return the job name and a list of steps, IFs and ENDIFs."""
    stmts = read_statements(path)
    if not stmts or stmts[0]['op'] != 'JOB':
        fail(1, 'the first statement must be JOB')
    items, step, proc_steps, names, depth = [], None, None, set(), 0
    for st in stmts[1:]:
        op, line = st['op'], st['line']
        if op == 'JCLLIB':
            if st['args'] != 'ORDER=EBILL.PROCLIB':
                fail(line, 'only JCLLIB ORDER=EBILL.PROCLIB is supported')
        elif op == 'IF':
            m = re.fullmatch(r'\((.*)\)\s+THEN', st['args'].strip())
            if not m:
                fail(line, 'expected IF (condition) THEN')
            items.append(dict(kind='IF', line=line, test=parse_condition(line, m[1].strip())))
            depth += 1
            step = proc_steps = None
        elif op == 'ENDIF':
            depth -= 1
            if depth < 0:
                fail(line, 'ENDIF without IF')
            items.append(dict(kind='ENDIF', line=line))
            step = proc_steps = None
        elif op == 'EXEC':
            if not re.fullmatch(NAME, st['name']):
                fail(line, f'bad step name "{st["name"]}"')
            if st['name'] in names:
                fail(line, f'step name {st["name"]} is used twice')
            names.add(st['name'])
            pos, kw = keywords(st)
            cond = parse_cond(line, kw['COND']) if 'COND' in kw else None
            step = proc_steps = None
            if 'PGM' in kw:
                extra = set(kw) - {'PGM', 'COND'}
                if extra or pos:
                    fail(line, f'EXEC parameter not supported: {sorted(extra) or pos}')
                step = make_step(st, st['name'], kw['PGM'], cond)
                items.append(step)
            else:
                proc = kw.pop('PROC', None) or (pos.pop(0) if pos else None)
                if not proc or pos:
                    fail(line, 'EXEC needs PGM= or a procedure name')
                proc_steps, current = {}, None
                for inner in expand_proc(st, proc, kw):
                    if inner['op'] == 'EXEC':
                        ikw = keywords(inner)[1]
                        if set(ikw) != {'PGM'}:
                            fail(line, f'EXEC in procedure {proc} may only use PGM=')
                        current = make_step(inner, f'{st["name"]}.{inner["name"]}', ikw['PGM'], cond)
                        proc_steps[inner['name']] = current
                        items.append(current)
                    elif inner['op'] == 'DD' and current:
                        add_dd(current, inner, inner['name'])
                    else:
                        fail(line, f'{inner["op"]} is not supported inside a procedure')
        elif op == 'DD':
            if proc_steps is not None:
                owner, _, dd = st['name'].partition('.')
                if owner not in proc_steps or not dd:
                    fail(line, 'a DD for a procedure must be named PROCSTEP.DDNAME')
                add_dd(proc_steps[owner], st, dd)
            elif step:
                add_dd(step, st, st['name'])
            else:
                fail(line, 'DD without a step')
        else:
            fail(line, f'{op} is not supported by this runner')
    if depth:
        fail(stmts[-1]['line'], 'ENDIF is missing')
    for item in items:                            # find DD mistakes before anything runs
        for st in item.get('dds', {}).values():
            check_dd(st)
    return stmts[0]['name'], items


# ---------------------------------------------------------------- conditions

COMPARE = {'<': lambda a, b: a < b, '<=': lambda a, b: a <= b, '>': lambda a, b: a > b,
           '>=': lambda a, b: a >= b, '=': lambda a, b: a == b}
WORDS = {'LT': '<', 'LE': '<=', 'GT': '>', 'GE': '>=', 'EQ': '='}


def parse_condition(line, text):
    m = re.fullmatch(rf'(?:({NAME}(?:\.{NAME})?)\.)?RC\s*(<=|>=|<|>|=|\b(?:LT|LE|GT|GE|EQ)\b)\s*(\d+)', text)
    if not m:
        fail(line, f'condition not supported: {text}')
    return m[1], WORDS.get(m[2], m[2]), int(m[3])


def condition_true(test, codes):
    step, op, number = test
    value = codes.get(step, 0) if step else max(codes.values(), default=0)
    return COMPARE[op](value, number)


def parse_cond(line, text):
    m = re.fullmatch(rf'\((\d+),(LT|LE|GT|GE|EQ|NE)(?:,({NAME}(?:\.{NAME})?))?\)', text)
    if not m:
        fail(line, f'COND not supported: {text}')
    return int(m[1]), m[2], m[3]


def cond_says_skip(cond, codes):
    """COND=(4,LT) means: skip this step if 4 is less than an earlier return code."""
    if not cond:
        return False
    number, op, step = cond
    values = [codes[step]] if step in codes else ([] if step else codes.values())
    if op == 'NE':
        return any(number != v for v in values)
    return any(COMPARE[WORDS[op]](number, v) for v in values)


# ---------------------------------------------------------------- datasets

class Catalog:
    def __init__(self):
        self.items = json.load(open(CATALOG)) if os.path.exists(CATALOG) else {}
        self.start = {n: list(v['gens']) for n, v in self.items.items() if v['type'] == 'GDG'}

    def save(self):
        os.makedirs(DSNDIR, exist_ok=True)
        json.dump(self.items, open(CATALOG, 'w'), indent=1, sort_keys=True)

    def path(self, dsn):
        return os.path.join(DSNDIR, dsn)

    def add(self, dsn, **info):
        self.items[dsn] = info
        self.save()

    def remove(self, dsn):
        self.items.pop(dsn, None)
        if os.path.exists(self.path(dsn)):
            os.unlink(self.path(dsn))
        self.save()

    def generation(self, line, base, number):
        """(0) is the newest generation when the job started, (+1) is the next one."""
        if self.items.get(base, {}).get('type') != 'GDG':
            fail(line, f'{base} is not a GDG')
        gens = self.start.get(base, [])
        last = int(gens[-1][1:5]) if gens else 0
        if number == 1:
            return f'{base}.G{last + 1:04d}V00'
        if not gens:
            fail(line, f'{base} has no generation yet')
        return f'{base}.{gens[-1]}'

    def add_generation(self, dsn):
        base, gen = dsn.rsplit('.', 1)
        info = self.items[base]
        info['gens'].append(gen)
        while len(info['gens']) > info['limit']:
            self.remove(f'{base}.{info["gens"].pop(0)}')
        self.save()


def check_dd(st):
    """Check one DD statement and return its keywords."""
    line = st['line']
    pos, kw = keywords(st)
    if pos == ['*'] and not kw:
        return pos, kw
    if pos == ['DUMMY'] and not set(kw) - {'DCB'}:
        return pos, kw
    if pos:
        fail(line, f'DD parameter not supported: {pos[0]}')
    extra = set(kw) - {'DSN', 'DISP', 'SYSOUT', 'DCB'} - IGNORED
    if extra:
        fail(line, f'DD parameter not supported: {", ".join(sorted(extra))}')
    if ('DSN' in kw) == ('SYSOUT' in kw):
        fail(line, 'DD needs either DSN or SYSOUT')
    if 'DSN' in kw:
        if not re.fullmatch(rf'{DSNAME}(\((\+1|0|{NAME})\))?', kw['DSN']) or len(kw['DSN'].split('(')[0]) > 44:
            fail(line, f'bad dataset name {kw["DSN"]}')
        if 'DISP' not in kw:
            fail(line, 'DISP is missing')
        parse_disp(line, kw['DISP'])
    return pos, kw


def parse_disp(line, text):
    parts = text.strip('()').split(',')
    if parts[0] not in ('NEW', 'OLD', 'SHR', 'MOD') or any(p not in ('CATLG', 'KEEP', 'DELETE') for p in parts[1:]):
        fail(line, f'DISP not supported: {text}')
    default = 'DELETE' if parts[0] == 'NEW' else 'KEEP'
    normal = parts[1] if len(parts) > 1 else default
    return parts[0], normal, parts[2] if len(parts) > 2 else normal


def get_lrecl(line, kw):
    m = re.search(r'\bLRECL=(\d+)', kw.get('DCB', ''))
    if not m or 'RECFM=FB' not in kw['DCB']:
        fail(line, 'this DD needs DCB=(RECFM=FB,LRECL=nnn)')
    return int(m[1])


def to_records(lines, lrecl, where):
    out = b''
    for n, text in enumerate(lines, 1):
        raw = text.encode('ascii')
        if len(raw) > lrecl:
            raise JclError(f'{where} record {n} is longer than {lrecl} bytes')
        out += raw.ljust(lrecl)
    return out


def to_lines(data, lrecl):
    return [data[i:i + lrecl].decode('ascii', 'replace').rstrip() for i in range(0, len(data), lrecl)]


class Step:
    """Opens the DDs of one step and tidies up after it, following DISP."""

    def __init__(self, item, cat, prefix):
        self.item, self.cat, self.prefix = item, cat, prefix
        self.files, self.prints, self.after = {}, [], []
        for name, st in item['dds'].items():
            if name != 'STEPLIB':
                self.allocate(name, st)

    def allocate(self, name, st):
        line = st['line']
        pos, kw = check_dd(st)
        work = f'{self.prefix}.{name}.dat'
        if pos == ['*'] or pos == ['DUMMY']:
            with open(work, 'wb') as f:
                f.write(to_records(st['data'] or [], 80, f'line {line}: DD {name}'))
            self.files[name] = (work, 80)
            self.after.append(lambda ok: os.unlink(work))
        elif 'SYSOUT' in kw:
            lrecl = get_lrecl(line, kw) if 'DCB' in kw else None
            open(work, 'wb').close()
            self.files[name] = (work, lrecl)
            self.prints.append(name)
        else:
            self.allocate_dataset(name, line, kw)

    def allocate_dataset(self, name, line, kw):
        cat, dsn = self.cat, kw['DSN']
        status, normal, abnormal = parse_disp(line, kw['DISP'])
        m = re.fullmatch(r'(.*)\((.*)\)', dsn)
        is_gdg = bool(m) and m[2] in ('+1', '0')
        if m and not is_gdg:                      # a library member
            path = LIBRARIES.get(m[1], '').format(m[2])
            if not path or not os.path.exists(path):
                fail(line, f'member {dsn} not found')
            self.files[name] = (path, None)
            return
        if is_gdg:
            dsn = cat.generation(line, m[1], int(m[2]))
        known = cat.items.get(dsn)
        if status == 'NEW' or (status == 'MOD' and not known):
            if known:
                fail(line, f'dataset {dsn} already exists')
            lrecl = get_lrecl(line, kw)
            open(cat.path(dsn), 'wb').close()
            cat.items[dsn] = dict(type='PS', lrecl=lrecl)
            created = True
        else:
            if not known:
                fail(line, f'dataset {dsn} not found')
            if known['type'] == 'GDG':
                fail(line, f'{dsn} is a GDG, use (0) or (+1)')
            lrecl, created = known['lrecl'], False
        self.files[name] = (cat.path(dsn), lrecl)

        def finish(ok):
            if (normal if ok else abnormal) == 'DELETE':
                cat.remove(dsn)
            elif is_gdg and created:
                cat.add_generation(dsn)
            cat.save()
        self.after.append(finish)

    def need(self, name):
        if name not in self.files:
            fail(self.item['line'], f'step {self.item["name"]} needs DD {name}')
        return self.files[name]

    def text(self, name):
        path, lrecl = self.need(name)
        data = open(path, 'rb').read()
        return to_lines(data, lrecl) if lrecl else data.decode().split('\n')

    def write_print(self, names, text):
        """Put messages in the first of these SYSOUT DDs that the step has."""
        for name in names:
            if name in self.prints:
                with open(self.files[name][0], 'ab') as f:
                    f.write(text.encode())
                return
        if text.strip():
            print(text.rstrip())

    def close(self, ok):
        for name in self.prints:                  # turn print records into readable lines
            path, lrecl = self.files[name]
            data = open(path, 'rb').read()
            os.unlink(path)
            if data:
                body = '\n'.join(to_lines(data, lrecl)) + '\n' if lrecl else data.decode('ascii', 'replace')
                with open(f'{self.prefix}.{name}.txt', 'w') as f:
                    f.write(body)
        for action in self.after:
            action(ok)


# ---------------------------------------------------------------- utilities

def idcams(step):
    """DELETE, DEFINE CLUSTER, DEFINE GDG and SET MAXCC."""
    text = ' '.join(l.strip() for l in step.text('SYSIN'))
    text = re.sub(r'\s+-\s+', ' ', text)
    commands = re.split(r'\s+(?=(?:DELETE|DEFINE|SET)\b)', text.strip())
    log, maxcc, cat = [], 0, step.cat
    for cmd in filter(None, commands):
        log.append(f'  {cmd}')
        code, note = 0, ''
        d = re.fullmatch(rf'DELETE ({DSNAME})(?: (CLUSTER|GDG))?(?: FORCE)?', cmd)
        c = re.fullmatch(rf'DEFINE CLUSTER ?\(NAME\(({DSNAME})\) INDEXED KEYS\((\d+) 0\) '
                         r'RECORDSIZE\((\d+) \3\) TRACKS\(\d+ \d+\)\)', cmd)
        g = re.fullmatch(rf'DEFINE GDG ?\(NAME\(({DSNAME})\) LIMIT\((\d+)\) SCRATCH\)', cmd)
        s = re.fullmatch(r'SET MAXCC ?= ?(\d+)', cmd)
        if s:
            maxcc = int(s[1])
            continue
        if d:
            info = cat.items.get(d[1])
            if not info:
                code, note = 8, f'{d[1]} NOT FOUND'
            else:
                for gen in info.get('gens', []):
                    cat.remove(f'{d[1]}.{gen}')
                cat.remove(d[1])
                cat.start.pop(d[1], None)
                note = f'{d[1]} DELETED'
        elif c or g:
            dsn = (c or g)[1]
            if dsn in cat.items:
                code, note = 12, f'{dsn} ALREADY EXISTS'
            elif c:                               # COBOL creates the file when it opens it
                cat.add(dsn, type='KSDS', key=int(c[2]), lrecl=int(c[3]))
            else:
                cat.add(dsn, type='GDG', limit=int(g[2]), gens=[])
            note = note or f'{dsn} DEFINED'
        else:
            code, note = 12, 'COMMAND NOT SUPPORTED BY THIS RUNNER'
        log.append(f'    {note}, CONDITION CODE {code}')
        maxcc = max(maxcc, code)
        if code >= 12:
            break
    log.append(f'  MAXIMUM CONDITION CODE WAS {maxcc}')
    step.write_print(['SYSPRINT'], '\n'.join(log) + '\n')
    return maxcc


def sort(step):
    """SORT FIELDS=(start,length,CH,A|D,...),EQUALS"""
    text = ' '.join(l.strip() for l in step.text('SYSIN')).strip()
    m = re.fullmatch(r'SORT FIELDS=\(([^)]*)\),EQUALS', text)
    parts = m[1].split(',') if m else []
    if not parts or len(parts) % 4 or any(p != 'CH' for p in parts[2::4]) or set(parts[3::4]) - {'A', 'D'}:
        step.write_print(['SYSOUT'], f'  {text}\n  SORT STATEMENT NOT SUPPORTED BY THIS RUNNER\n')
        return 16
    (inp, lrecl), (out, _) = step.need('SORTIN'), step.need('SORTOUT')
    data = open(inp, 'rb').read()
    rows = [data[i:i + lrecl] for i in range(0, len(data), lrecl)]
    for i in range(len(parts) - 4, -1, -4):       # last key first: Python's sort keeps equal rows in order
        start, length = int(parts[i]) - 1, int(parts[i + 1])
        rows.sort(key=lambda r: r[start:start + length], reverse=parts[i + 3] == 'D')
    open(out, 'wb').write(b''.join(rows))
    step.write_print(['SYSOUT'], f'  {text}\n  RECORDS IN {len(data) // lrecl}, OUT {len(rows)}\n')
    return 0


def iebgener(step):
    if any(l.strip() for l in step.text('SYSIN')):
        step.write_print(['SYSPRINT'], '  IEBGENER CONTROL STATEMENTS ARE NOT SUPPORTED\n')
        return 12
    (inp, il), (out, ol) = step.need('SYSUT1'), step.need('SYSUT2')
    if il != ol:
        step.write_print(['SYSPRINT'], f'  RECORD LENGTHS DIFFER: {il} AND {ol}\n')
        return 12
    data = open(inp, 'rb').read()
    open(out, 'wb').write(data)
    step.write_print(['SYSPRINT'], f'  RECORDS COPIED {len(data) // il}\n')
    return 0


def run_cobol(step, command, extra=None):
    """Start a COBOL program. Its DD names become DD_xxx environment variables."""
    env = {**os.environ, 'COB_LIBRARY_PATH': 'load:/opt/gixsql/lib', 'LD_LIBRARY_PATH': '/opt/gixsql/lib', **(extra or {})}
    env.update({f'DD_{name}': path for name, (path, _) in step.files.items()})
    r = subprocess.run(command, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    step.write_print(['SYSOUT', 'SYSTSPRT'], r.stdout.decode('ascii', 'replace'))
    return r.returncode if r.returncode in (0, 4, 8, 12, 16) else 'ABEND'


def ikjeft01(step):
    text = '\n'.join(step.text('SYSTSIN'))
    m = re.fullmatch(rf"\s*DSN SYSTEM\({NAME}\)\s+RUN PROGRAM\(({NAME})\) PLAN\({NAME}\)(?: LIB\('{DSNAME}'\))?\s+END\s*", text)
    if not m:
        step.write_print(['SYSTSPRT'], '  TSO COMMANDS NOT SUPPORTED BY THIS RUNNER\n')
        return 12
    return run_cobol(step, ['load/SIMTSO'], {'SIM_PGM': m[1]})


def run_program(step):
    pgm = step.item['pgm']
    if pgm in UTILITIES:
        return {'IDCAMS': idcams, 'SORT': sort, 'IEBGENER': iebgener, 'IKJEFT01': ikjeft01,
                'IEFBR14': lambda s: 0}[pgm](step)
    return run_cobol(step, ['cobcrun', pgm])


# ---------------------------------------------------------------- running a job

def next_job_number():
    os.makedirs(SPOOL, exist_ok=True)
    used = [int(d[3:8]) for d in os.listdir(SPOOL) if re.match(r'JOB\d{5}', d)]
    return max(used, default=0) + 1


def submit(path):
    """Run a job. Returns the highest return code, or 99 for an abend or JCL error."""
    os.makedirs(DSNDIR, exist_ok=True)
    log, codes, result = [], {}, 0

    def say(text):
        log.append(text)
        print(text)
    folder = None
    try:
        name, items = parse_job(path)
        folder = f'{SPOOL}/JOB{next_job_number():05d}-{name}'
        os.makedirs(folder)
        say(f'{name} STARTED (simulated JES, not a mainframe)')
        cat, skipping, abended, number = Catalog(), [], False, 0
        for item in items:
            if item['kind'] == 'IF':
                skipping.append(bool(skipping and skipping[-1]) or not condition_true(item['test'], codes))
                continue
            if item['kind'] == 'ENDIF':
                skipping.pop()
                continue
            number += 1
            label = f'  {item["name"]:<17} {item["pgm"]:<8}'
            if abended or (skipping and skipping[-1]) or cond_says_skip(item['cond'], codes):
                say(f'{label} NOT RUN')
                continue
            step = Step(item, cat, f'{folder}/{number:02d}.{item["name"]}')
            code = 'ABEND'
            try:
                code = run_program(step)
            finally:
                step.close(code != 'ABEND')
            if code == 'ABEND':
                abended = True
                say(f'{label} ABENDED (simulated)')
            else:
                codes[item['name']] = code
                say(f'{label} RC={code:04d}')
        result = 99 if abended else max(codes.values(), default=0)
        say(f'{name} ENDED, ' + ('ABEND' if abended else f'HIGHEST RC={result:04d}'))
    except JclError as e:
        say(f'JCL ERROR, {e}')
        result = 99
    if folder:
        open(f'{folder}/00.JESMSGLG.txt', 'w').write('\n'.join(log) + '\n')
        print(f'Output is in {folder}')
    return result


def upload(path, dsn):
    """Stands in for a file transfer: text lines become fixed 80 byte records."""
    if not re.fullmatch(DSNAME, dsn):
        raise JclError(f'bad dataset name {dsn}')
    os.makedirs(DSNDIR, exist_ok=True)
    cat = Catalog()
    lines = open(path).read().splitlines()
    open(cat.path(dsn), 'wb').write(to_records(lines, 80, path))
    cat.add(dsn, type='PS', lrecl=80)
    print(f'{len(lines)} records copied to {dsn}')


def main(argv):
    if len(argv) == 2 and argv[0] == 'submit':
        return submit(argv[1])
    if len(argv) == 3 and argv[0] == 'upload':
        try:
            upload(argv[1], argv[2])
            return 0
        except JclError as e:
            print(f'UPLOAD ERROR, {e}')
            return 99
    print(__doc__)
    return 2


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
