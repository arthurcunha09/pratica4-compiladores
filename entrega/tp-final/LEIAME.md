# Trabalho Prático Compiladores – Parte II

**Grupo:** Vinicius Niquini e Arthur Cunha
**Repositório:** https://github.com/arthurcunha09/pratica4-compiladores

## Compilar

Precisa de `gcc`, `flex` e `bison` (Linux ou WSL):

```bash
bison -d sintatico.y
flex lexico.l
gcc sintatico.tab.c lex.yy.c -o compilador
```

Ou apenas `make`.

## Executar

```bash
./compilador programas/p1_expressao_caso1.txt
```

O compilador mostra todas as etapas e grava, ao lado do programa, o código intermediário (`.tac`) e o Assembly (`.asm`). Com qualquer erro léxico, sintático ou semântico, lista os erros e não gera arquivos.

No simulador do Moodle: **Abrir .asm** → apagar a *Memória inicial* → **Executar** → ver a tabela *Memória*.

## Conteúdo

| Arquivo | O que é |
|---|---|
| `lexico.l` | analisador léxico (Flex) |
| `sintatico.y` | o resto do compilador (Bison) |
| `programas/` | os três problemas obrigatórios e o extra, 18 casos |
| `saidas/programas/` | `.tac`, `.asm` e saída do compilador de cada caso |
| `testes/` | programas válidos e inválidos |
| `saidas/` | saída do compilador para cada teste |
| `ferramentas/` | só para testar (Python); não faz parte do compilador |

O relatório técnico (`relatorio.pdf`) é enviado em arquivo separado, fora do zip, conforme o enunciado.

Outros comandos: `make programas` (gera os `.tac` e `.asm` dos problemas), `make testes` (roda todos os testes), `make verificar` (confere os resultados num interpretador próprio; precisa de Python 3).
