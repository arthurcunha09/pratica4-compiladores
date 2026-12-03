#ifndef CODIGO_H
#define CODIGO_H

#include <stdio.h>

/* Instrucao de tres enderecos. Campos nao usados ficam NULL (impresso "-").
 * A convencao de cada op esta documentada no README e em codigo.c. */
typedef struct {
    char *op;
    char *arg1;
    char *arg2;
    char *result;
    char *funcao;     /* funcao a que pertence (NULL = inicializacao de global) */
} Quadrupla;

void  emitir(const char *op, const char *arg1, const char *arg2, const char *result);
char *novo_temp(void);      /* t1, t2, ...  */
char *novo_rotulo(void);    /* L1, L2, ...  */

/* As quadruplas emitidas daqui em diante pertencem a esta funcao (NULL = nenhuma). */
void ci_funcao_atual(const char *nome);

/* leitura da lista, para o gerador de codigo-alvo */
int ci_total(void);
const Quadrupla *ci_quadrupla(int i);

void ci_imprimir_instrucao(FILE *f, const Quadrupla *q);
void ci_imprimir_texto(FILE *f);
void ci_imprimir_quadruplas(FILE *f);

#endif
