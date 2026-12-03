"""Interpretador da maquina hipotetica, so para conferir os testes.

Nao faz parte do compilador. Segue as regras medidas no simulador do Moodle:
inteiros de 32 bits, DIV trunca para zero, ler variavel nao inicializada e erro,
CALL empilha o endereco de retorno e POP nao pode retira-lo.

uso: python3 simular.py programas/*.txt
     compara a memoria final com a linha "// Esperado: var = valor" de cada
     programa, usando o .asm que esta em saidas/programas/.
"""
import os
import re
import sys


def em_32_bits(v):
    return (v + 2**31) % 2**32 - 2**31


def dividir(a, b):
    if b == 0:
        raise ZeroDivisionError('divisao por zero')
    q = abs(a) // abs(b)
    return em_32_bits(q if (a < 0) == (b < 0) else -q)


DESVIOS = {
    'BLTZ': lambda x: x < 0,  'BLEZ': lambda x: x <= 0, 'BGTZ': lambda x: x > 0,
    'BGEZ': lambda x: x >= 0, 'BEQZ': lambda x: x == 0, 'BNEZ': lambda x: x != 0,
}


def rodar(texto, limite=50000):
    """Executa o Assembly; devolve (memoria, registradores, passos) ou None se
    passar do limite de instrucoes."""
    prog, rotulos = [], {}
    for linha in texto.split('\n'):
        linha = re.split(r';|//', linha)[0].strip()
        if not linha:
            continue
        if linha.endswith(':'):
            nome = linha[:-1].lower()               # rotulos ignoram a caixa
            assert nome not in rotulos, 'rotulo repetido: ' + nome
            rotulos[nome] = len(prog)
            continue
        op, _, resto = linha.partition(' ')
        prog.append((op, [x.strip() for x in resto.split(',')] if resto else []))

    reg, mem, pilha, pc, passos = [0] * 8, {}, [], 0, 0

    def eh_reg(s):
        return re.fullmatch(r'R[0-7]', s)

    def valor(s):
        if s[0] == '#':
            return em_32_bits(int(s[1:]))
        if eh_reg(s):
            return reg[int(s[1])]
        if s not in mem:
            raise RuntimeError('variavel nao inicializada: ' + s)
        return mem[s]

    while True:
        passos += 1
        if passos > limite:
            return None
        op, a = prog[pc]
        pc += 1
        if op in ('LD', 'MOV'):
            reg[int(a[0][1])] = valor(a[1])
        elif op == 'ST':
            assert eh_reg(a[1]) and not eh_reg(a[0])
            mem[a[0]] = valor(a[1])
        elif op in ('ADD', 'SUB', 'MUL', 'DIV'):
            assert eh_reg(a[0]) and eh_reg(a[1])
            x, y = valor(a[1]), valor(a[2])
            r = (x + y if op == 'ADD' else x - y if op == 'SUB' else
                 x * y if op == 'MUL' else dividir(x, y))
            reg[int(a[0][1])] = em_32_bits(r)
        elif op == 'BR':
            pc = rotulos[a[0].lower()]
        elif op in DESVIOS:
            if DESVIOS[op](valor(a[0])):
                pc = rotulos[a[1].lower()]
        elif op == 'PUSH':
            pilha.append(('valor', valor(a[0])))
        elif op == 'POP':
            tipo, v = pilha.pop()
            assert tipo == 'valor', 'POP encontrou endereco de retorno'
            reg[int(a[0][1])] = v
        elif op == 'CALL':
            pilha.append(('retorno', pc))
            pc = rotulos[a[0].lower()]
        elif op == 'RET':
            tipo, v = pilha.pop()
            assert tipo == 'retorno', 'RET encontrou um valor'
            pc = v
        elif op == 'HALT':
            assert not pilha, 'a pilha nao terminou vazia'
            return mem, reg, passos
        else:
            raise RuntimeError('instrucao desconhecida: ' + op)


def main():
    falhas = 0
    for fonte in sys.argv[1:]:
        base = os.path.basename(fonte)[:-4]
        var, esperado = re.search(r'// Esperado: (\w+) = (-?\d+)',
                                  open(fonte, encoding='utf-8').read()).groups()
        mem, _, passos = rodar(open('saidas/programas/%s.asm' % base).read())
        ok = mem.get(var) == int(esperado)
        falhas += not ok
        print('%-5s %-24s %s = %s (esperado %s, %d passos)' %
              ('OK' if ok else 'ERRO', base, var, mem.get(var), esperado, passos))
    print('%d de %d corretos' % (len(sys.argv) - 1 - falhas, len(sys.argv) - 1))
    sys.exit(1 if falhas else 0)


if __name__ == '__main__':
    main()
