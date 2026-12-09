# Roteiro da apresentação

## Resumo de 1 minuto por etapa

**Léxico (`lexico.l`).** O Flex transforma as expressões regulares em um autômato que devolve tokens. O nome já diz a categoria: global em MAIÚSCULAS, local em minúsculas, função com verbo no infinitivo (`calcularFatorial`). Empates: ganha o maior casamento; depois, a regra que vem primeiro. Por isso as reservadas vêm antes dos identificadores.

**Sintático (`sintatico.y`, seção 1).** O Bison gera um analisador ascendente LALR(1): empilha tokens e reduz pela produção. São 135 estados e nenhum conflito sobrando. A gramática de expressões é ambígua de propósito; as linhas `%left` e `%precedence` resolvem os 110 conflitos *shift/reduce*. Não há `else` pendente porque as chaves são obrigatórias.

**Semântico (seções 3 e 4).** Tradução dirigida pela sintaxe: cada redução executa uma ação. A tabela de símbolos é uma pilha de escopos. Verificamos declaração, tipos, argumentos, retorno e condições. Uma expressão com erro vira `T_ERRO` e não gera mensagens em cascata.

**Código intermediário (seção 5).** Três endereços, guardado em quádruplas `(op, arg1, arg2, result)`. `novo_temp` e `novo_rotulo` são contadores. `if` e `while` usam `ifFalse ... goto L`, com a comparação dentro da própria instrução.

**Código-alvo (seção 6).** Percorre as quádruplas de cada função. Usa descritor de registradores, descritor de endereços, `get_reg` e análise de vivacidade. No fim de cada bloco básico, os valores vivos vão para a memória. Chamadas: argumentos em R1..Rn, resultado em R0, chamador salva na pilha o que ainda vai usar.

## Demonstração

**1. Compilar do zero**

```bash
make clean && make
```

**2. Os quatro problemas** – mostre que o `.asm` é gerado na hora

```bash
./compilador programas/p1_expressao_caso1.txt
./compilador programas/p2_maior_caso1.txt
./compilador programas/p3_fatorial_caso1.txt
./compilador programas/p4_recursivo_caso4.txt
ls programas/*.asm
```

**3. No simulador** – **Abrir .asm** → apagar a *Memória inicial* → **Executar** → ler a tabela *Memória*:

| Arquivo | Variável | Resultado |
|---|---|---|
| `p1_expressao_caso1.asm` | `resultado` | 15 |
| `p2_maior_caso1.asm` | `maior` | 12 |
| `p3_fatorial_caso1.asm` | `resultado` | 120 |
| `p4_recursivo_caso4.asm` | `resultado` | 120 |

No recursivo, use **Próximo passo** e mostre a pilha crescendo.

**4. Fronteiras** – `p2_maior_caso3` (5, 5, 5), `p3_fatorial_caso2` (n = 0), `p3_fatorial_caso3` (n = 1). Para todos de uma vez: `make verificar` (interpretador próprio, só como conferência).

**5. Erros** – um de cada tipo

```bash
./compilador testes/erros_lexicos/caractere_invalido.txt
./compilador testes/erros_sintaticos/falta_ponto_virgula.txt
./compilador testes/erros_semanticos/tipos_expressao.txt
```

**6. Se o professor pedir um teste novo** – escreva em `teste.txt`, rode `./compilador teste.txt` e abra `teste.asm`. Lembre: locais em minúsculas, chaves obrigatórias, só `int`, e **inicialize** toda variável antes de ler.

## Perguntas prováveis

**1. Por que LALR(1)?**
É o que o Bison constrói por padrão, e basta: a nossa gramática não tem conflito. O LR(1) canônico teria 221 estados contra 135. O LALR junta estados de mesmo núcleo, e isso não criou *reduce/reduce*. LL(1) não serve: há recursão à esquerda.

**2. Como os conflitos foram resolvidos?**
Com precedência e associatividade. Se o próximo operador tem precedência maior, empilha; se menor, reduz; se igual, `%left` manda reduzir. O `-` unário usa `%prec MENOS_UNARIO`.

**3. Como o `get_reg` escolhe o registrador?**
Se o operando já está em um, usa esse. Para o resultado, aproveita o registrador de um operando que morre ali ou o do valor antigo do resultado. Senão, um vazio de R1 a R7. Senão, o que precisa de menos `ST`.

**4. O que acontece com o valor quando um registrador é reutilizado?**
*Spill*: se o valor está vivo e a memória está desatualizada (`mem_ok = 0`), `guardar` faz o `ST` antes. Se o valor não será mais usado, é descartado.

**5. O que é um bloco básico e por que zerar os descritores no fim dele?**
É uma sequência sem desvio no meio: começa em um rótulo ou depois de um desvio. No começo de um bloco a execução pode ter vindo de dois lugares, e não dá para saber o que está nos registradores. Por isso os valores vivos vão para a memória, que é o ponto de encontro.

**6. Como sabe se um valor está vivo?**
`analisar_vivacidade`: de trás para frente, entra = (sai − definidos) ∪ usados; sai = união das entradas dos sucessores. Repete até estabilizar, por causa dos laços.

**7. Por que os `ST` do problema 1 ficam todos no fim?**
O programa é um bloco só. O descritor de endereços sabe que o valor de `a` está em R1 e que a memória está desatualizada; a gravação só acontece no fim do bloco.

**8. Como é traduzido `while (i <= n)`?**
`L1:`, `SUB R3, R1, R2` (i − n), `BGTZ R3, L2`, corpo, `BR L1`, `L2:`. O `ifFalse` sai do laço quando `i <= n` é falso, ou seja, quando i − n > 0.

**9. Como a pilha funciona na recursão?**
Antes do `CALL`, o chamador empilha o `n` que ainda vai multiplicar. O `CALL` empilha o endereço de retorno. No caso base, a pilha de `calcularFatorial(3)` é `ret_p, 3, ret_f, 2, ret_f`. Cada `RET` tira um endereço e cada `POP` recupera o `n` daquela chamada. Sem isso, a memória `calcularFatorial_n` teria só o último valor.

**10. Por que `PUSH R1` seguido de `POP R1` antes do `CALL`?**
É a regra geral: `param` empilha e o `call` desempilha em R1..Rn. Com dois argumentos, passar direto de um registrador para outro poderia apagar um deles (trocar R1 com R2, por exemplo). Quando já está no lugar certo é redundante, mas não é errado.

**11. Por que o `POP` do parâmetro não fica dentro da função, como no slide?**
No simulador o endereço de retorno está no topo da pilha nesse momento, e o `POP` falha: *"POP encontrou endereço de retorno; use RET"*.

**12. Por que não há backpatching?**
O rótulo é um nome criado por `novo_rotulo()` antes de o destino existir. O `goto` já sai com o nome certo, e quem resolve o endereço é o simulador.

**13. E se eu usar `float`?**
As análises e o `.tac` funcionam. O `.asm` não é gerado e aparece um aviso dizendo o motivo. A máquina só tem inteiros.

**14. Onde a comparação pode falhar?**
A subtração `a - b` pode estourar 32 bits com valores muito grandes de sinais opostos. Está nas limitações.

## Onde achar no `sintatico.y`

| Assunto | Função |
|---|---|
| atributos da expressão | `struct Expr`, no começo |
| `if` e `while` | `comando_if`, `comando_while`, `desvio_se_falso` |
| chamada (verificação e `param`/`call`) | `expr_chamada` |
| tabela de símbolos | `ts_abrir_escopo`, `ts_buscar`, `ts_inserir` |
| quádruplas | `emitir`, `novo_temp`, `novo_rotulo` |
| vivacidade | `analisar_vivacidade` |
| descritores | `Nome`, `reg_nomes`, `associar`, `descarregar` |
| escolha de registrador | `get_reg`, `get_reg_destino` |
| desvios | `gerar_desvio_condicional` |
| chamada no Assembly | `gerar_chamada` |
