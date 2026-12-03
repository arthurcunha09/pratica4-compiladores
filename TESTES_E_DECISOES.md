# Testes e decisões do TP final

Registro do que foi testado, onde foi testado e por que cada decisão foi tomada. O relatório da entrega está em [`relatorio/relatorio.md`](relatorio/relatorio.md).

## Parte 1 – Testes

### Resumo

| Teste | Onde rodou | Resultado |
|---|---|---|
| 18 casos dos 4 problemas | **simulador do Moodle** | 18 corretos |
| `validos/exemplo_enunciado.txt` | **simulador do Moodle** | x = 30, y = 20, SOMA = 30, como esperado |
| `validos/spill.txt` (8 variáveis vivas, 7 registradores) | **simulador do Moodle** | s = 36, como esperado |
| `validos/troca_de_argumentos.txt` | **simulador do Moodle** | r = 8, como esperado |
| 18 casos dos 4 problemas (`make verificar`) | interpretador próprio | 18 corretos, com os mesmos valores do simulador |
| 27 testes da Prática 4 | compilador | as 27 saídas antigas continuam iguais; só há linhas novas no fim dos válidos |
| 3 testes novos do que o código-alvo não suporta | compilador | o aviso esperado, com `.tac` e sem `.asm` |
| 1.500 programas aleatórios | interpretador próprio | 1.275 corretos, 225 pulados, nenhum errado |
| 3 defeitos colocados de propósito no gerador | interpretador próprio | os 3 foram detectados pelos programas aleatórios |
| Versão em módulos × versão em dois arquivos | compilador | saída, `.tac` e `.asm` idênticos em 28 programas |

O **interpretador próprio** (`ferramentas/simular.py`) não faz parte do compilador. Ele segue as regras medidas no simulador e serve para testar rápido; quem valida é o simulador do Moodle. Os programas aleatórios **não** foram executados no simulador do Moodle.

### Problemas do TP no simulador do Moodle

Cada `.asm` de `saidas/programas/` foi executado sem edição, com a *Memória inicial* vazia (03/12/2026). Em todos os 18: estado *Finalizado* e `SP = 0`.

| Programa | Entrada | Variável | Esperado | Obtido |
|---|---|---|---|---|
| `p1_expressao_caso1` | 2, 3, 4, 5 | `resultado` | 15 | 15 |
| `p1_expressao_caso2` | 1, 1, 1, 10 | `resultado` | -8 | -8 |
| `p1_expressao_caso3` | -4, 4, 9, 0 | `resultado` | 0 | 0 |
| `p1_expressao_caso4` | 1073741822, 1, 2, -1 | `resultado` | 2147483647 | 2147483647 |
| `p2_maior_caso1` | 7, 12, 5 | `maior` | 12 | 12 |
| `p2_maior_caso2` | 9, 9, 4 | `maior` | 9 | 9 |
| `p2_maior_caso3` | 5, 5, 5 | `maior` | 5 | 5 |
| `p2_maior_caso4` | -8, -3, -1 | `maior` | -1 | -1 |
| `p2_maior_caso5` | 30, 2, 30 | `maior` | 30 | 30 |
| `p3_fatorial_caso1` | 5 | `resultado` | 120 | 120 |
| `p3_fatorial_caso2` | 0 | `resultado` | 1 | 1 |
| `p3_fatorial_caso3` | 1 | `resultado` | 1 | 1 |
| `p3_fatorial_caso4` | 12 | `resultado` | 479001600 | 479001600 |
| `p4_recursivo_caso1` | 0 | `resultado` | 1 | 1 |
| `p4_recursivo_caso2` | 1 | `resultado` | 1 | 1 |
| `p4_recursivo_caso3` | 4 | `resultado` | 24 | 24 |
| `p4_recursivo_caso4` | 5 | `resultado` | 120 | 120 |
| `p4_recursivo_caso5` | 12 | `resultado` | 479001600 | 479001600 |

### Testes de erro

| Pasta de `testes/` | Quantidade | O que cobre |
|---|---|---|
| `validos/` | 8 | exemplo do enunciado, programa completo, recursão, escopos, conversões, chamada como comando, *spill*, argumentos trocados |
| `erros_lexicos/` | 5 | caractere inválido, identificadores fora da convenção, string aberta |
| `erros_sintaticos/` | 5 | falta de `;`, parêntese aberto, `if` sem chaves, global e local no lugar errado |
| `erros_semanticos/` | 11 | declarações, tipos, chamadas, `return`, condições, escopos |
| `alvo_nao_suportado/` | 3 | `bool` como valor, constante maior que 32 bits, programa sem `principal` |

A saída de cada teste está em `saidas/<pasta>__<arquivo>.txt`.

### Programas aleatórios

`ferramentas/teste_aleatorio.py` gera programas com expressões aninhadas, `if`/`else`, `while`, globais, funções com até 5 parâmetros, recursão e nomes "perigosos" (`t1`, `r2`, `ld`, `R1`, `ADD`). Para cada um, executa o **código de três endereços** num interpretador e o **Assembly** em outro, e compara o valor final das globais e das locais de `principal`. Pulamos os programas com divisão por zero ou execução longa demais.

Para saber se o teste pega erros de verdade, tiramos uma peça do gerador de cada vez:

| Defeito colocado | Foi detectado? |
|---|---|
| não fazer o `ST` do *spill* | sim |
| não empilhar os valores vivos antes do `CALL` | sim |
| `principal` não gravar as locais antes do `CALL` | sim |

### Como repetir

```bash
make                 # compila
make programas       # gera os .tac e .asm dos problemas
make verificar       # compara a memória final com o "// Esperado" de cada programa
make saidas          # regrava saidas/ ; "git diff saidas" mostra qualquer mudança
python3 ferramentas/teste_aleatorio.py 0 1500 ./compilador
```

No simulador: **Abrir .asm** → apagar a *Memória inicial* → **Executar** → conferir a tabela *Memória*.

## Parte 2 – Decisões

### Organização

| Decisão | Por quê |
|---|---|
| Compilador inteiro em `sintatico.y` e `lexico.l` | é o formato de entrega escolhido pelo grupo; compila com três comandos |
| `sintatico.y` dividido em 6 seções numeradas | o arquivo é grande; o índice está no topo |
| `.tac` e `.asm` gravados sempre, ao lado do programa | o TP pede que o compilador gere o arquivo automaticamente |
| Com erro, nenhum arquivo é gerado | um `.asm` de programa errado só confundiria |
| `entrega/` com `pratica4/` e `tp-final/` | a Prática 4 fica guardada sem mudanças e não se confunde com o TP final |

### Código-alvo

| Decisão | Por quê | Alternativa descartada |
|---|---|---|
| Descritores de registradores e de endereços, válidos só no bloco básico | é o método dos slides e dá para explicar passo a passo | carregar e gravar a cada instrução: mais simples, mas não gerencia os 8 registradores |
| R0 só para retorno | a convenção sugerida pelo simulador; nunca é sobrescrito por um cálculo | usar R0 como registrador comum |
| *Spill* do registrador que custa menos `ST` | simples e razoável; o TP não pede alocação ótima | coloração de grafos |
| Análise de vivacidade em vez de gravar tudo | temporário que morre no bloco não vai para a memória | gravar todo temporário no fim do bloco |
| Comparação com `SUB` e o desvio contrário | uma subtração e um desvio resolvem os seis operadores, porque o simulador tem os seis desvios com zero | só `BLTZ`, como nos slides: precisaria trocar operandos e fazer dois testes em `==` e `!=` |
| Salto incondicional `BR` | é o que o simulador aceita (a lista de exercícios usa `JP`) | – |
| `t = -a` vira `MUL Rt, Ra, #-1` | o simulador não tem instrução de negação e aceita constante negativa | `LD #0` e `SUB`: uma instrução a mais |
| Cópia `x = y` sem instrução | basta registrar no descritor que `x` está no registrador de `y` | `MOV` |
| Argumentos passam pela pilha até R1..Rn **antes** do `CALL` | o `CALL` guarda o endereço de retorno na mesma pilha, e um `POP` dentro da função dá erro no simulador; passar pela pilha evita que um argumento apague outro | `POP` dentro da função, como no slide |
| O chamador salva os registradores | só ele sabe, pela vivacidade, o que ainda vai usar | a função chamada salvar tudo |
| Na recursão, salvar na pilha, e não na memória | a memória das locais é uma só para todas as chamadas | registro de ativação na memória: o simulador não tem endereçamento indireto |
| `principal` primeiro, funções depois do `HALT` | a execução começa na primeira linha | `BR principal` no começo |
| Locais de função chamadas `funcao_nome` na memória | duas funções podem ter variáveis de mesmo nome | – |
| `Var_nome` para nomes como `r1` ou `add` | o simulador os confundiria com registrador ou instrução | proibir esses nomes na linguagem |
| Só `int`, com aviso claro para o resto | é o que a máquina oferece; os problemas do TP só usam inteiros | – |

### Revisão das etapas anteriores

| Problema encontrado | Correção |
|---|---|
| uma variável chamada `t1` colidia com o temporário `t1` | `novo_temp()` pula os nomes visíveis |
| aviso do Bison sobre a associatividade de `MENOS_UNARIO` | `%precedence` no lugar de `%right` |
| símbolos além do limite de 1.024 sumiam da tabela em silêncio | agora o compilador para com uma mensagem |
| as quádruplas não diziam a que função pertenciam | novo campo `funcao` |

As limitações conhecidas estão na seção 7 do relatório.
