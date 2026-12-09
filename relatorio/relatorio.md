# Trabalho Prático Compiladores – Parte II: relatório técnico

**Disciplina:** Compiladores I (UFOP) · **Grupo:** Vinicius Niquini e Arthur Cunha

**Repositório:** https://github.com/arthurcunha09/pratica4-compiladores

O compilador lê um programa na nossa linguagem e faz, sozinho, todas as etapas: análise léxica, sintática e semântica, código intermediário (quádruplas) e código-alvo (Assembly). O simulador do Moodle só executa o `.asm` pronto.

```
programa.txt  →  Flex (tokens)  →  Bison + ações semânticas  →  quádruplas (programa.tac)
              →  gerador de código-alvo  →  programa.asm  →  simulador do Moodle
```

Tudo está em **dois arquivos-fonte**: `lexico.l` e `sintatico.y`.

## Como compilar e executar

Requisitos: `gcc`, `flex`, `bison` e `make` (Linux ou WSL).

```bash
make                                  # gera ./compilador
./compilador programa.txt             # mostra todas as etapas e grava programa.tac e programa.asm
./compilador programa.txt saida.tac   # grava saida.tac e saida.asm
make programas                        # compila os problemas do TP para saidas/programas/
make testes                           # roda todos os testes válidos e inválidos
```

Sem `make`: `bison -d sintatico.y && flex lexico.l && gcc sintatico.tab.c lex.yy.c -o compilador`.

Para executar no simulador: abrir o `.asm` com o botão **Abrir .asm**, deixar **Memória inicial** vazia e clicar em **Executar**. O resultado aparece na tabela **Memória**.

---

## 1. Descrição da linguagem e expressões regulares

A linguagem é imperativa, com variáveis globais e locais, funções, `if`/`else`, `while` e quatro tipos: `int`, `float`, `bool` e `string`. O programa começa em `principal`.

### Convenções léxicas

O nome já diz o que o identificador é:

| Identificador | Regra | Exemplos |
|---|---|---|
| variável global | só maiúsculas, dígitos e `_` | `SOMA`, `LIMITE_1` |
| variável local e parâmetro | só minúsculas, dígitos e `_` | `x`, `resultado`, `valor_1` |
| função | verbo no infinitivo (`-ar`, `-er`, `-ir`) + letra maiúscula | `calcularFatorial`, `somarValores` |

Qualquer outra mistura (`Contador`, `somaTotal`) é **erro léxico**. Comentários começam com `//` e vão até o fim da linha. Espaços, tabulações e quebras de linha são ignorados.

### Definições regulares do Flex

| Nome | Expressão regular | Token |
|---|---|---|
| `ESPACO` | `[ \t\r\n]+` | ignorado |
| comentário | `"//".*` | ignorado |
| `DIGITO` | `[0-9]` | – |
| `MAIUSCULA` / `MINUSCULA` | `[A-Z]` / `[a-z]` | – |
| `NUMERO` | `{DIGITO}+` | `NUMERO` |
| `NUMERO_REAL` | `{DIGITO}+"."{DIGITO}+` | `NUMERO_REAL` |
| `TEXTO` | `\"[^\"\n]*\"` | `TEXTO` |
| `ID_GLOBAL` | `{MAIUSCULA}({MAIUSCULA}\|{DIGITO}\|_)*` | `ID_GLOBAL` |
| `ID_LOCAL` | `{MINUSCULA}({MINUSCULA}\|{DIGITO}\|_)*` | `ID_LOCAL` |
| `VERBO` | `{MINUSCULA}+(ar\|er\|ir)` | – |
| `ID_FUNCAO` | `{VERBO}{MAIUSCULA}[A-Za-z0-9]*` | `ID_FUNCAO` |
| `ID_INVALIDO` | `[A-Za-z_][A-Za-z0-9_]*` | erro léxico |
| string aberta | `\"[^\"\n]*` | erro léxico |
| qualquer outro caractere | `.` | erro léxico |

### Palavras reservadas, operadores e delimitadores

- **Reservadas:** `bool` `int` `float` `string` `true` `false` `if` `else` `while` `return` `principal`
- **Aritméticos:** `+` `-` `*` `/` · **Relacionais:** `<` `>` `<=` `>=` `==` `!=` · **Atribuição:** `=`
- **Delimitadores:** `(` `)` `{` `}` `;` `,`

### Como as ambiguidades léxicas são resolvidas

1. **Maior casamento:** `<=` é um token só, e não `<` seguido de `=`; `3.5` é `NUMERO_REAL`, e não `NUMERO`.
2. **Ordem das regras, no empate:** as reservadas vêm antes dos identificadores (`if` não vira `ID_LOCAL`) e `ID_INVALIDO` vem depois dos identificadores corretos.

---

## 2. Gramática e caracterização

**Símbolo inicial:** `programa`. Abaixo, `ε` é a produção vazia e os tokens aparecem como no programa.

```
programa            → lista_declaracoes
lista_declaracoes   → lista_declaracoes declaracao | declaracao
declaracao          → declaracao_global | declaracao_funcao | funcao_principal

declaracao_global   → tipo ID_GLOBAL ; | tipo ID_GLOBAL = expressao ;
tipo                → int | float | bool | string
declaracao_funcao   → tipo ID_FUNCAO ( parametros ) corpo_funcao
funcao_principal    → principal ( ) corpo_funcao | tipo principal ( ) corpo_funcao
parametros          → lista_parametros | ε
lista_parametros    → lista_parametros , parametro | parametro
parametro           → tipo ID_LOCAL

corpo_funcao        → { comandos }
bloco               → { comandos }
comandos            → lista_comandos | ε
lista_comandos      → lista_comandos comando | comando
comando             → declaracao_local | atribuicao | comando_if | comando_while
                    | comando_return | chamada_funcao ; | error ;

declaracao_local    → tipo ID_LOCAL ; | tipo ID_LOCAL = expressao ;
atribuicao          → ID_GLOBAL = expressao ; | ID_LOCAL = expressao ;
inicio_if           → if ( expressao )
comando_if          → inicio_if bloco | inicio_if bloco else bloco
comando_while       → while ( expressao ) bloco
comando_return      → return expressao ;

chamada_funcao      → ID_FUNCAO ( argumentos )
argumentos          → lista_argumentos | ε
lista_argumentos    → lista_argumentos , expressao | expressao

expressao           → expressao + expressao | expressao - expressao
                    | expressao * expressao | expressao / expressao
                    | expressao < expressao | expressao > expressao
                    | expressao <= expressao | expressao >= expressao
                    | expressao == expressao | expressao != expressao
                    | - expressao | ( expressao ) | chamada_funcao
                    | ID_GLOBAL | ID_LOCAL | NUMERO | NUMERO_REAL | TEXTO | true | false
```

### Método: LALR(1)

A análise é **ascendente** (empilha e reduz), **LALR(1)**. Justificativa:

- O Bison, sem `%define lr.type`, constrói tabelas LALR(1). A nossa tem **135 estados e nenhum conflito não resolvido**.
- Com `%define lr.type canonical-lr` a mesma gramática precisa de **221 estados**. O LALR junta os estados de mesmo núcleo, e essa junção não criou nenhum conflito *reduce/reduce*.
- **Não é LL(1):** há recursão à esquerda (`lista_comandos`, `expressao`) e prefixos comuns (`tipo ID_GLOBAL ;` e `tipo ID_GLOBAL = ...`).
- **Não poderia ser LR(0):** depois de `expressao`, é preciso olhar o próximo token para decidir entre reduzir e empilhar um operador.

### Conflitos e como foram resolvidos

A gramática de expressões é ambígua de propósito. Sem as declarações de precedência, o Bison acusa **110 conflitos *shift/reduce***: 11 estados (10 operadores binários e o menos unário) × 10 operadores seguintes. Eles são resolvidos por estas linhas, da menor para a maior precedência:

```
%left IGUAL DIFERENTE
%left MENOR MAIOR MENOR_IGUAL MAIOR_IGUAL
%left MAIS MENOS
%left VEZES DIVIDIDO
%precedence MENOS_UNARIO
```

- Precedência maior no operador seguinte → empilha: em `a + b * c`, `b * c` é reduzido primeiro.
- Mesma precedência com `%left` → reduz: `a - b - c` é `(a - b) - c`.
- `%prec MENOS_UNARIO` dá ao `-` unário a maior precedência. Usamos `%precedence`, e não `%right`, porque o token nunca aparece na entrada e não precisa de associatividade.

O **`else` pendente** não existe: o corpo de `if`/`else` é sempre um `bloco` com chaves.

---

## 3. Produções e ações semânticas

É **tradução dirigida pela sintaxe**: cada produção executa uma ação quando é reduzida. O valor de `expressao` é um `Expr`, com estes atributos **sintetizados**:

| Atributo | Significado |
|---|---|
| `tipo` | tipo da expressão (ou `T_ERRO`) |
| `end` | onde está o valor: variável, constante ou temporário |
| `relop`, `rel_a`, `rel_b` | se a expressão é uma comparação: o operador e os operandos |

### Produções relevantes

| Produção | Ação | O que faz |
|---|---|---|
| `expressao → expressao + expressao` | `expr_aritmetica("+", $1, $3)` | confere tipos, cria temporário, emite `t = a + b` |
| `expressao → expressao < expressao` | `expr_relacional("<", $1, $3)` | confere tipos, emite `t = a < b` e guarda o operador e os operandos |
| `expressao → ID_LOCAL` | `expr_variavel($1)` | procura na tabela de símbolos; erro se não declarada |
| `expressao → NUMERO` | `expr_literal(T_INT, $1)` | `end` é a própria constante |
| `declaracao_local → tipo ID_LOCAL = expressao ;` | `declarar_variavel($1, $2, $4)` | confere duplicata e tipo, insere na tabela, emite `x = E.end` |
| `atribuicao → ID_LOCAL = expressao ;` | `atribuir($1, $3)` | confere declaração e tipo, emite `x = E.end` |
| `inicio_if → if ( expressao )` | `novo_rotulo()`, `desvio_se_falso(...)` | troca a última quádrupla `t = a < b` por `ifFalse a < b goto L1` |
| `comando_if → inicio_if bloco` | `emitir("label", ..., $1)` | emite `L1:` |
| `comando_while → while (...) bloco` | ações no meio da regra | `L1:` antes da condição, `ifFalse` depois dela, `goto L1` e `L2:` no fim |
| `bloco → { comandos }` | `ts_abrir_escopo()` / `ts_fechar_escopo()` | cada bloco é um escopo |
| `declaracao_funcao` | `iniciar_funcao`, `registrar_funcao`, `finalizar_funcao` | a função entra na tabela **antes** do corpo: permite recursão |
| `chamada_funcao → ID_FUNCAO ( argumentos )` | `expr_chamada($1, $3)` | confere quantidade e tipos, emite `param` e `call` |
| `comando_return → return expressao ;` | `cmd_return($2)` | confere o tipo de retorno, emite `return` |

As ações **no meio da regra** são necessárias porque o rótulo do início do `while` precisa ser emitido antes da condição, e o `ifFalse`, antes do corpo.

### Esquemas de tradução

```
if (C) B              ifFalse C goto L1 ; B ; L1:
if (C) B1 else B2     ifFalse C goto L1 ; B1 ; goto L2 ; L1: ; B2 ; L2:
while (C) B           L1: ; ifFalse C goto L2 ; B ; goto L1 ; L2:
f(E1, ..., En)        código de E1..En ; param E1.end ... param En.end ; t = call f, n
```

### Temporários, rótulos e quádruplas

- **Temporários:** `novo_temp()` devolve `t1`, `t2`, … Como `t1` também é um nome válido de variável, os nomes declarados e visíveis são pulados.
- **Rótulos:** `novo_rotulo()` devolve `L1`, `L2`, … Os desvios usam o nome do rótulo, criado antes de o destino existir, e por isso não há *backpatching*.
- **Quádruplas:** `emitir(op, arg1, arg2, result)` acrescenta uma quádrupla à lista. Cada uma guarda também a função a que pertence.

| op | arg1 | arg2 | result | Texto |
|---|---|---|---|---|
| `+ - * /` | a | b | t | `t = a + b` |
| `< > <= >= == !=` | a | b | t | `t = a < b` |
| `minus` | a | – | t | `t = - a` |
| `itof` | a | – | t | `t = (float) a` |
| `=` | a | – | x | `x = a` |
| `func` / `label` | – | – | f / L | `f:` / `L:` |
| `goto` | – | – | L | `goto L` |
| `ifFalse` | c | – | L | `ifFalse c goto L` |
| `ifFalse<`, `ifFalse>=`, … | a | b | L | `ifFalse a < b goto L` |
| `param` | a | – | – | `param a` |
| `call` | f | n | t | `t = call f, n` |
| `return` | a | – | – | `return a` |

### Tabela de símbolos

Pilha de escopos: nível 0 global, nível 1 parâmetros e corpo da função, nível 2 ou mais os blocos internos. A busca vai do topo para o global. Cada símbolo guarda nome, categoria, tipo, escopo, nível, linha e, para funções, os tipos dos parâmetros. Um registro à parte mantém todos os símbolos depois que os escopos fecham; ele serve para imprimir a tabela e é consultado pelo gerador de código-alvo.

---

## 4. Geração de código-alvo

Fica na seção 6 de `sintatico.y`. A função `alvo_gerar` percorre as quádruplas e escreve o `.asm`.

### A máquina, como medida no simulador

R0 a R7, inteiros de 32 bits com sinal, memória acessada pelo nome da variável, constantes `#n`, comentários com `;`. Usamos `LD`, `ST`, `MOV`, `ADD`, `SUB`, `MUL`, `DIV`, `BR`, `BLTZ`, `BLEZ`, `BGTZ`, `BGEZ`, `BEQZ`, `BNEZ`, `PUSH`, `POP`, `CALL`, `RET` e `HALT`.

### Tradução de cada quádrupla

| Quádrupla | Assembly |
|---|---|
| `x = 5` | `LD Rx, #5` |
| `x = y` | nenhuma instrução: `x` passa a dividir o registrador de `y` |
| `t = a + b` | `ADD Rt, Ra, Rb` (`LD` antes, só se o operando não estiver em registrador) |
| `t = a + 5` | `ADD Rt, Ra, #5` |
| `t = - a` | `MUL Rt, Ra, #-1` |
| `ifFalse a < b goto L` | `SUB Rd, Ra, Rb` e `BGEZ Rd, L` |
| `goto L` | `BR L` |
| `param` e `call` | `PUSH`/`POP` dos argumentos e `CALL f` |
| `return a` | `MOV R0, Ra` e `RET` (em `principal`, `HALT`) |

A instrução de três endereços correspondente aparece como comentário antes do Assembly gerado.

### Desvios

`ifFalse` desvia quando a condição é **falsa**. Com `d = a - b`, usamos o desvio da condição contrária:

| Condição | `<` | `<=` | `==` | `>` | `>=` | `!=` |
|---|---|---|---|---|---|---|
| Desvio | `BGEZ` | `BGTZ` | `BNEZ` | `BLEZ` | `BLTZ` | `BEQZ` |

### Registradores

| Registrador | Uso |
|---|---|
| R0 | valor de retorno de função |
| R1 a R7 | operandos, resultados e passagem de argumentos |

Duas estruturas, como nos slides:

- **Descritor de registradores** (`reg_nomes`): que nomes têm o valor atual em cada registrador.
- **Descritor de endereços** (`Nome.reg` e `Nome.mem_ok`): em que registrador está o valor de cada nome e se a memória está atualizada.

**`get_reg`** escolhe o registrador:

1. operando que já está em registrador: usa esse, sem `LD`;
2. para o destino: o registrador de um operando que **morre** ali, ou o do valor antigo do resultado;
3. um registrador **vazio** de R1 a R7;
4. senão, o que exige **menos `ST`**.

**Preservação ao reutilizar (*spill*):** antes de reutilizar um registrador, cada valor **vivo** que só está nele vai para a memória com `ST`. Se depois for preciso, volta com `LD`. O teste `testes/validos/spill.txt` tem 8 variáveis vivas para 7 registradores e força esse caso (no simulador: `s = 36`, como esperado).

**Fim de bloco básico** (antes de rótulo, desvio ou retorno): `descarregar` grava na memória os valores vivos que só estão em registrador, e os descritores são zerados. No começo de um bloco não se sabe de onde a execução veio, então a memória é o ponto de encontro.

**Vivacidade** (`analisar_vivacidade`): de trás para frente, até nada mudar (por causa dos laços):

```
vivo_entra[i] = (vivo_sai[i] - definidos em i) ∪ usados em i
vivo_sai[i]   = união dos vivo_entra dos sucessores de i
```

Com ela, um temporário que morre no bloco **nunca** é gravado na memória. No fim do programa, globais e locais de `principal` são consideradas vivas, para o resultado aparecer na memória do simulador.

### Memória

| Nome no programa | Nome na memória |
|---|---|
| global ou local de `principal` | o próprio nome (`resultado`) |
| local ou parâmetro de outra função | `funcao_nome` (`calcularFatorial_n`) |
| temporário | o próprio nome (`t3`) |
| nome que o simulador confundiria (`r1`, `add`) | `Var_nome` |

**Ordem do `.asm`:** inicialização das globais, `principal` (termina em `HALT`) e depois as outras funções. A execução começa na primeira linha.

### Convenção de chamadas e uso da pilha (extra)

1. O **chamador** grava na memória as globais modificadas e empilha (`PUSH`) as locais e temporários que ainda vai usar. Em `principal`, que nunca é chamada de novo, basta gravá-los na memória.
2. O chamador empilha os argumentos e os desempilha em **R1, R2, …, Rn**. Passar todos pela pilha evita que um argumento apague outro que ainda está em um desses registradores.
3. `CALL f` empilha o endereço de retorno e desvia.
4. A função recebe os parâmetros em R1..Rn, deixa o resultado em **R0** e termina com `RET`, que desempilha o endereço de retorno.
5. O chamador desempilha (`POP`) o que salvou, na ordem inversa.

Os argumentos saem da pilha **antes** do `CALL` porque o simulador guarda o endereço de retorno na mesma pilha: um `POP` dentro da função daria o erro *"POP encontrou endereço de retorno; use RET"*.

**Por que a recursão funciona:** a memória de `calcularFatorial_n` é uma só, reaproveitada por todas as chamadas. Por isso o `n` de cada chamada é salvo na **pilha** antes do `CALL` e recuperado depois. Pilha de `calcularFatorial(3)`, do fundo para o topo, quando `n` chega a 1 (`ret_p` e `ret_f` são os endereços de retorno em `principal` e na função):

```
ret_p | 3 | ret_f | 2 | ret_f
```

Na volta: `RET` com R0 = 1; `POP` do 2 → R0 = 2; `RET`; `POP` do 3 → R0 = 6; `RET` para `principal`, com a pilha vazia.

---

## 5. Fluxo completo dos problemas

Os arquivos de **todos** os casos estão em `programas/` (fonte) e `saidas/programas/` (`.tac`, `.asm` e a saída completa do compilador em `.txt`). Abaixo, o fluxo do caso do enunciado e a tabela dos demais. Nos casos de um mesmo problema só mudam os valores de entrada; com um valor negativo surge também o `minus`.

Os resultados da coluna **Obtido** foram lidos na tabela *Memória* do simulador do Moodle, com cada `.asm` executado sem nenhuma edição (03/12/2026). Em todos, o estado final foi *Finalizado* com `SP = 0` (pilha vazia).

### 5.1 Expressão aritmética

**Linguagem de origem** (`programas/p1_expressao_caso1.txt`)

```
// Problema 1 - expressao aritmetica: resultado = (a + b) * c - d
// Caso 1: exemplo do enunciado
// Esperado: resultado = 15
principal() {
    int a = 2;
    int b = 3;
    int c = 4;
    int d = 5;
    int resultado;

    resultado = (a + b) * c - d;
}
```

**Código de três endereços**

```
principal:
    a = 2
    b = 3
    c = 4
    d = 5
    t1 = a + b
    t2 = t1 * c
    t3 = t2 - d
    resultado = t3
```

**Quádruplas**

```
N    op         arg1             arg2       result
0    func       -                -          principal
1    =          2                -          a
2    =          3                -          b
3    =          4                -          c
4    =          5                -          d
5    +          a                b          t1
6    *          t1               c          t2
7    -          t2               d          t3
8    =          t3               -          resultado
```

**Código-alvo**

```
principal:
;     a = 2
    LD R1, #2
;     b = 3
    LD R2, #3
;     c = 4
    LD R3, #4
;     d = 5
    LD R4, #5
;     t1 = a + b
    ADD R5, R1, R2
;     t2 = t1 * c
    MUL R5, R5, R3
;     t3 = t2 - d
    SUB R5, R5, R4
;     resultado = t3
    ST a, R1
    ST b, R2
    ST c, R3
    ST d, R4
    ST resultado, R5
    HALT
```

O cálculo inteiro é um bloco básico. `t1`, `t2` e `t3` ficam só em R5, e os `ST` aparecem no fim do bloco.

| Caso | a, b, c, d | Esperado | Obtido no simulador |
|---|---|---|---|
| 1. exemplo do enunciado | 2, 3, 4, 5 | 15 | 15 |
| 2. resultado negativo | 1, 1, 1, 10 | -8 | -8 |
| 3. soma nula, operando negativo | -4, 4, 9, 0 | 0 | 0 |
| 4. fronteira: maior inteiro de 32 bits | 1073741822, 1, 2, -1 | 2147483647 | 2147483647 |

### 5.2 Maior de três números

**Linguagem de origem** (`programas/p2_maior_caso1.txt`)

```
// Problema 2 - maior de tres numeros
// Caso 1: exemplo do enunciado
// Esperado: maior = 12
principal() {
    int a = 7;
    int b = 12;
    int c = 5;
    int maior;

    if (a >= b) {
        if (a >= c) {
            maior = a;
        } else {
            maior = c;
        }
    } else {
        if (b >= c) {
            maior = b;
        } else {
            maior = c;
        }
    }
}
```

**Código de três endereços**

```
principal:
    a = 7
    b = 12
    c = 5
    ifFalse a >= b goto L1
    ifFalse a >= c goto L2
    maior = a
    goto L3
L2:
    maior = c
L3:
    goto L4
L1:
    ifFalse b >= c goto L5
    maior = b
    goto L6
L5:
    maior = c
L6:
L4:
```

**Quádruplas**

```
N    op         arg1             arg2       result
0    func       -                -          principal
1    =          7                -          a
2    =          12               -          b
3    =          5                -          c
4    ifFalse>=  a                b          L1
5    ifFalse>=  a                c          L2
6    =          a                -          maior
7    goto       -                -          L3
8    label      -                -          L2
9    =          c                -          maior
10   label      -                -          L3
11   goto       -                -          L4
12   label      -                -          L1
13   ifFalse>=  b                c          L5
14   =          b                -          maior
15   goto       -                -          L6
16   label      -                -          L5
17   =          c                -          maior
18   label      -                -          L6
19   label      -                -          L4
```

**Código-alvo**

```
principal:
;     a = 7
    LD R1, #7
;     b = 12
    LD R2, #12
;     c = 5
    LD R3, #5
;     ifFalse a >= b goto L1
    ST a, R1
    ST b, R2
    ST c, R3
    SUB R4, R1, R2
    BLTZ R4, L1
;     ifFalse a >= c goto L2
    LD R1, a
    LD R2, c
    SUB R3, R1, R2
    BLTZ R3, L2
;     maior = a
    LD R1, a
;     goto L3
    ST maior, R1
    BR L3
L2:
;     maior = c
    LD R1, c
    ST maior, R1
L3:
;     goto L4
    BR L4
L1:
;     ifFalse b >= c goto L5
    LD R1, b
    LD R2, c
    SUB R3, R1, R2
    BLTZ R3, L5
;     maior = b
    LD R1, b
;     goto L6
    ST maior, R1
    BR L6
L5:
;     maior = c
    LD R1, c
    ST maior, R1
L6:
L4:
    HALT
```

| Caso | a, b, c | Esperado | Obtido no simulador |
|---|---|---|---|
| 1. exemplo do enunciado | 7, 12, 5 | 12 | 12 |
| 2. fronteira: os dois maiores iguais | 9, 9, 4 | 9 | 9 |
| 3. fronteira: os três iguais | 5, 5, 5 | 5 | 5 |
| 4. todos negativos, o maior é o último | -8, -3, -1 | -1 | -1 |
| 5. fronteira: o primeiro e o terceiro empatam | 30, 2, 30 | 30 | 30 |

### 5.3 Fatorial iterativo

**Linguagem de origem** (`programas/p3_fatorial_caso1.txt`)

```
// Problema 3 - fatorial iterativo
// Caso 1: exemplo do enunciado
// Esperado: resultado = 120
principal() {
    int n = 5;
    int i = 2;
    int resultado = 1;

    while (i <= n) {
        resultado = resultado * i;
        i = i + 1;
    }
}
```

**Código de três endereços**

```
principal:
    n = 5
    i = 2
    resultado = 1
L1:
    ifFalse i <= n goto L2
    t1 = resultado * i
    resultado = t1
    t2 = i + 1
    i = t2
    goto L1
L2:
```

**Quádruplas**

```
N    op         arg1             arg2       result
0    func       -                -          principal
1    =          5                -          n
2    =          2                -          i
3    =          1                -          resultado
4    label      -                -          L1
5    ifFalse<=  i                n          L2
6    *          resultado        i          t1
7    =          t1               -          resultado
8    +          i                1          t2
9    =          t2               -          i
10   goto       -                -          L1
11   label      -                -          L2
```

**Código-alvo**

```
principal:
;     n = 5
    LD R1, #5
;     i = 2
    LD R2, #2
;     resultado = 1
    LD R3, #1
    ST n, R1
    ST i, R2
    ST resultado, R3
L1:
;     ifFalse i <= n goto L2
    LD R1, i
    LD R2, n
    SUB R3, R1, R2
    BGTZ R3, L2
;     t1 = resultado * i
    LD R1, resultado
    LD R2, i
    MUL R1, R1, R2
;     resultado = t1
;     t2 = i + 1
    ADD R2, R2, #1
;     i = t2
;     goto L1
    ST i, R2
    ST resultado, R1
    BR L1
L2:
    HALT
```

Para n = 0 e n = 1 a condição `i <= n` já é falsa na primeira vez (i = 2), e `resultado` continua 1.

| Caso | n | Esperado | Obtido no simulador |
|---|---|---|---|
| 1. exemplo do enunciado | 5 | 120 | 120 |
| 2. fronteira | 0 | 1 | 1 |
| 3. fronteira | 1 | 1 | 1 |
| 4. fronteira: maior fatorial em 32 bits | 12 | 479001600 | 479001600 |

### 5.4 Extra: fatorial recursivo

**Linguagem de origem** (`programas/p4_recursivo_caso4.txt`)

```
// Problema extra - fatorial recursivo
// Caso 4: n = 5
// Esperado: resultado = 120
int calcularFatorial(int n) {
    if (n <= 1) {
        return 1;
    }
    return n * calcularFatorial(n - 1);
}

principal() {
    int resultado;

    resultado = calcularFatorial(5);
}
```

**Código de três endereços**

```
calcularFatorial:
    ifFalse n <= 1 goto L1
    return 1
L1:
    t1 = n - 1
    param t1
    t2 = call calcularFatorial, 1
    t3 = n * t2
    return t3

principal:
    param 5
    t4 = call calcularFatorial, 1
    resultado = t4
```

**Quádruplas**

```
N    op         arg1             arg2       result
0    func       -                -          calcularFatorial
1    ifFalse<=  n                1          L1
2    return     1                -          -
3    label      -                -          L1
4    -          n                1          t1
5    param      t1               -          -
6    call       calcularFatorial 1          t2
7    *          n                t2         t3
8    return     t3               -          -
9    func       -                -          principal
10   param      5                -          -
11   call       calcularFatorial 1          t4
12   =          t4               -          resultado
```

**Código-alvo**

```
principal:
;     param 5
;     t4 = call calcularFatorial, 1
    LD R1, #5
    PUSH R1
    POP R1
    CALL calcularFatorial
;     resultado = t4
    ST resultado, R0
    HALT

calcularFatorial:
;     ifFalse n <= 1 goto L1
    ST calcularFatorial_n, R1
    SUB R2, R1, #1
    BGTZ R2, L1
;     return 1
    LD R0, #1
    RET
L1:
;     t1 = n - 1
    LD R1, calcularFatorial_n
    SUB R2, R1, #1
;     param t1
;     t2 = call calcularFatorial, 1
    PUSH R1
    PUSH R2
    POP R1
    CALL calcularFatorial
    POP R1
;     t3 = n * t2
    MUL R1, R1, R0
;     return t3
    MOV R0, R1
    RET
```

O `PUSH R1` antes do argumento salva o `n` desta chamada; o `POP R1` depois do `CALL` o recupera para a multiplicação.

| Caso | n | Esperado | Obtido no simulador |
|---|---|---|---|
| 1 | 0 | 1 | 1 |
| 2 | 1 | 1 | 1 |
| 3 | 4 | 24 | 24 |
| 4 | 5 | 120 | 120 |
| 5 | 12 | 479001600 | 479001600 |

---

## 6. Tratamento de erros

O compilador continua depois de um erro quando consegue e lista todos os que achou. Com qualquer erro, não gera `.tac` nem `.asm` e termina com código 1. Todos os testes estão em `testes/` e as saídas em `saidas/`.

### Léxicos

| Programa | Mensagem |
|---|---|
| `int x = 3 @ 2;` | `ERRO LEXICO na linha 2: caractere invalido '@'` |
| `int Contador = 0;` | `ERRO LEXICO na linha 1: identificador fora das convencoes 'Contador'` |
| `int somaTotal(int a) {` | `ERRO LEXICO na linha 1: identificador fora das convencoes 'somaTotal'` |
| `string NOME = "sem fim;` | `ERRO LEXICO na linha 1: string sem aspas de fechamento '"sem fim;'` |

O lexema inválido é descartado. Por isso um erro léxico costuma vir acompanhado de um sintático: em `3 @ 2` sobra `3 2`.

### Sintáticos

| Programa | Mensagem |
|---|---|
| `int x = 1` sem `;` | `ERRO SINTATICO na linha 3: syntax error, unexpected ID_LOCAL (perto de 'x')` |
| `int x = (2 + 3;` | `ERRO SINTATICO na linha 2: syntax error, unexpected PONTO_VIRGULA (perto de ';')` |
| `if (x > 0) x = 2;` | `ERRO SINTATICO na linha 3: syntax error, unexpected ID_LOCAL, expecting ABRE_CHAVE (perto de 'x')` |
| `int contador;` fora de função | `ERRO SINTATICO na linha 1: syntax error, unexpected ID_LOCAL, expecting PRINCIPAL or ID_FUNCAO or ID_GLOBAL (perto de 'contador')` |
| `int TOTAL;` dentro de função | `ERRO SINTATICO na linha 2: syntax error, unexpected ID_GLOBAL, expecting ID_LOCAL (perto de 'TOTAL')` |

A produção `comando → error ;` descarta tokens até o próximo `;` e a análise continua (recuperação em modo pânico).

### Semânticos

| Verificação | Mensagem |
|---|---|
| variável não declarada | `variavel 'y' nao declarada` |
| variável de bloco usada fora dele | `variavel 'dentro' nao declarada` |
| declaração duplicada | `'r' ja foi declarada neste escopo (linha 5)` |
| local com o nome de outra visível | `'i' ja foi declarada em um bloco externo de 'contarAte' (linha 3)` |
| atribuição incompatível | `atribuicao incompativel: 'x' e int, mas a expressao e float` |
| operador aritmético | `operador '+' nao se aplica aos tipos string e int` |
| operador relacional | `operador '<' exige operandos numericos, mas recebeu string e string` |
| função não declarada | `funcao 'calcularTotal' nao declarada` |
| quantidade de argumentos | `funcao 'somarValores' espera 2 argumento(s), mas recebeu 1` |
| tipo de argumento | `argumento 1 de 'dobrarValor' e string, mas o parametro e int` |
| tipo do `return` | `'pegarNome' deve retornar int, mas a expressao e string` |
| condição | `condicao do if deve ser bool, mas e int` |

Todas começam com `ERRO SEMANTICO na linha N:`. Uma expressão com erro recebe o tipo `T_ERRO`, que não gera novas mensagens (sem cascata).

### Programa correto que o código-alvo não suporta

Não é erro: o `.tac` é gerado, o `.asm` não, e aparece um aviso.

| Situação | Aviso |
|---|---|
| variável `bool` | `AVISO: codigo-alvo nao gerado: tipo bool nao suportado no codigo-alvo ('passou', linha 4).` |
| constante grande | `AVISO: codigo-alvo nao gerado: constante 3000000000 nao cabe em 32 bits.` |
| sem `principal` | `AVISO: codigo-alvo nao gerado: o programa nao tem a funcao principal.` |

### Erros no Assembly

Investigando com as mensagens do simulador, encontramos a diferença que definiu a nossa convenção de chamadas: o `POP` de um parâmetro dentro da função falha com *"POP encontrou endereço de retorno; use RET"*. Outro erro de execução possível é *"Variável não inicializada"*, quando o programa lê uma variável que nunca recebeu valor.

---

## 7. Limitações

**Linguagem**
- Não há entrada/saída, vetores, `for`, `else if` sem chaves, operadores lógicos (`&&`, `||`, `!`), resto da divisão nem comentário de bloco. Os valores de entrada são atribuídos no programa.
- O compilador não verifica se uma variável foi inicializada antes de ser lida (o simulador acusa) nem se toda função com tipo executa um `return` (R0 ficaria com um valor qualquer).
- As mensagens sintáticas vêm do Bison: trechos em inglês e nomes de tokens.
- O lexema inválido é descartado, o que pode gerar um erro sintático a mais.
- Um erro sintático fora do corpo de uma função encerra a análise, porque a recuperação só existe em `comando`.

**Tipos e operações no código-alvo**
- Só `int`. Programas com `float`, `bool` ou `string` são analisados e geram `.tac`, mas não `.asm`.
- Uma comparação só vira código como condição de `if`/`while`, não como valor (`bool b = x > 3;`).
- Aritmética de 32 bits sem detecção de estouro: 13! já não cabe.
- A comparação usa `a - b`. Se a subtração estourar 32 bits (por exemplo, 2000000000 comparado com -2000000000), o desvio sai errado.
- Divisão por zero só é detectada pelo simulador.

**Funções**
- No máximo 7 parâmetros (R1 a R7).
- Duas funções cujos nomes só diferem em maiúsculas/minúsculas não são aceitas no código-alvo, porque o simulador ignora a caixa dos rótulos.
- Em `A + f()`, com `A` global, `A` é lida **depois** da chamada: se `f` mudar `A`, vale o novo valor.
- A recursão é limitada pelo simulador: 4.096 posições de pilha e 50.000 instruções.

**Registradores**
- Os descritores valem só dentro do bloco básico: no começo de cada bloco as variáveis são recarregadas da memória, o que gera `LD`/`ST` a mais nos laços.
- Todo argumento passa pela pilha, mesmo quando já está no registrador certo (`PUSH R1` / `POP R1`).
- Não há otimização de código: `BR` para a linha seguinte e rótulos seguidos são mantidos.

**Capacidade:** até 64 níveis de escopo e 1.024 símbolos.
