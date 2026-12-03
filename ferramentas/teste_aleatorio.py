"""Testa o gerador de codigo-alvo com programas aleatorios.

Para cada semente: gera um programa, compila, executa o codigo de tres enderecos
e o Assembly em interpretadores diferentes e compara a memoria final.

uso: python3 ferramentas/teste_aleatorio.py <primeira> <ultima> ./compilador
"""
import os
import random
import re
import subprocess
import sys
import tempfile

from simular import rodar, dividir as tdiv

# aritmetica de 32 bits
W = lambda v: (v + 2**31) % 2**32 - 2**31

# ---------- interpretador do codigo de tres enderecos ----------
def roda_tac(txt, params, lim=20000):
    ini, fn, cur, rot = [], {}, None, {}
    for l in txt.split('\n'):
        if not l.strip(): continue
        if not l.startswith(' '):
            n = l.strip()[:-1]
            if re.fullmatch(r'L\d+', n): rot[n] = (cur, len(fn[cur])); continue
            cur = n; fn[cur] = []; continue
        (ini if cur is None else fn[cur]).append(l.strip())
    G, n = {}, [0]
    def exe(nome, code, args):
        loc = dict(zip(params.get(nome, []), args)); pilha = []; pc = 0
        def val(s):
            if re.fullmatch(r'\d+', s): return W(int(s))
            if s in loc: return loc[s]
            return G[s]
        def put(k, v): (G if k.isupper() else loc)[k] = W(v)
        C = {'<':lambda a,b:a<b,'>':lambda a,b:a>b,'<=':lambda a,b:a<=b,'>=':lambda a,b:a>=b,'==':lambda a,b:a==b,'!=':lambda a,b:a!=b}
        while pc < len(code):
            n[0] += 1
            if n[0] > lim: raise TimeoutError
            t = code[pc].split(); pc += 1
            if t[0] == 'goto': pc = rot[t[1]][1]
            elif t[0] == 'ifFalse':
                if not C[t[2]](W(val(t[1]) - val(t[3])), 0): pc = rot[t[5]][1]
            elif t[0] == 'param': pilha.append(val(t[1]))
            elif t[0] == 'return': return val(t[1]), loc
            elif t[2] == 'call':
                k = int(t[4]); f = t[3][:-1]; a = pilha[len(pilha)-k:]; del pilha[len(pilha)-k:]
                put(t[0], exe(f, fn[f], a)[0])
            elif t[2] == '-' and len(t) == 4: put(t[0], -val(t[3]))
            elif len(t) == 3: put(t[0], val(t[2]))
            else:
                a, b = val(t[2]), val(t[4])
                put(t[0], {'+':lambda:a+b,'-':lambda:a-b,'*':lambda:a*b,'/':lambda:tdiv(a,b)}[t[3]]())
        return 0, loc
    exe(None, ini, [])
    return G, exe('principal', fn['principal'], [])[1]

# ---------- gerador de programas ----------
class Ger:
    def __init__(s, rnd): s.r = rnd
    def expr(s, vs, d, fs):
        r = s.r
        if d <= 0 or r.random() < .25:
            return r.choice(vs) if r.random() < .75 else str(r.randint(0, 9))
        k = r.random()
        if k < .12: return '-(' + s.expr(vs, d-1, fs) + ')'
        if k < .27 and fs:
            f, n = r.choice(fs); return f + '(' + ', '.join(s.arg(f, vs, d, fs) for _ in range(n)) + ')'
        return '(%s %s %s)' % (s.expr(vs, d-1, fs), r.choice('+-*+-*'), s.expr(vs, d-1, fs))
    def arg(s, f, vs, d, fs): return s.expr(vs, d-1, fs)
    def cond(s, vs, fs): return '%s %s %s' % (s.expr(vs, 2, fs), s.r.choice(['<','>','<=','>=','==','!=']), s.expr(vs, 2, fs))
    def cmds(s, vs, n, d, fs, uid, prot=()):
        o = []; vs = list(vs)
        for _ in range(n):
            k = s.r.random(); alvo = [v for v in vs if v not in prot]
            if k < .2:
                uid[0] += 1; v = s.r.choice(['t%d', 'r%d', 'x%d', 'l%d']) % uid[0]
                o.append('int %s = %s;' % (v, s.expr(vs, 3, fs))); vs.append(v)
            elif k < .6 or d <= 0: o.append('%s = %s;' % (s.r.choice(alvo), s.expr(vs, 4, fs)))
            elif k < .8:
                o.append('if (%s) {' % s.cond(vs, fs)); o += s.cmds(vs, 2, d-1, fs, uid, prot); o.append('}')
                if s.r.random() < .5: o[-1] += ' else {'; o += s.cmds(vs, 2, d-1, fs, uid, prot); o.append('}')
            elif k < .92:
                uid[0] += 1; i = 'i%d' % uid[0]
                o += ['int %s = 0;' % i, 'while (%s < %d) {' % (i, s.r.randint(1, 3))]
                o += s.cmds(vs + [i], 2, d-1, fs, uid, tuple(prot) + (i,)); o += ['%s = %s + 1;' % (i, i), '}']; vs.append(i); prot = tuple(prot) + (i,)
            elif fs:
                f, m = s.r.choice(fs); o.append(f + '(' + ', '.join(s.expr(vs, 2, fs) for _ in range(m)) + ');')
        return o
    def prog(s):
        r = s.r; o = ['int G = %d;' % r.randint(0, 9), 'int R1 = 2 + 3 * G;', 'int ADD = 7;']; par = {}; fs = []
        gl = ['G', 'R1', 'ADD']
        for j in range(r.randint(0, 3)):
            f = 'calcularF%d' % j; n = r.randint(1, 5); ps = ['abcde'[q] for q in range(n)]; par[f] = ps
            # recursiva controlada: 'a' decresce
            o.append('int %s(%s) {' % (f, ', '.join('int ' + p for p in ps)))
            if r.random() < .3: o.append('while (a > 6) { a = a / 2; }')
            o.append('if (a <= 0) { return %s; }' % s.expr(ps + gl, 2, fs)); o.append('if (a > 3) { a = 3; }')
            o += s.cmds(ps + gl, 3, 2, fs[-1:] if r.random()<.5 else [], [0], ('a',))
            rec = f + '(' + ', '.join(['a - 1'] + [s.expr(ps + gl, 2, []) for _ in ps[1:]]) + ')'
            o.append('return (%s + %s) * %s - %s;' % (s.expr(ps, 2, []), rec, s.expr(ps, 1, []), rec if r.random() < .5 else 'a')); o.append('}'); fs.append((f, n))
        vs = ['t1', 'r2', 'ld', 'a', 'b', 'p', 'sp', 'z', 'y', 'w']
        o.append('int principal() {' if r.random() < .5 else 'principal() {')
        o += ['int %s = %d;' % (v, r.randint(0, 9)) for v in vs]
        o += s.cmds(vs + gl, 8, 3, fs, [20]); o.append('}')
        return '\n'.join(o), par

# ---------- comparacao ----------
def mem(n):
    p = 'PC SP LD ST MOV ADD SUB MUL DIV MOD AND OR NOT SLT SEQ BR BLTZ BLEZ BGTZ BGEZ BEQZ BNEZ PUSH POP CALL RET HALT NOP'.split()
    return 'Var_' + n if n.upper() in p or re.fullmatch(r'[rRt]\d+', n) else n
pasta = tempfile.mkdtemp()
ok = pul = st = 0
for seed in range(int(sys.argv[1]), int(sys.argv[2])):
    src, par = Ger(random.Random(seed)).prog()
    open(pasta + '/f.txt', 'w').write(src)
    p = subprocess.run([sys.argv[3], pasta + '/f.txt'], capture_output=True, text=True)
    if 'Codigo-alvo salvo' not in p.stdout: print('NAO COMPILOU', seed, p.returncode, p.stdout[-300:], p.stderr[-300:]); print(src); sys.exit(1)
    asm, tac = open(pasta + '/f.asm').read(), open(pasta + '/f.tac').read()
    try: G, L = roda_tac(tac, par)
    except (TimeoutError, ZeroDivisionError, RecursionError): pul += 1; continue
    r = rodar(asm, 400000)
    if r is None: pul += 1; continue
    M = r[0]; st += r[2]
    for k, v in list(G.items()) + [(k, v) for k, v in L.items() if not (re.fullmatch(r't\d+', k) and not re.search(r'int %s\b' % k, src))]:
        if M.get(mem(k)) != v: print('ERRO seed', seed, k, 'tac', v, 'asm', M.get(mem(k))); sys.exit(1)
    ok += 1
print('ok', ok, 'pulados', pul, 'passos', st)
