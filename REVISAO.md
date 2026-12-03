# Para o Vinicius revisar

Branch `tp-final`, criada a partir do seu commit `39f0e8f`. Nada foi enviado para a `main`.

**Revise pelo pull request:** https://github.com/arthurcunha09/pratica4-compiladores/pull/1 (aba *Files changed*; comentários direto nas linhas; no fim, *Review changes*).

## O que mudou, arquivo por arquivo

| Arquivo | Mudança |
|---|---|
| `sintatico.y` | agora contém **tudo**, como na sua versão da Prática 4: gramática, semântica, tabela, quádruplas e o gerador de código-alvo (seção 6, nova). A gramática e as mensagens de erro não mudaram. |
| `lexico.l` | sem mudança |
| `tabela.*`, `codigo.*`, `tipos.h` | saíram: viraram as seções 4 e 5 do `sintatico.y` (continuam no histórico do git) |
| `Makefile` | compila só os dois arquivos; novos alvos `programas`, `saidas`, `verificar` e `entrega` |
| `programas/` | novo: 18 casos dos 3 problemas e do extra |
| `saidas/programas/` | novo: `.tac`, `.asm` e saída do compilador de cada caso |
| `saidas/*.txt` | os testes válidos ganharam a seção do Assembly no fim; o resto é igual |
| `testes/alvo_nao_suportado/` | novo: 3 programas corretos que só geram `.tac` |
| `ferramentas/` | novo, só para testar: interpretador do Assembly e gerador de programas aleatórios (Python) |
| `relatorio/` | novo: relatório com as 7 seções pedidas, em Markdown e PDF |
| `testes/validos/` | novos: `spill.txt` e `troca_de_argumentos.txt` |
| `TESTES_E_DECISOES.md` | novo: o que foi testado e por que cada decisão |
| `APRESENTACAO.md` | novo: roteiro e perguntas prováveis |
| `ESTUDO.md` | novo: a seção 6 passo a passo e um simulado com respostas |
| `README.md` | atualizado |
| `entrega/pratica4/` | a sua versão da Prática 4, só mudou de pasta (antes ficava direto em `entrega/`) |
| `entrega/tp-final/` | novo: cópia de `lexico.l` e `sintatico.y` (`make entrega` atualiza) |

## Mudanças no código que já existia

1. `novo_temp()` pula nomes já declarados: antes, uma variável `t1` colidia com o temporário `t1`.
2. `Quadrupla` ganhou o campo `funcao`, usado para separar as funções no Assembly.
3. `%precedence MENOS_UNARIO` no lugar de `%right` (tirou um aviso do Bison).
4. Passar de 1.024 símbolos agora para o compilador com uma mensagem.
5. `main` grava sempre `<programa>.tac` e `<programa>.asm`. O segundo argumento continua valendo.

## O que testar

- [ ] `make clean && make` sem avisos
- [ ] `make testes`: as mensagens de erro são as mesmas de antes
- [ ] `make verificar`: 18 de 18 corretos
- [ ] Abrir no simulador pelo menos `p1_expressao_caso1`, `p2_maior_caso3`, `p3_fatorial_caso2` e `p4_recursivo_caso4` (arquivos em `saidas/programas/`)
- [ ] Escrever um programa seu, com `if`, `while` e uma função, e conferir no simulador
- [ ] Ler a seção 6 de `sintatico.y`, começando pelo comentário do topo e por `gerar_chamada`: os dois precisam saber explicar
- [ ] Ler `relatorio/relatorio.md`, principalmente a seção 7 (limitações)

## Decisões em que vale a sua opinião

- O relatório está em PDF para a entrega. Se mudar o `relatorio.md`, o PDF precisa ser gerado de novo: `python ferramentas/gerar_pdf.py` (Windows, com Edge e `gh`), e depois `make entrega`.
