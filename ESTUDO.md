# Estudo da seção 6: geração de código-alvo

Passo a passo do gerador que está na seção 6 do `sintatico.y`, com exemplos reais, e um simulado no fim. Todo Assembly abaixo foi gerado pelo compilador.

## 1. O caminho do código

```
alvo_gerar                       escreve o .asm inteiro
 └─ gerar_trecho(função)         uma função por vez (ou as inicializações de globais)
     ├─ analisar_vivacidade      quais valores ainda serão usados em cada ponto
     └─ para cada quádrupla
         ├─ gerar_aritmetica     + - * /
         ├─ gerar_menos          - unário
         ├─ gerar_copia          x = y
         ├─ gerar_desvio_condicional   ifFalse a < b goto L
         ├─ gerar_chamada        param ... call
         └─ gerar_return         return
```

Quem escolhe registrador são `carregar` (operandos) e `get_reg_destino` (resultado), e as duas usam `get_reg`.

## 2. As três ideias que sustentam tudo

**Descritor de registradores** – responde "o que há em R3?". É `reg_nomes[3]`.

**Descritor de endereços** – responde "onde está o valor de `x`?". É a `struct Nome`: `reg` diz o registrador (-1 = nenhum) e `mem_ok` diz se a memória está atualizada.

**Vivacidade** – responde "o valor de `x` ainda será usado?". `ENTRA(i)` são os vivos antes da quádrupla `i`; `SAI(i)`, os vivos depois.

Com as três, a regra do *spill* cabe em uma frase: **só é preciso gravar um valor antes de reutilizar o registrador se ele está vivo e a memória está desatualizada.**

## 3. Exemplo 1: expressão (`p1_expressao_caso1`)

| Quádrupla | Assembly | Descritor de registradores depois |
|---|---|---|
| `a = 2` | `LD R1, #2` | R1 {a} |
| `b = 3` | `LD R2, #3` | R1 {a} R2 {b} |
| `c = 4` | `LD R3, #4` | R1 {a} R2 {b} R3 {c} |
| `d = 5` | `LD R4, #5` | R1 {a} R2 {b} R3 {c} R4 {d} |
| `t1 = a + b` | `ADD R5, R1, R2` | … R5 {t1} |
| `t2 = t1 * c` | `MUL R5, R5, R3` | … R5 {t2} |
| `t3 = t2 - d` | `SUB R5, R5, R4` | … R5 {t3} |
| `resultado = t3` | nenhuma | … R5 {t3, resultado} |
| fim do bloco | `ST a, R1` … `ST resultado, R5` | vazio |

- `t1 = a + b` não pode usar R1 nem R2: `a` e `b` são locais de `principal` e ficam vivas até o fim (o resultado precisa aparecer na memória). Então `get_reg` devolve o primeiro vazio, R5.
- `t2 = t1 * c` reaproveita R5: `t1` **morre** ali (`pode_destruir`).
- `resultado = t3` só mexe nos descritores.
- No fim, `t3` não é gravado porque está morto. `resultado` é.

## 4. Exemplo 2: laço (`p3_fatorial_caso1`)

```
    LD R1, #5               n = 5
    LD R2, #2               i = 2
    LD R3, #1               resultado = 1
    ST n, R1                fim do bloco: L1 começa outro
    ST i, R2
    ST resultado, R3
L1:                         descritores zerados
    LD R1, i                ifFalse i <= n goto L2
    LD R2, n
    SUB R3, R1, R2          i - n
    BGTZ R3, L2             i <= n é falso quando i - n > 0
    LD R1, resultado        t1 = resultado * i
    LD R2, i
    MUL R1, R1, R2          o valor antigo de resultado morre: reaproveita R1
    ADD R2, R2, #1          t2 = i + 1; o valor antigo de i morre: reaproveita R2
    ST i, R2                fim do bloco, antes do BR
    ST resultado, R1
    BR L1
L2:
    HALT
```

**Por que zerar tudo em `L1`?** Chega-se a `L1` por dois caminhos: de cima e pelo `BR`. Em cada um os registradores podem ter coisas diferentes; a memória é o único lugar igual nos dois.

**Por que os `ST` vêm antes do `BR`?** Depois do desvio eles nunca executariam.

## 5. Exemplo 3: spill (`testes/validos/spill.txt`)

São 8 variáveis vivas para 7 registradores. Com R1 a R7 ocupados por `a` a `g`:

```
;     h = 8
    ST a, R1                spill: a está viva e só em R1
    LD R1, #8
;     t1 = a + b
    ST h, R1                spill de h para trazer a de volta
    LD R1, a
    ST c, R3                spill de c: t1 precisa de um registrador
    ADD R3, R1, R2
;     t2 = t1 + c
    LD R1, c                a também está na memória: reutilizar R1 não custa ST
    ADD R3, R3, R1          t1 morre: reaproveita R3
```

`get_reg` não achou registrador vazio e escolheu o de menor `custo` (número de `ST`). Empate: o de menor número. R1 e R2 não podem ser escolhidos para `t1` porque são os operandos da própria instrução (parâmetros `p1` e `p2`).

## 6. Exemplo 4: recursão (`p4_recursivo_caso4`)

```
calcularFatorial:                    n chega em R1
    ST calcularFatorial_n, R1        n está viva em L1: grava antes do desvio
    SUB R2, R1, #1
    BGTZ R2, L1                      n <= 1 é falso quando n - 1 > 0
    LD R0, #1                        return 1
    RET
L1:
    LD R1, calcularFatorial_n        t1 = n - 1
    SUB R2, R1, #1                   não reaproveita R1: n ainda será usada
    PUSH R1                          salva n: está viva depois da chamada
    PUSH R2                          argumento t1
    POP R1                           ... vai para R1
    CALL calcularFatorial            empilha o endereço de retorno
    POP R1                           recupera n
    MUL R1, R1, R0                   t3 = n * t2 (t2 está em R0)
    MOV R0, R1                       return t3
    RET
```

Pilha durante `calcularFatorial(3)` (fundo à esquerda):

| Momento | Pilha |
|---|---|
| entrou com n = 3 | `ret_p` |
| vai chamar com 2 | `ret_p`, 3, `ret_f` |
| vai chamar com 1 | `ret_p`, 3, `ret_f`, 2, `ret_f` |
| `RET` com R0 = 1 | `ret_p`, 3, `ret_f`, 2 |
| `POP` do 2, R0 = 2, `RET` | `ret_p`, 3 |
| `POP` do 3, R0 = 6, `RET` | vazia |

## 7. Exemplo 5: argumentos trocados (`testes/validos/troca_de_argumentos.txt`)

`inverterSubtracao(a, b)` recebe `a` em R1 e `b` em R2 e chama `subtrairValores(b, a)`:

```
    PUSH R2
    PUSH R1
    POP R2
    POP R1
    CALL subtrairValores
```

Sem a pilha, seria `MOV R1, R2` e depois `MOV R2, R1`, e o valor de `a` já teria sido perdido. É o motivo de **todo** argumento passar pela pilha.

## 8. Simulado

Tente responder em voz alta antes de abrir a resposta.

<details><summary>1. O que muda no Assembly do exemplo 1 se <code>a</code> fosse usada em uma expressão que não é a última?</summary>

Nada no cálculo: o descritor sabe que `a` está em R1 e usa R1 sem `LD`.
</details>

<details><summary>2. Por que <code>t1</code> nunca aparece em um <code>ST</code> nos quatro problemas?</summary>

Porque morre dentro do mesmo bloco básico. `descarregar` só grava o que está em `vivos`.
</details>

<details><summary>3. Um temporário pode ir para a memória alguma vez?</summary>

Sim: em um *spill* com ele vivo, ou se for usado depois de uma chamada dentro de `principal`. Em outras funções, nesse último caso, ele vai para a pilha.
</details>

<details><summary>4. O que são as quádruplas líderes e onde aparecem no código?</summary>

São as que começam um bloco: a primeira, o destino de um desvio e a seguinte a um desvio. No código, `label` em `gerar_trecho` e o `limpar_descritores` depois de cada desvio.
</details>

<details><summary>5. Por que a vivacidade é calculada de trás para frente?</summary>

Porque "será usado depois" depende das instruções seguintes.
</details>

<details><summary>6. Por que repetir o cálculo até nada mudar?</summary>

Nos laços, o sucessor do `goto` está antes dele. Uma passada só não veria o uso no começo do laço.
</details>

<details><summary>7. Como <code>a == b</code> é traduzido em um <code>if</code>?</summary>

`SUB Rd, Ra, Rb` e `BNEZ Rd, L`: pula o corpo se a diferença não for zero.
</details>

<details><summary>8. Por que R0 nunca é escolhido por <code>get_reg</code>?</summary>

O laço começa em R1. R0 é reservado para o valor de retorno.
</details>

<details><summary>9. O que acontece se uma função altera uma global?</summary>

O chamador grava as globais modificadas antes do `CALL` e, depois dele, zera os descritores. A próxima leitura faz `LD` e vê o valor novo. A função chamada grava a global antes do `RET`, porque globais estão em `vivo_fim`.
</details>

<details><summary>10. Por que <code>principal</code> usa <code>ST</code> e as outras funções usam <code>PUSH</code> para preservar valores?</summary>

`principal` executa uma vez só, e cada variável dela tem um endereço só para ela. As outras podem ser recursivas: a mesma posição de memória seria sobrescrita pela chamada de dentro.
</details>

<details><summary>11. O que acontece se tirarmos o <code>PUSH R1</code> da recursão?</summary>

Perde-se o `n` daquela chamada, e o `POP` seguinte tentaria retirar outra coisa da pilha. Os programas aleatórios detectaram esse defeito quando o colocamos de propósito.
</details>

<details><summary>12. Por que o código da função <code>principal</code> vem primeiro no <code>.asm</code>?</summary>

O simulador começa na primeira instrução, e `principal` termina em `HALT`, então a execução nunca entra por engano nas funções.
</details>

<details><summary>13. Como uma variável chamada <code>r1</code> é tratada?</summary>

Vira `Var_r1` na memória (`nome_na_memoria`), porque o simulador confundiria com o registrador.
</details>

<details><summary>14. Cite uma comparação em que o método falha.</summary>

2000000000 > -2000000000: a subtração estoura 32 bits e o sinal sai trocado.
</details>

<details><summary>15. Qual é a maior ineficiência do código gerado?</summary>

Recarregar as variáveis da memória no começo de cada bloco, o que repete `LD` e `ST` a cada volta do laço. Uma alocação global de registradores evitaria, mas não é exigida.
</details>
