#include <stdlib.h>
#include <string.h>
#include <stdarg.h>
#include <ctype.h>
#include <errno.h>
#include "alvo.h"
#include "codigo.h"
#include "tabela.h"

/*
 * GERACAO DE CODIGO-ALVO
 *
 * Maquina: R0..R7, inteiros de 32 bits, memoria acessada por nome.
 *
 * Uso dos registradores
 *   R0      valor de retorno de funcao (nunca e escolhido por get_reg)
 *   R1..R7  operandos, resultados e passagem de argumentos
 *
 * Estrategia (a dos slides, simplificada)
 *   - Descritor de registradores: quais nomes tem seu valor em cada registrador.
 *   - Descritor de enderecos: para cada nome, em que registrador esta e se a
 *     memoria esta atualizada.
 *   - Os dois valem so dentro de um bloco basico. No fim do bloco, cada valor
 *     ainda VIVO que so esta em registrador vai para a memoria (ST) e os
 *     descritores sao zerados.
 *   - A analise de vivacidade diz quais valores ainda serao usados. Um
 *     temporario que morre no bloco nunca vai para a memoria.
 *
 * Convencao de chamada (quem salva e o CHAMADOR)
 *   1. empilha (PUSH) as locais/temporarios que ainda vai usar;
 *   2. empilha os argumentos e os desempilha (POP) em R1, R2, ...;
 *   3. CALL f          -- o CALL empilha o endereco de retorno;
 *   4. desempilha o que salvou; o resultado esta em R0.
 * O POP dos argumentos e feito ANTES do CALL porque, no simulador, dentro da
 * funcao o topo da pilha e o endereco de retorno (um POP ali da erro).
 */

#define NREG 8
#define MAX_ARGS (NREG - 1)         /* R1..R7 */

/* ================= saida ================= */

static FILE *saida;

static void instr(const char *fmt, ...) {
    va_list ap;
    va_start(ap, fmt);
    fprintf(saida, "    ");
    vfprintf(saida, fmt, ap);
    fprintf(saida, "\n");
    va_end(ap);
}

/* ================= classificacao dos operandos ================= */

static int igual(const char *a, const char *b) { return strcmp(a, b) == 0; }

/* compara ignorando maiusculas/minusculas (rotulos do simulador sao assim) */
static int igual_sem_caixa(const char *a, const char *b) {
    while (*a && *b && tolower((unsigned char)*a) == tolower((unsigned char)*b)) { a++; b++; }
    return *a == *b;
}

static int eh_inteiro(const char *s) { return isdigit((unsigned char)s[0]) && !strchr(s, '.'); }
static int eh_literal(const char *s) {
    return isdigit((unsigned char)s[0]) || s[0] == '"' || igual(s, "true") || igual(s, "false");
}
static int eh_nome(const char *s) { return s && !eh_literal(s); }

static int eh_relop(const char *op) {
    return igual(op, "<") || igual(op, ">") || igual(op, "<=") ||
           igual(op, ">=") || igual(op, "==") || igual(op, "!=");
}

static int eh_if(const char *op) { return strncmp(op, "ifFalse", 7) == 0; }

static const char *mnemonico(const char *op) {
    switch (op[0]) {
        case '+': return "ADD";
        case '-': return "SUB";
        case '*': return "MUL";
        default:  return "DIV";
    }
}

static int eh_aritmetica(const char *op) {
    return op[1] == '\0' && strchr("+-*/", op[0]) != NULL;
}

/* simbolo que o nome representa dentro da funcao (NULL = temporario) */
static const Simbolo *simbolo_de(const char *nome, const char *funcao) {
    const Simbolo *global = NULL;
    for (int i = 0; i < ts_total(); i++) {
        const Simbolo *s = ts_registrado(i);
        if (s->cat == CAT_FUNCAO || !igual(s->nome, nome)) continue;
        if (s->cat == CAT_VAR_GLOBAL) global = s;
        else if (funcao && igual(s->escopo, funcao)) return s;
    }
    return global;
}

/* ================= nomes na memoria ================= */

/* nomes que o simulador confundiria com registrador, instrucao ou temporario */
static int nome_reservado(const char *n) {
    static const char *palavras[] = {
        "PC", "SP", "LD", "ST", "MOV", "ADD", "SUB", "MUL", "DIV", "MOD", "AND",
        "OR", "NOT", "SLT", "SEQ", "BR", "BLTZ", "BLEZ", "BGTZ", "BGEZ", "BEQZ",
        "BNEZ", "PUSH", "POP", "CALL", "RET", "HALT", "NOP", NULL };
    for (int i = 0; palavras[i]; i++) if (igual_sem_caixa(n, palavras[i])) return 1;
    if (strchr("rRt", n[0]) && n[1]) {              /* r1, R7, t12 */
        int i = 1;
        while (isdigit((unsigned char)n[i])) i++;
        return n[i] == '\0';
    }
    return 0;
}

/* Endereco de memoria de um nome:
 *   global / local de principal   o proprio nome      (resultado)
 *   local de outra funcao         funcao_nome         (calcularSoma_a)
 *   temporario                    o proprio nome      (t3)
 *   nome reservado                Var_nome            (Var_r1)
 * Nenhum identificador da linguagem mistura maiusculas, minusculas e '_',
 * entao os nomes criados aqui nao colidem com os do programa. */
static char *nome_na_memoria(const char *nome, const Simbolo *s) {
    const char *prefixo = "", *meio = "";
    if (s && s->cat != CAT_VAR_GLOBAL && !igual(s->escopo, "principal")) {
        prefixo = s->escopo;
        meio = "_";
    } else if (s && nome_reservado(nome)) {
        prefixo = "Var";
        meio = "_";
    }
    char *r = malloc(strlen(prefixo) + strlen(meio) + strlen(nome) + 1);
    sprintf(r, "%s%s%s", prefixo, meio, nome);
    return r;
}

/* ================= trecho em traducao =================
 * Um trecho e o conjunto das quadruplas de uma funcao, ou as inicializacoes
 * de globais (funcao == NULL). */

static const char *funcao;              /* funcao do trecho                     */
static int reentrante;                  /* pode ser chamada de novo? (recursao) */
static const Quadrupla **q;             /* quadruplas do trecho                 */
static int nq;

/* DESCRITOR DE ENDERECOS: um por nome usado no trecho */
typedef struct {
    const char *nome;
    char *mem;              /* nome na memoria                            */
    int eh_temp, eh_global;
    int reg;                /* registrador com o valor atual (-1 = nenhum)*/
    int mem_ok;             /* a memoria tem o valor atual?               */
} Nome;

static Nome *nomes;
static int nn;

/* DESCRITOR DE REGISTRADORES: nomes cujo valor atual esta em cada um */
static int *reg_nomes[NREG];
static int reg_n[NREG];

static int indice(const char *nome) {
    for (int k = 0; k < nn; k++) if (igual(nomes[k].nome, nome)) return k;
    return -1;
}

static void registrar_nome(const char *nome) {
    if (!eh_nome(nome) || indice(nome) >= 0) return;
    const Simbolo *s = simbolo_de(nome, funcao);
    Nome n = { nome, nome_na_memoria(nome, s), s == NULL,
               s && s->cat == CAT_VAR_GLOBAL, -1, 1 };
    nomes = realloc(nomes, (nn + 1) * sizeof(Nome));
    nomes[nn++] = n;
}

/* quais campos da quadrupla sao lidos / escrito */
static int usa_arg1(const Quadrupla *x) {
    return x->arg1 && !igual(x->op, "call");
}
static int usa_arg2(const Quadrupla *x) {
    return x->arg2 && !igual(x->op, "call");
}
static int define_result(const Quadrupla *x) {
    return x->result && !igual(x->op, "func") && !igual(x->op, "label") &&
           !igual(x->op, "goto") && !eh_if(x->op);
}

/* ================= analise de vivacidade =================
 * vivo_entra[i] = (vivo_sai[i] - definidos em i) U usados em i
 * vivo_sai[i]   = uniao dos vivo_entra dos sucessores de i
 * Percorre de tras para frente ate nada mudar (por causa dos lacos). */

static char *entra, *sai;               /* matrizes nq x nn */
static char *vivo_fim;                  /* vivos quando o trecho termina */

#define ENTRA(i) (entra + (size_t)(i) * nn)
#define SAI(i)   (sai   + (size_t)(i) * nn)

static int posicao_rotulo(const char *rotulo) {
    for (int i = 0; i < nq; i++)
        if (igual(q[i]->op, "label") && igual(q[i]->result, rotulo)) return i;
    return nq;
}

static int unir(char *dst, const char *src) {
    int mudou = 0;
    for (int k = 0; k < nn; k++)
        if (src[k] && !dst[k]) { dst[k] = 1; mudou = 1; }
    return mudou;
}

static void analisar_vivacidade(void) {
    entra = calloc((size_t)nq * nn + 1, 1);
    sai = calloc((size_t)nq * nn + 1, 1);
    vivo_fim = calloc(nn + 1, 1);
    /* no fim: as globais sempre valem; em principal (e nas inicializacoes) as
     * locais tambem, para o resultado aparecer na memoria do simulador */
    for (int k = 0; k < nn; k++)
        vivo_fim[k] = nomes[k].eh_global || (!reentrante && !nomes[k].eh_temp);

    int mudou = 1;
    while (mudou) {
        mudou = 0;
        for (int i = nq - 1; i >= 0; i--) {
            const Quadrupla *x = q[i];
            /* sucessores */
            if (igual(x->op, "return")) {
                mudou |= unir(SAI(i), vivo_fim);
            } else {
                int d = (igual(x->op, "goto") || eh_if(x->op)) ? posicao_rotulo(x->result) : -1;
                if (d >= 0) mudou |= unir(SAI(i), ENTRA(d));
                if (!igual(x->op, "goto"))
                    mudou |= unir(SAI(i), i + 1 < nq ? ENTRA(i + 1) : vivo_fim);
            }
            /* equacao de vivo_entra */
            int def = define_result(x) ? indice(x->result) : -1;
            char *e = ENTRA(i), *s = SAI(i);
            for (int k = 0; k < nn; k++)
                if (s[k] && k != def && !e[k]) { e[k] = 1; mudou = 1; }
            int u1 = usa_arg1(x) && eh_nome(x->arg1) ? indice(x->arg1) : -1;
            int u2 = usa_arg2(x) && eh_nome(x->arg2) ? indice(x->arg2) : -1;
            if (u1 >= 0 && !e[u1]) { e[u1] = 1; mudou = 1; }
            if (u2 >= 0 && !e[u2]) { e[u2] = 1; mudou = 1; }
            /* a funcao chamada pode ler qualquer global */
            if (igual(x->op, "call"))
                for (int k = 0; k < nn; k++)
                    if (nomes[k].eh_global && !e[k]) { e[k] = 1; mudou = 1; }
        }
    }
}

/* ================= operacoes sobre os descritores ================= */

static void tirar_do_registrador(int k) {
    int r = nomes[k].reg;
    if (r < 0) return;
    for (int j = 0; j < reg_n[r]; j++)
        if (reg_nomes[r][j] == k) { reg_nomes[r][j] = reg_nomes[r][--reg_n[r]]; break; }
    nomes[k].reg = -1;
}

/* o valor atual de k passa a estar (so) no registrador r */
static void associar(int k, int r, int mem_ok) {
    tirar_do_registrador(k);
    reg_nomes[r][reg_n[r]++] = k;
    nomes[k].reg = r;
    nomes[k].mem_ok = mem_ok;
}

static void esvaziar(int r) {
    while (reg_n[r] > 0) tirar_do_registrador(reg_nomes[r][0]);
}

static void limpar_descritores(void) {
    for (int r = 0; r < NREG; r++) esvaziar(r);
    for (int k = 0; k < nn; k++) nomes[k].mem_ok = 1;
}

static void guardar(int k) {
    instr("ST %s, R%d", nomes[k].mem, nomes[k].reg);
    nomes[k].mem_ok = 1;
}

/* fim de bloco basico: guarda os valores vivos que so estao em registrador */
static void descarregar(const char *vivos) {
    for (int k = 0; k < nn; k++)
        if (nomes[k].reg >= 0 && !nomes[k].mem_ok && vivos[k]) guardar(k);
}

/* ================= getReg ================= */

/* quantos ST custa reutilizar r */
static int custo(int r, const char *vivos) {
    int c = 0;
    for (int j = 0; j < reg_n[r]; j++) {
        int k = reg_nomes[r][j];
        if (vivos[k] && !nomes[k].mem_ok) c++;
    }
    return c;
}

/* Escolhe um registrador de R1..R7 (menos p1 e p2, que estao em uso):
 *   1. um vazio;  2. o que exige menos ST.
 * Antes de reutilizar, faz o SPILL de cada valor vivo que so esta nele. */
static int get_reg(const char *vivos, int p1, int p2) {
    int melhor = -1;
    for (int r = 1; r < NREG; r++) {
        if (r == p1 || r == p2) continue;
        if (reg_n[r] == 0) return r;
        if (melhor < 0 || custo(r, vivos) < custo(melhor, vivos)) melhor = r;
    }
    for (int j = 0; j < reg_n[melhor]; j++) {
        int k = reg_nomes[melhor][j];
        if (vivos[k] && !nomes[k].mem_ok) guardar(k);       /* spill */
    }
    esvaziar(melhor);
    return melhor;
}

/* Registrador com o valor do operando; carrega (LD) se preciso. */
static int carregar(const char *op, const char *vivos, int proibido) {
    if (eh_literal(op)) {
        int r = get_reg(vivos, proibido, -1);
        instr("LD R%d, #%s", r, op);
        return r;
    }
    int k = indice(op);
    if (nomes[k].reg >= 0) return nomes[k].reg;             /* ja esta: sem LD */
    int r = get_reg(vivos, proibido, -1);
    instr("LD R%d, %s", r, nomes[k].mem);
    associar(k, r, 1);
    return r;
}

/* Todos os nomes em r morrem nesta instrucao (ou sao o proprio resultado)? */
static int pode_destruir(int r, int res, const char *vivos_depois) {
    if (r < 1) return 0;
    for (int j = 0; j < reg_n[r]; j++) {
        int k = reg_nomes[r][j];
        if (k != res && vivos_depois[k]) return 0;
    }
    return 1;
}

/* Registrador de destino: o do valor antigo do resultado, o de um operando
 * que morre aqui, ou outro escolhido por get_reg. */
static int get_reg_destino(int res, const char *vivos_depois, int ra, int rb) {
    int r;
    if (pode_destruir(ra, res, vivos_depois)) r = ra;
    else if (pode_destruir(rb, res, vivos_depois)) r = rb;
    else if (pode_destruir(nomes[res].reg, res, vivos_depois)) r = nomes[res].reg;
    else r = get_reg(vivos_depois, ra, rb);
    esvaziar(r);
    return r;
}

/* segundo operando: constante vai como imediato (#n) */
static int segundo_operando(char *txt, size_t tam, const char *op, const char *vivos, int ra) {
    if (eh_literal(op)) { snprintf(txt, tam, "#%s", op); return -1; }
    int r = carregar(op, vivos, ra);
    snprintf(txt, tam, "R%d", r);
    return r;
}

/* ================= traducao de cada quadrupla ================= */

/* t = a op b */
static void gerar_aritmetica(int i) {
    char b[64];
    int res = indice(q[i]->result);
    int ra = carregar(q[i]->arg1, ENTRA(i), -1);
    int rb = segundo_operando(b, sizeof b, q[i]->arg2, ENTRA(i), ra);
    int rd = get_reg_destino(res, SAI(i), ra, rb);
    instr("%s R%d, R%d, %s", mnemonico(q[i]->op), rd, ra, b);
    associar(res, rd, 0);
}

/* t = - a   vira   t = a * -1 */
static void gerar_menos(int i) {
    int res = indice(q[i]->result);
    int ra = carregar(q[i]->arg1, ENTRA(i), -1);
    int rd = get_reg_destino(res, SAI(i), ra, -1);
    instr("MUL R%d, R%d, #-1", rd, ra);
    associar(res, rd, 0);
}

/* x = y: x passa a dividir o registrador de y, sem instrucao de copia */
static void gerar_copia(int i) {
    int res = indice(q[i]->result);
    if (eh_literal(q[i]->arg1)) {
        int rd = get_reg_destino(res, SAI(i), -1, -1);
        instr("LD R%d, #%s", rd, q[i]->arg1);
        associar(res, rd, 0);
        return;
    }
    int y = indice(q[i]->arg1);
    if (y == res) return;                       /* x = x */
    associar(res, carregar(q[i]->arg1, ENTRA(i), -1), 0);
}

/* ifFalse a op b goto L: desvia quando a condicao e FALSA.
 * Com d = a - b, usa o desvio da condicao contraria:
 *   <  -> BGEZ    <= -> BGTZ    == -> BNEZ
 *   >  -> BLEZ    >= -> BLTZ    != -> BEQZ */
static void gerar_desvio_condicional(int i) {
    const char *op = q[i]->op + 7, *desvio;
    char b[64];
    if (igual(op, "<"))       desvio = "BGEZ";
    else if (igual(op, ">"))  desvio = "BLEZ";
    else if (igual(op, "<=")) desvio = "BGTZ";
    else if (igual(op, ">=")) desvio = "BLTZ";
    else if (igual(op, "==")) desvio = "BNEZ";
    else                      desvio = "BEQZ";

    int ra = carregar(q[i]->arg1, ENTRA(i), -1);
    segundo_operando(b, sizeof b, q[i]->arg2, ENTRA(i), ra);
    descarregar(SAI(i));                        /* os ST vem antes do desvio */
    int rd = get_reg(SAI(i), ra, -1);           /* ja salvos: nao gera ST */
    instr("SUB R%d, R%d, %s", rd, ra, b);
    instr("%s R%d, %s", desvio, rd, q[i]->result);
    limpar_descritores();
}

/* param a1 ... param an, t = call f, n   (os param estao logo antes do call) */
static void gerar_chamada(int i) {
    int n = atoi(q[i]->arg2);
    int prim = i - n;                           /* primeiro param */
    const char *vivos = ENTRA(prim);
    int res = indice(q[i]->result);
    int *salvos = malloc((nn + 1) * sizeof(int)), ns = 0;

    /* a funcao pode ler/alterar as globais: elas vao para a memoria */
    for (int k = 0; k < nn; k++)
        if (nomes[k].eh_global && nomes[k].reg >= 0 && !nomes[k].mem_ok) guardar(k);

    /* 1. preserva o que ainda sera usado depois da chamada */
    if (reentrante) {
        /* na recursao a memoria das locais e reaproveitada: usa a pilha */
        for (int k = 0; k < nn; k++)
            if (SAI(i)[k] && !nomes[k].eh_global && k != res) salvos[ns++] = k;
        for (int j = 0; j < ns; j++)
            instr("PUSH R%d", carregar(nomes[salvos[j]].nome, vivos, -1));
    } else {
        descarregar(SAI(i));                    /* principal nao e recursiva */
    }

    /* 2. argumentos: todos na pilha e depois em R1..Rn */
    for (int j = 0; j < n; j++)
        instr("PUSH R%d", carregar(q[prim + j]->arg1, vivos, -1));
    for (int j = n; j >= 1; j--) instr("POP R%d", j);

    /* 3. chamada: depois dela nenhum registrador (so R0) e confiavel */
    instr("CALL %s", q[i]->arg1);
    limpar_descritores();
    if (SAI(i)[res]) associar(res, 0, 0);       /* resultado em R0 */

    /* 4. recupera, na ordem inversa */
    for (int j = ns - 1; j >= 0; j--) {
        int r = get_reg(SAI(i), -1, -1);
        instr("POP R%d", r);
        associar(salvos[j], r, 0);
    }
    free(salvos);
}

/* fim de funcao: RET; principal termina com HALT */
static void gerar_saida(void) { instr(reentrante ? "RET" : "HALT"); }

static void gerar_return(int i) {
    if (eh_literal(q[i]->arg1)) {
        descarregar(SAI(i));
        instr("LD R0, #%s", q[i]->arg1);
    } else {
        int r = carregar(q[i]->arg1, ENTRA(i), -1);
        descarregar(SAI(i));
        if (r != 0) instr("MOV R0, R%d", r);
    }
    gerar_saida();
    limpar_descritores();
}

/* parametros chegam em R1, R2, ... */
static void gerar_entrada(void) {
    int r = 1;
    fprintf(saida, "%s:\n", funcao);
    for (int i = 0; i < ts_total(); i++) {
        const Simbolo *s = ts_registrado(i);
        if (s->cat == CAT_PARAMETRO && igual(s->escopo, funcao))
            associar(indice(s->nome), r++, 0);
    }
}

static void gerar_trecho(const char *nome_funcao) {
    /* quadruplas do trecho */
    funcao = nome_funcao;
    reentrante = funcao && !igual(funcao, "principal");
    nq = nn = 0;
    nomes = NULL;
    q = malloc((ci_total() + 1) * sizeof *q);
    for (int i = 0; i < ci_total(); i++) {
        const Quadrupla *x = ci_quadrupla(i);
        if (funcao ? (x->funcao && igual(x->funcao, funcao)) : !x->funcao) q[nq++] = x;
    }

    /* nomes usados */
    for (int i = 0; i < ts_total(); i++) {
        const Simbolo *s = ts_registrado(i);
        if (funcao && s->cat == CAT_PARAMETRO && igual(s->escopo, funcao)) registrar_nome(s->nome);
    }
    for (int i = 0; i < nq; i++) {
        if (usa_arg1(q[i])) registrar_nome(q[i]->arg1);
        if (usa_arg2(q[i])) registrar_nome(q[i]->arg2);
        if (define_result(q[i])) registrar_nome(q[i]->result);
    }
    for (int r = 0; r < NREG; r++) {
        reg_nomes[r] = malloc((nn + 1) * sizeof(int));
        reg_n[r] = 0;
    }
    analisar_vivacidade();

    int alcancavel = 1;     /* depois de BR/RET/HALT, ate o proximo rotulo, nada executa */
    for (int i = 0; i < nq; i++) {
        const char *op = q[i]->op;
        if (igual(op, "label")) {               /* lider: comeca outro bloco */
            if (alcancavel) descarregar(ENTRA(i));
            limpar_descritores();
            fprintf(saida, "%s:\n", q[i]->result);
            alcancavel = 1;
            continue;
        }
        if (!alcancavel) continue;
        if (!igual(op, "func")) { fprintf(saida, "; "); ci_imprimir_instrucao(saida, q[i]); }

        if (igual(op, "func"))        gerar_entrada();
        else if (eh_aritmetica(op))   gerar_aritmetica(i);
        else if (igual(op, "minus"))  gerar_menos(i);
        else if (igual(op, "="))      gerar_copia(i);
        else if (igual(op, "param"))  { /* tratado no call */ }
        else if (igual(op, "call"))   gerar_chamada(i);
        else if (igual(op, "return")) { gerar_return(i); alcancavel = 0; }
        else if (igual(op, "goto")) {
            descarregar(SAI(i));
            instr("BR %s", q[i]->result);
            limpar_descritores();
            alcancavel = 0;
        }
        else if (igual(op, "ifFalse")) {        /* so true/false literal */
            descarregar(SAI(i));
            if (igual(q[i]->arg1, "false")) instr("BR %s", q[i]->result);
            limpar_descritores();
        }
        else gerar_desvio_condicional(i);
    }
    if (alcancavel) {
        descarregar(vivo_fim);
        if (funcao) gerar_saida();
    }

    for (int r = 0; r < NREG; r++) free(reg_nomes[r]);
    for (int k = 0; k < nn; k++) free(nomes[k].mem);
    free(nomes); free(q); free(entra); free(sai); free(vivo_fim);
}

void alvo_gerar(FILE *f) {
    saida = f;
    /* a execucao comeca na primeira linha: globais, principal e so depois as
     * outras funcoes, que ficam apos o HALT */
    gerar_trecho(NULL);
    gerar_trecho("principal");
    for (int i = 0; i < ci_total(); i++) {
        const Quadrupla *x = ci_quadrupla(i);
        if (igual(x->op, "func") && !igual(x->result, "principal")) {
            fprintf(saida, "\n");
            gerar_trecho(x->result);
        }
    }
}

/* ================= o que o codigo-alvo nao suporta ================= */

static char motivo[256];

static const char *operando_invalido(const char *s) {
    if (!s || !eh_literal(s)) return NULL;
    if (s[0] == '"') return "string";
    if (igual(s, "true") || igual(s, "false")) return "bool";
    return eh_inteiro(s) ? NULL : "float";
}

const char *alvo_motivo_nao_suportado(void) {
    int tem_principal = 0;
    for (int i = 0; i < ts_total(); i++) {
        const Simbolo *s = ts_registrado(i);
        if (s->cat == CAT_FUNCAO && igual(s->nome, "principal")) { tem_principal = 1; }
        if (s->tipo != T_INT && s->tipo != T_VOID) {
            snprintf(motivo, sizeof motivo, "tipo %s nao suportado no codigo-alvo ('%.60s', linha %d)",
                     nome_tipo(s->tipo), s->nome, s->linha);
            return motivo;
        }
        if (s->cat == CAT_FUNCAO && s->nparams > MAX_ARGS) {
            snprintf(motivo, sizeof motivo, "funcao '%.60s' tem mais de %d parametros", s->nome, MAX_ARGS);
            return motivo;
        }
        for (int j = 0; s->cat == CAT_FUNCAO && j < i; j++) {
            const Simbolo *o = ts_registrado(j);
            if (o->cat == CAT_FUNCAO && igual_sem_caixa(o->nome, s->nome)) {
                snprintf(motivo, sizeof motivo, "'%.60s' e '%.60s' seriam o mesmo rotulo no simulador",
                         o->nome, s->nome);
                return motivo;
            }
        }
    }
    if (!tem_principal) return "o programa nao tem a funcao principal";

    for (int i = 0; i < ci_total(); i++) {
        const Quadrupla *x = ci_quadrupla(i);
        if (eh_relop(x->op)) return "comparacao usada como valor (bool) nao suportada no codigo-alvo";
        if (igual(x->op, "ifFalse") && eh_nome(x->arg1)) return "variavel bool em condicao nao suportada no codigo-alvo";
        if (igual(x->op, "ifFalse")) continue;             /* if (true) / while (false) */
        const char *t = operando_invalido(usa_arg1(x) ? x->arg1 : NULL);
        if (!t) t = operando_invalido(usa_arg2(x) ? x->arg2 : NULL);
        if (t) {
            snprintf(motivo, sizeof motivo, "tipo %s nao suportado no codigo-alvo", t);
            return motivo;
        }
        const char *ops[2] = { usa_arg1(x) ? x->arg1 : NULL, usa_arg2(x) ? x->arg2 : NULL };
        for (int j = 0; j < 2; j++) {
            if (!ops[j] || !eh_literal(ops[j])) continue;
            errno = 0;
            long long v = strtoll(ops[j], NULL, 10);
            if (errno || v > 2147483647LL) {
                snprintf(motivo, sizeof motivo, "constante %.40s nao cabe em 32 bits", ops[j]);
                return motivo;
            }
        }
    }
    return NULL;
}
