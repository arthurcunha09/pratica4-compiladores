#ifndef ALVO_H
#define ALVO_H

#include <stdio.h>

/* Geracao de codigo-alvo: le as quadruplas (codigo.c) e a tabela de simbolos
 * (tabela.c) e escreve o Assembly do Simulador da Maquina Hipotetica do Aho. */

/* Devolve NULL se o programa pode ser traduzido; senao, o motivo. */
const char *alvo_motivo_nao_suportado(void);

/* Escreve o Assembly do programa inteiro em f. */
void alvo_gerar(FILE *f);

#endif
