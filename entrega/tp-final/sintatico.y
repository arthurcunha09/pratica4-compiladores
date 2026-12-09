/* Trabalho Pratico Final - Compiladores I (UFOP)
 * Vinicius Niquini e Arthur Cunha
 *
 * Compilador completo em dois arquivos: lexico.l (Flex) e este (Bison), com
 *   1. gramatica e acoes semanticas
 *   2. programa principal
 *   3. analise semantica e traducao dirigida pela sintaxe
 *   4. tabela de simbolos
 *   5. codigo intermediario (quadruplas)
 *   6. codigo-alvo (Assembly da maquina hipotetica)
 *
 *   bison -d sintatico.y
 *   flex lexico.l
 *   gcc sintatico.tab.c lex.yy.c -o compilador
 *   ./compilador programa.txt [saida.tac]
 */

%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdarg.h>
#include <ctype.h>
#include <errno.h>

extern int yylex();
extern int yylineno;
extern char *yytext;
extern FILE *yyin;

int num_erros = 0;           /* total de erros */
void yyerror(const char *s);
%}

/* tipos usados no %union (vao para o sintatico.tab.h) */
%code requires {
/* tipos da linguagem; T_VOID so e usado por principal() sem tipo e T_ERRO
 * marca a expressao que ja deu erro, para nao repetir mensagens em cascata */
typedef enum {
    T_INT,
    T_FLOAT,
    T_BOOL,
    T_STRING,
    T_VOID,
    T_ERRO
} Tipo;

/* valor de uma expressao */
typedef struct {
    Tipo tipo;
    char *end;              /* variavel, constante ou temporario */
    char *relop;            /* se for comparacao: end = rel_a relop rel_b */
    char *rel_a, *rel_b;
    int temps_antes;        /* contador de temporarios antes da comparacao */
} Expr;

/* argumentos de uma chamada */
typedef struct {
    Expr **v;
    int n, cap;
} ListaArgs;
}

/* declaracoes das secoes 3 a 6 (definidas depois da gramatica) */
%code {
/* ----- tipos ----- */
const char *nome_tipo(Tipo t);
int eh_numerico(Tipo t);

/* ----- tabela de simbolos ----- */
typedef enum {
    CAT_VAR_GLOBAL,
    CAT_VAR_LOCAL,
    CAT_PARAMETRO,
    CAT_FUNCAO
} Categoria;

typedef struct Simbolo {
    char *nome;          /* nome no programa fonte                          */
    Categoria cat;
    Tipo tipo;           /* tipo da variavel ou tipo de retorno da funcao   */
    int nparams;         /* so para funcoes                                 */
    Tipo *params;        /* tipos dos parametros, na ordem                  */
    char *escopo;        /* "global" ou nome da funcao                      */
    int nivel;           /* 0 = global, 1 = funcao, 2+ = blocos internos    */
    int linha;
    struct Simbolo *prox;   /* proximo simbolo do mesmo escopo */
} Simbolo;

/* Pilha de escopos: o escopo 0 (global) e aberto em ts_iniciar(). */
void ts_iniciar(void);
void ts_abrir_escopo(void);
void ts_fechar_escopo(void);
int  ts_nivel(void);

/* Procura so no escopo do topo (para detectar duplicatas). */
Simbolo *ts_buscar_no_escopo_atual(const char *nome);
/* Procura do topo ate o global (regra de visibilidade). */
Simbolo *ts_buscar(const char *nome);
/* Procura so no escopo global (funcoes). */
Simbolo *ts_buscar_global(const char *nome);

/* Insere no escopo do topo (ou no global, para funcoes). */
Simbolo *ts_inserir(const char *nome, Categoria cat, Tipo tipo,
                    const char *escopo, int linha);
Simbolo *ts_inserir_global(const char *nome, Categoria cat, Tipo tipo, int linha);

/* Percorre todos os simbolos ja declarados, na ordem de declaracao. */
int ts_total(void);
const Simbolo *ts_registrado(int i);

/* Lista todos os simbolos ja declarados (inclusive de escopos fechados). */
void ts_imprimir(void);

/* ----- codigo intermediario ----- */
/* Instrucao de tres enderecos. Campos nao usados ficam NULL (impresso "-").
 * A convencao de cada op esta documentada na secao 5. */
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

/* desfaz a ultima quadrupla e volta o contador de temporarios */
int  ci_contador_temp(void);
void ci_desfazer_ultima(int contador_temp);

/* leitura da lista, para o gerador de codigo-alvo */
int ci_total(void);
const Quadrupla *ci_quadrupla(int i);

void ci_imprimir_instrucao(FILE *f, const Quadrupla *q);
void ci_imprimir_texto(FILE *f);
void ci_imprimir_quadruplas(FILE *f);

/* ----- codigo-alvo ----- */
/* Devolve NULL se o programa pode ser traduzido; senao, o motivo. */
const char *alvo_motivo_nao_suportado(void);

/* Escreve o Assembly do programa inteiro em f. */
void alvo_gerar(FILE *f);

/* ----- analise semantica ----- */
void erro_semantico(const char *fmt, ...);

/* expressoes */
Expr *expr_literal(Tipo t, const char *texto);
Expr *expr_variavel(const char *nome);
Expr *expr_aritmetica(const char *op, Expr *a, Expr *b);
Expr *expr_relacional(const char *op, Expr *a, Expr *b);
Expr *expr_igualdade(const char *op, Expr *a, Expr *b);
Expr *expr_menos_unario(Expr *a);

/* chamadas de funcao */
ListaArgs *args_novo(void);
ListaArgs *args_anexar(ListaArgs *l, Expr *e);
Expr      *expr_chamada(const char *nome, ListaArgs *args);

/* declaracoes e comandos */
void declarar_variavel(Tipo t, const char *nome, Expr *init);
void atribuir(const char *nome, Expr *e);
void iniciar_funcao(Tipo t, const char *nome);
void declarar_parametro(Tipo t, const char *nome);
void registrar_funcao(void);
void finalizar_funcao(void);
void cmd_return(Expr *e);
void desvio_se_falso(Expr *cond, const char *rotulo, const char *comando);
}

/* mensagens de erro detalhadas */
%define parse.error verbose

/* atributos dos simbolos da gramatica */
%union {
    char      *str;     /* lexema ou rotulo */
    Tipo       tipo;
    Expr      *expr;
    ListaArgs *args;
}

/* tokens */
%token BOOL INT FLOAT STRING VERDADEIRO FALSO
%token IF ELSE WHILE RETURN PRINCIPAL
%token <str> ID_FUNCAO ID_GLOBAL ID_LOCAL NUMERO NUMERO_REAL TEXTO
%token MENOR_IGUAL MAIOR_IGUAL IGUAL DIFERENTE MENOR MAIOR
%token ATRIBUICAO MAIS MENOS VEZES DIVIDIDO
%token ABRE_PARENTESES FECHA_PARENTESES ABRE_CHAVE FECHA_CHAVE PONTO_VIRGULA VIRGULA

%type <tipo>    tipo
%type <expr>    expressao chamada_funcao
%type <args>    argumentos lista_argumentos
%type <str>     inicio_if

/* precedencia (mais abaixo = maior) */
%left IGUAL DIFERENTE
%left MENOR MAIOR MENOR_IGUAL MAIOR_IGUAL
%left MAIS MENOS
%left VEZES DIVIDIDO
%precedence MENOS_UNARIO

%start programa

%%

/* ========== 1. GRAMATICA E ACOES SEMANTICAS ========== */

programa:
    lista_declaracoes
    ;

lista_declaracoes:
    lista_declaracoes declaracao
    | declaracao
    ;

/* globais e funcoes */
declaracao:
    declaracao_global
    | declaracao_funcao
    | funcao_principal
    ;

declaracao_global:
    tipo ID_GLOBAL PONTO_VIRGULA                        { declarar_variavel($1, $2, NULL); }
    | tipo ID_GLOBAL ATRIBUICAO expressao PONTO_VIRGULA { declarar_variavel($1, $2, $4); }
    ;

tipo:
    INT      { $$ = T_INT; }
    | FLOAT  { $$ = T_FLOAT; }
    | BOOL   { $$ = T_BOOL; }
    | STRING { $$ = T_STRING; }
    ;

/* registra a funcao antes do corpo (permite recursao) */
declaracao_funcao:
    tipo ID_FUNCAO ABRE_PARENTESES      { iniciar_funcao($1, $2); }
    parametros FECHA_PARENTESES         { registrar_funcao(); }
    corpo_funcao                        { finalizar_funcao(); }
    ;

funcao_principal:
    PRINCIPAL ABRE_PARENTESES FECHA_PARENTESES
        { iniciar_funcao(T_VOID, "principal"); registrar_funcao(); }
    corpo_funcao
        { finalizar_funcao(); }
    | tipo PRINCIPAL ABRE_PARENTESES FECHA_PARENTESES
        { iniciar_funcao($1, "principal"); registrar_funcao(); }
    corpo_funcao
        { finalizar_funcao(); }
    ;

parametros:
    lista_parametros
    | %empty
    ;

lista_parametros:
    lista_parametros VIRGULA parametro
    | parametro
    ;

parametro:
    tipo ID_LOCAL           { declarar_parametro($1, $2); }
    ;

/* mesmo escopo dos parametros */
corpo_funcao:
    ABRE_CHAVE comandos FECHA_CHAVE
    ;

/* if/while abrem escopo novo */
bloco:
    ABRE_CHAVE              { ts_abrir_escopo(); }
    comandos FECHA_CHAVE    { ts_fechar_escopo(); }
    ;

comandos:
    lista_comandos
    | %empty
    ;

lista_comandos:
    lista_comandos comando
    | comando
    ;

comando:
    declaracao_local
    | atribuicao
    | comando_if
    | comando_while
    | comando_return
    | chamada_funcao PONTO_VIRGULA
    | error PONTO_VIRGULA               /* recuperacao de erro */
    ;

declaracao_local:
    tipo ID_LOCAL PONTO_VIRGULA                         { declarar_variavel($1, $2, NULL); }
    | tipo ID_LOCAL ATRIBUICAO expressao PONTO_VIRGULA  { declarar_variavel($1, $2, $4); }
    ;

atribuicao:
    ID_GLOBAL ATRIBUICAO expressao PONTO_VIRGULA    { atribuir($1, $3); }
    | ID_LOCAL ATRIBUICAO expressao PONTO_VIRGULA   { atribuir($1, $3); }
    ;

/* if:      ifFalse c goto L1, B, L1:
   if/else: ifFalse c goto L1, B1, goto L2, L1:, B2, L2: */
inicio_if:
    IF ABRE_PARENTESES expressao FECHA_PARENTESES
        { $$ = novo_rotulo(); desvio_se_falso($3, $$, "if"); }
    ;

comando_if:
    inicio_if bloco
        { emitir("label", NULL, NULL, $1); }
    | inicio_if bloco ELSE
        { $<str>$ = novo_rotulo(); emitir("goto", NULL, NULL, $<str>$);
          emitir("label", NULL, NULL, $1); }
      bloco
        { emitir("label", NULL, NULL, $<str>4); }
    ;

/* while: L1:, ifFalse c goto L2, B, goto L1, L2: */
comando_while:
    WHILE
        { $<str>$ = novo_rotulo(); emitir("label", NULL, NULL, $<str>$); }
    ABRE_PARENTESES expressao FECHA_PARENTESES
        { $<str>$ = novo_rotulo(); desvio_se_falso($4, $<str>$, "while"); }
    bloco
        { emitir("goto", NULL, NULL, $<str>2); emitir("label", NULL, NULL, $<str>6); }
    ;

comando_return:
    RETURN expressao PONTO_VIRGULA      { cmd_return($2); }
    ;

chamada_funcao:
    ID_FUNCAO ABRE_PARENTESES argumentos FECHA_PARENTESES   { $$ = expr_chamada($1, $3); }
    ;

argumentos:
    lista_argumentos    { $$ = $1; }
    | %empty            { $$ = args_novo(); }
    ;

lista_argumentos:
    lista_argumentos VIRGULA expressao  { $$ = args_anexar($1, $3); }
    | expressao                         { $$ = args_anexar(args_novo(), $1); }
    ;

expressao:
    expressao MAIS expressao            { $$ = expr_aritmetica("+", $1, $3); }
    | expressao MENOS expressao         { $$ = expr_aritmetica("-", $1, $3); }
    | expressao VEZES expressao         { $$ = expr_aritmetica("*", $1, $3); }
    | expressao DIVIDIDO expressao      { $$ = expr_aritmetica("/", $1, $3); }
    | expressao MENOR expressao         { $$ = expr_relacional("<", $1, $3); }
    | expressao MAIOR expressao         { $$ = expr_relacional(">", $1, $3); }
    | expressao MENOR_IGUAL expressao   { $$ = expr_relacional("<=", $1, $3); }
    | expressao MAIOR_IGUAL expressao   { $$ = expr_relacional(">=", $1, $3); }
    | expressao IGUAL expressao         { $$ = expr_igualdade("==", $1, $3); }
    | expressao DIFERENTE expressao     { $$ = expr_igualdade("!=", $1, $3); }
    | MENOS expressao %prec MENOS_UNARIO { $$ = expr_menos_unario($2); }
    | ABRE_PARENTESES expressao FECHA_PARENTESES { $$ = $2; }
    | chamada_funcao                    { $$ = $1; }
    | ID_GLOBAL                         { $$ = expr_variavel($1); }
    | ID_LOCAL                          { $$ = expr_variavel($1); }
    | NUMERO                            { $$ = expr_literal(T_INT, $1); }
    | NUMERO_REAL                       { $$ = expr_literal(T_FLOAT, $1); }
    | TEXTO                             { $$ = expr_literal(T_STRING, $1); }
    | VERDADEIRO                        { $$ = expr_literal(T_BOOL, "true"); }
    | FALSO                             { $$ = expr_literal(T_BOOL, "false"); }
    ;

%%

/* ========== 2. PROGRAMA PRINCIPAL ========== */

void yyerror(const char *s) {
    printf("ERRO SINTATICO na linha %d: %s (perto de '%s')\n", yylineno, s, yytext);
    num_erros++;
}

/* troca a extensao do nome do arquivo (so depois da ultima barra) */
static char *trocar_extensao(const char *arquivo, const char *ext) {
    size_t fim = strlen(arquivo);
    for (size_t i = fim; i > 0 && arquivo[i-1] != '/' && arquivo[i-1] != '\\'; i--)
        if (arquivo[i-1] == '.') { fim = i - 1; break; }
    char *r = malloc(fim + strlen(ext) + 1);
    memcpy(r, arquivo, fim);
    strcpy(r + fim, ext);
    return r;
}

/* uso: ./compilador programa.txt [saida.tac] */
int main(int argc, char *argv[]) {
    if (argc > 1) {
        yyin = fopen(argv[1], "r");
        if (!yyin) { perror(argv[1]); return 1; }
    }

    ts_iniciar();
    int resultado = yyparse();

    if (resultado != 0 || num_erros > 0) {
        printf("Programa com %d erro(s). Codigo intermediario nao gerado.\n", num_erros);
        return 1;
    }

    printf("Analise lexica concluida.\n");
    printf("Analise sintatica concluida.\n");
    printf("Analise semantica concluida.\n");

    printf("\n===== Tabela de simbolos =====\n");
    ts_imprimir();

    printf("\n===== Codigo intermediario (tres enderecos) =====\n");
    ci_imprimir_texto(stdout);

    printf("\n===== Quadruplas =====\n");
    ci_imprimir_quadruplas(stdout);

    /* arquivos de saida: <programa>.tac e <programa>.asm (ou ao lado de argv[2]) */
    if (argc < 2) return 0;
    const char *tac = argc > 2 ? argv[2] : trocar_extensao(argv[1], ".tac");
    const char *alvo = trocar_extensao(tac, ".asm");
    if (strcmp(tac, argv[1]) == 0 || strcmp(alvo, argv[1]) == 0 || strcmp(alvo, tac) == 0) {
        fprintf(stderr, "o arquivo de saida sobrescreveria outro arquivo\n");
        return 1;
    }

    FILE *f = fopen(tac, "w");
    if (!f) { perror(tac); return 1; }
    ci_imprimir_texto(f);
    fclose(f);

    const char *motivo = alvo_motivo_nao_suportado();
    if (motivo) {
        printf("\nCodigo intermediario salvo em %s\n", tac);
        printf("AVISO: codigo-alvo nao gerado: %s.\n", motivo);
        return 0;
    }

    f = fopen(alvo, "w");
    if (!f) { perror(alvo); return 1; }
    alvo_gerar(f);
    fclose(f);

    printf("\n===== Codigo-alvo (Assembly) =====\n");
    f = fopen(alvo, "r");
    if (!f) { perror(alvo); return 1; }
    for (int c; (c = fgetc(f)) != EOF; ) putchar(c);
    fclose(f);

    printf("\nCodigo intermediario salvo em %s\n", tac);
    printf("Codigo-alvo salvo em %s\n", alvo);
    return 0;
}

/* ========== 3. ANALISE SEMANTICA E TRADUCAO ========== */

void erro_semantico(const char *fmt, ...) {
    va_list ap;
    va_start(ap, fmt);
    printf("ERRO SEMANTICO na linha %d: ", yylineno);
    vprintf(fmt, ap);
    printf("\n");
    va_end(ap);
    num_erros++;
}

static Expr *nova_expr(Tipo t, const char *end) {
    Expr *e = calloc(1, sizeof(Expr));
    e->tipo = t;
    e->end = end ? strdup(end) : strdup("?");
    return e;
}

static Expr *expr_erro(void) { return nova_expr(T_ERRO, "?"); }

/* converte int -> float quando preciso */
static char *converter(Expr *e, Tipo destino) {
    char *v = e->end;
    if (destino == T_FLOAT && e->tipo == T_INT) {
        char *t = novo_temp();
        emitir("itof", v, NULL, t);
        return t;
    }
    return v;
}

/* destino = origem e permitido? */
static int atribuivel(Tipo destino, Tipo origem) {
    if (destino == T_ERRO || origem == T_ERRO) return 1;   /* ja reportado */
    if (destino == origem) return 1;
    return destino == T_FLOAT && origem == T_INT;
}

/* expressoes */

Expr *expr_literal(Tipo t, const char *texto) { return nova_expr(t, texto); }

Expr *expr_variavel(const char *nome) {
    Simbolo *s = ts_buscar(nome);
    if (!s) {
        erro_semantico("variavel '%s' nao declarada", nome);
        return expr_erro();
    }
    return nova_expr(s->tipo, s->nome);
}

Expr *expr_aritmetica(const char *op, Expr *a, Expr *b) {
    if (a->tipo == T_ERRO || b->tipo == T_ERRO) return expr_erro();
    if (!eh_numerico(a->tipo) || !eh_numerico(b->tipo)) {
        erro_semantico("operador '%s' nao se aplica aos tipos %s e %s",
                       op, nome_tipo(a->tipo), nome_tipo(b->tipo));
        return expr_erro();
    }
    Tipo r = (a->tipo == T_FLOAT || b->tipo == T_FLOAT) ? T_FLOAT : T_INT;
    char *va = converter(a, r);
    char *vb = converter(b, r);
    char *t = novo_temp();
    emitir(op, va, vb, t);
    return nova_expr(r, t);
}

/* Gera t = a relop b na hora, para respeitar a ordem de avaliacao.
 * Se for a condicao de um if/while, desvio_se_falso troca essa
 * quadrupla por "ifFalse a relop b goto L". */
static Expr *comparacao(const char *op, Expr *a, Expr *b, Tipo comum) {
    char *va = converter(a, comum);
    char *vb = converter(b, comum);
    int antes = ci_contador_temp();
    char *t = novo_temp();
    emitir(op, va, vb, t);
    Expr *e = nova_expr(T_BOOL, t);
    e->relop = strdup(op);
    e->rel_a = va;
    e->rel_b = vb;
    e->temps_antes = antes;
    return e;
}

Expr *expr_relacional(const char *op, Expr *a, Expr *b) {
    if (a->tipo == T_ERRO || b->tipo == T_ERRO) return expr_erro();
    if (!eh_numerico(a->tipo) || !eh_numerico(b->tipo)) {
        erro_semantico("operador '%s' exige operandos numericos, mas recebeu %s e %s",
                       op, nome_tipo(a->tipo), nome_tipo(b->tipo));
        return expr_erro();
    }
    Tipo comum = (a->tipo == T_FLOAT || b->tipo == T_FLOAT) ? T_FLOAT : T_INT;
    return comparacao(op, a, b, comum);
}

Expr *expr_igualdade(const char *op, Expr *a, Expr *b) {
    if (a->tipo == T_ERRO || b->tipo == T_ERRO) return expr_erro();
    if (eh_numerico(a->tipo) && eh_numerico(b->tipo)) {
        Tipo comum = (a->tipo == T_FLOAT || b->tipo == T_FLOAT) ? T_FLOAT : T_INT;
        return comparacao(op, a, b, comum);
    }
    if (a->tipo != b->tipo) {
        erro_semantico("operador '%s' compara tipos incompativeis: %s e %s",
                       op, nome_tipo(a->tipo), nome_tipo(b->tipo));
        return expr_erro();
    }
    return comparacao(op, a, b, a->tipo);
}

Expr *expr_menos_unario(Expr *a) {
    if (a->tipo == T_ERRO) return expr_erro();
    if (!eh_numerico(a->tipo)) {
        erro_semantico("menos unario nao se aplica ao tipo %s", nome_tipo(a->tipo));
        return expr_erro();
    }
    char *t = novo_temp();
    emitir("minus", a->end, NULL, t);
    return nova_expr(a->tipo, t);
}

/* chamadas de funcao */

ListaArgs *args_novo(void) { return calloc(1, sizeof(ListaArgs)); }

ListaArgs *args_anexar(ListaArgs *l, Expr *e) {
    if (l->n == l->cap) {
        l->cap = l->cap ? 2 * l->cap : 4;
        l->v = realloc(l->v, l->cap * sizeof(Expr *));
    }
    l->v[l->n++] = e;
    return l;
}

/* verifica a chamada e gera param/call */
Expr *expr_chamada(const char *nome, ListaArgs *a) {
    Simbolo *f = ts_buscar_global(nome);
    if (!f || f->cat != CAT_FUNCAO) {
        erro_semantico("funcao '%s' nao declarada", nome);
        return expr_erro();
    }

    int ok = 1;
    if (a->n != f->nparams) {
        erro_semantico("funcao '%s' espera %d argumento(s), mas recebeu %d",
                       nome, f->nparams, a->n);
        ok = 0;
    } else {
        for (int i = 0; i < a->n; i++) {
            if (!atribuivel(f->params[i], a->v[i]->tipo)) {
                erro_semantico("argumento %d de '%s' e %s, mas o parametro e %s",
                               i + 1, nome, nome_tipo(a->v[i]->tipo), nome_tipo(f->params[i]));
                ok = 0;
            }
        }
    }
    if (!ok) return expr_erro();

    /* converte e gera os param */
    char **ends = malloc((a->n ? a->n : 1) * sizeof(char *));
    for (int i = 0; i < a->n; i++) ends[i] = converter(a->v[i], f->params[i]);
    for (int i = 0; i < a->n; i++) emitir("param", ends[i], NULL, NULL);
    free(ends);

    char n[16];
    snprintf(n, sizeof n, "%d", a->n);
    char *t = novo_temp();
    emitir("call", nome, n, t);
    return nova_expr(f->tipo, t);
}

/* declaracoes e atribuicoes */

/* funcao atual */
static char *func_nome = NULL;
static Tipo  func_tipo = T_VOID;
static Tipo  func_params[64];
static int   func_nparams = 0;

void declarar_variavel(Tipo t, const char *nome, Expr *init) {
    int global = (ts_nivel() == 0);
    Simbolo *dup = ts_buscar_no_escopo_atual(nome);
    if (dup) {
        erro_semantico("'%s' ja foi declarada neste escopo (linha %d)", nome, dup->linha);
        return;
    }
    /* nao pode esconder local/parametro visivel (como em Java) */
    Simbolo *externa = global ? NULL : ts_buscar(nome);
    if (externa && externa->nivel >= 1) {
        erro_semantico("'%s' ja foi declarada em um bloco externo de '%s' (linha %d)",
                       nome, func_nome, externa->linha);
        return;
    }
    Simbolo *s = ts_inserir(nome, global ? CAT_VAR_GLOBAL : CAT_VAR_LOCAL, t,
                            global ? "global" : func_nome, yylineno);
    if (!init) return;
    if (!atribuivel(t, init->tipo)) {
        erro_semantico("nao e possivel inicializar '%s' (%s) com valor do tipo %s",
                       nome, nome_tipo(t), nome_tipo(init->tipo));
        return;
    }
    if (init->tipo == T_ERRO) return;
    emitir("=", converter(init, t), NULL, s->nome);
}

void atribuir(const char *nome, Expr *e) {
    Simbolo *s = ts_buscar(nome);
    if (!s) {
        erro_semantico("variavel '%s' nao declarada", nome);
        return;
    }
    if (!atribuivel(s->tipo, e->tipo)) {
        erro_semantico("atribuicao incompativel: '%s' e %s, mas a expressao e %s",
                       nome, nome_tipo(s->tipo), nome_tipo(e->tipo));
        return;
    }
    if (e->tipo == T_ERRO) return;
    emitir("=", converter(e, s->tipo), NULL, s->nome);
}

/* funcoes */

void iniciar_funcao(Tipo t, const char *nome) {
    func_nome = strdup(nome);
    func_tipo = t;
    func_nparams = 0;
    ts_abrir_escopo();              /* parametros + corpo */
    ci_funcao_atual(func_nome);     /* so inicializacoes de globais ficam de fora */
    emitir("func", NULL, NULL, nome);
}

void declarar_parametro(Tipo t, const char *nome) {
    Simbolo *dup = ts_buscar_no_escopo_atual(nome);
    if (dup) {
        erro_semantico("parametro '%s' repetido em '%s'", nome, func_nome);
        return;
    }
    ts_inserir(nome, CAT_PARAMETRO, t, func_nome, yylineno);
    if (func_nparams < 64) func_params[func_nparams++] = t;
}

/* chamado antes do corpo (permite recursao) */
void registrar_funcao(void) {
    Simbolo *dup = ts_buscar_global(func_nome);
    if (dup) {
        erro_semantico("funcao '%s' ja foi declarada (linha %d)", func_nome, dup->linha);
        return;
    }
    Simbolo *f = ts_inserir_global(func_nome, CAT_FUNCAO, func_tipo, yylineno);
    f->nparams = func_nparams;
    f->params = malloc((func_nparams ? func_nparams : 1) * sizeof(Tipo));
    memcpy(f->params, func_params, func_nparams * sizeof(Tipo));
}

void finalizar_funcao(void) {
    ts_fechar_escopo();
    ci_funcao_atual(NULL);
}

void cmd_return(Expr *e) {
    if (func_tipo == T_VOID) {
        erro_semantico("'%s' nao tem tipo de retorno e nao pode retornar valor", func_nome);
        return;
    }
    if (!atribuivel(func_tipo, e->tipo)) {
        erro_semantico("'%s' deve retornar %s, mas a expressao e %s",
                       func_nome, nome_tipo(func_tipo), nome_tipo(e->tipo));
        return;
    }
    if (e->tipo == T_ERRO) return;
    emitir("return", converter(e, func_tipo), NULL, NULL);
}

/* ifFalse cond goto rotulo */
void desvio_se_falso(Expr *cond, const char *rotulo, const char *comando) {
    if (cond->tipo != T_BOOL && cond->tipo != T_ERRO)
        erro_semantico("condicao do %s deve ser bool, mas e %s", comando, nome_tipo(cond->tipo));
    /* a comparacao e sempre a ultima quadrupla da condicao */
    const Quadrupla *ult = ci_total() ? ci_quadrupla(ci_total() - 1) : NULL;
    if (cond->relop && ult && ult->result && strcmp(ult->result, cond->end) == 0) {
        char op[16];
        snprintf(op, sizeof op, "ifFalse%s", cond->relop);
        ci_desfazer_ultima(cond->temps_antes);
        emitir(op, cond->rel_a, cond->rel_b, rotulo);
    } else {
        emitir("ifFalse", cond->end, NULL, rotulo);
    }
}

/* ========== 4. TABELA DE SIMBOLOS ========== */

#define MAX_NIVEIS   64
#define MAX_SIMBOLOS 1024

/* Cada nivel da pilha guarda uma lista encadeada com os simbolos do escopo. */
static Simbolo *pilha[MAX_NIVEIS];
static int topo = -1;

/* Registro de todos os simbolos, para imprimir a tabela no final
 * (os escopos locais ja foram fechados quando o programa termina). */
static Simbolo *registro[MAX_SIMBOLOS];
static int nregistro = 0;

const char *nome_tipo(Tipo t) {
    switch (t) {
        case T_INT:    return "int";
        case T_FLOAT:  return "float";
        case T_BOOL:   return "bool";
        case T_STRING: return "string";
        case T_VOID:   return "void";
        default:       return "<erro>";
    }
}

int eh_numerico(Tipo t) { return t == T_INT || t == T_FLOAT; }

static const char *nome_categoria(Categoria c) {
    switch (c) {
        case CAT_VAR_GLOBAL: return "var global";
        case CAT_VAR_LOCAL:  return "var local";
        case CAT_PARAMETRO:  return "parametro";
        default:             return "funcao";
    }
}

void ts_iniciar(void) { topo = -1; ts_abrir_escopo(); }

void ts_abrir_escopo(void) {
    if (topo + 1 >= MAX_NIVEIS) { fprintf(stderr, "escopos aninhados demais\n"); exit(1); }
    pilha[++topo] = NULL;
}

void ts_fechar_escopo(void) {
    /* os simbolos continuam no registro; so saem da pilha de visibilidade */
    if (topo > 0) pilha[topo--] = NULL;
}

int ts_nivel(void) { return topo; }

static Simbolo *buscar_na_lista(Simbolo *s, const char *nome) {
    for (; s; s = s->prox)
        if (strcmp(s->nome, nome) == 0) return s;
    return NULL;
}

Simbolo *ts_buscar_no_escopo_atual(const char *nome) {
    return buscar_na_lista(pilha[topo], nome);
}

Simbolo *ts_buscar(const char *nome) {
    for (int n = topo; n >= 0; n--) {
        Simbolo *s = buscar_na_lista(pilha[n], nome);
        if (s) return s;
    }
    return NULL;
}

Simbolo *ts_buscar_global(const char *nome) {
    return buscar_na_lista(pilha[0], nome);
}

static Simbolo *novo_simbolo(const char *nome, Categoria cat, Tipo tipo,
                             const char *escopo, int nivel, int linha) {
    Simbolo *s = calloc(1, sizeof(Simbolo));
    s->nome = strdup(nome);
    s->cat = cat;
    s->tipo = tipo;
    s->escopo = strdup(escopo);
    s->nivel = nivel;
    s->linha = linha;
    if (nregistro >= MAX_SIMBOLOS) { fprintf(stderr, "simbolos demais\n"); exit(1); }
    registro[nregistro++] = s;
    return s;
}

Simbolo *ts_inserir(const char *nome, Categoria cat, Tipo tipo,
                    const char *escopo, int linha) {
    Simbolo *s = novo_simbolo(nome, cat, tipo, escopo, topo, linha);
    s->prox = pilha[topo];
    pilha[topo] = s;
    return s;
}

Simbolo *ts_inserir_global(const char *nome, Categoria cat, Tipo tipo, int linha) {
    Simbolo *s = novo_simbolo(nome, cat, tipo, "global", 0, linha);
    s->prox = pilha[0];
    pilha[0] = s;
    return s;
}

int ts_total(void) { return nregistro; }
const Simbolo *ts_registrado(int i) { return registro[i]; }

void ts_imprimir(void) {
    printf("%-16s %-11s %-7s %-18s %-5s %-6s %s\n",
           "Nome", "Categoria", "Tipo", "Escopo", "Nivel", "Linha", "Parametros");
    for (int i = 0; i < nregistro; i++) {
        Simbolo *s = registro[i];
        char params[256] = "-";
        if (s->cat == CAT_FUNCAO) {
            params[0] = '(';
            params[1] = '\0';
            for (int p = 0; p < s->nparams; p++) {
                if (p) strncat(params, ", ", sizeof params - strlen(params) - 1);
                strncat(params, nome_tipo(s->params[p]), sizeof params - strlen(params) - 1);
            }
            strncat(params, ")", sizeof params - strlen(params) - 1);
        }
        printf("%-16s %-11s %-7s %-18s %-5d %-6d %s\n",
               s->nome, nome_categoria(s->cat), nome_tipo(s->tipo), s->escopo,
               s->nivel, s->linha, params);
    }
}

/* ========== 5. CODIGO INTERMEDIARIO ========== */

/*
 * Convencao das quadruplas (op, arg1, arg2, result):
 *
 *   +  -  *  /             a      b      t       t = a op b
 *   <  >  <=  >=  ==  !=   a      b      t       t = a op b      (resultado bool)
 *   minus                  a      -      t       t = - a
 *   itof                   a      -      t       t = (float) a   (conversao implicita)
 *   =                      a      -      x       x = a
 *   func                   -      -      f       f:              (inicio da funcao f)
 *   label                  -      -      L       L:
 *   goto                   -      -      L       goto L
 *   ifFalse                c      -      L       ifFalse c goto L
 *   ifFalse<  ifFalse>  ...a      b      L       ifFalse a < b goto L
 *   param                  a      -      -       param a
 *   call                   f      n      t       t = call f, n
 *   return                 a      -      -       return a
 */

/* todas as instrucoes, na ordem em que foram geradas */
static Quadrupla *quads = NULL;
static int nquads = 0, cap = 0;

static int cont_temp = 0;
static int cont_rotulo = 0;
static const char *funcao_atual = NULL;

static char *dup(const char *s) { return s ? strdup(s) : NULL; }

void emitir(const char *op, const char *arg1, const char *arg2, const char *result) {
    if (nquads == cap) {
        cap = cap ? 2 * cap : 64;
        quads = realloc(quads, cap * sizeof(Quadrupla));
    }
    Quadrupla q = { dup(op), dup(arg1), dup(arg2), dup(result), dup(funcao_atual) };
    quads[nquads++] = q;
}

char *novo_temp(void) {
    char buf[16];
    /* 't1' tambem e um nome valido de variavel: pula os que estao em uso */
    do snprintf(buf, sizeof buf, "t%d", ++cont_temp); while (ts_buscar(buf));
    return strdup(buf);
}

char *novo_rotulo(void) {
    char buf[16];
    snprintf(buf, sizeof buf, "L%d", ++cont_rotulo);
    return strdup(buf);
}

void ci_funcao_atual(const char *nome) { funcao_atual = nome; }
int ci_contador_temp(void) { return cont_temp; }

void ci_desfazer_ultima(int contador_temp) {
    nquads--;
    cont_temp = contador_temp;
}

int ci_total(void) { return nquads; }
const Quadrupla *ci_quadrupla(int i) { return &quads[i]; }

static const char *c(const char *s) { return s ? s : "-"; }

static int eh_op_binario(const char *op) {
    static const char *ops[] = { "+", "-", "*", "/", "<", ">", "<=", ">=", "==", "!=", NULL };
    for (int i = 0; ops[i]; i++) if (strcmp(op, ops[i]) == 0) return 1;
    return 0;
}

void ci_imprimir_instrucao(FILE *f, const Quadrupla *q) {
    const char *op = q->op;
    if (strcmp(op, "func") == 0)           fprintf(f, "\n%s:\n", q->result);
    else if (strcmp(op, "label") == 0)     fprintf(f, "%s:\n", q->result);
    else if (eh_op_binario(op))            fprintf(f, "    %s = %s %s %s\n", q->result, q->arg1, op, q->arg2);
    else if (strcmp(op, "minus") == 0)     fprintf(f, "    %s = - %s\n", q->result, q->arg1);
    else if (strcmp(op, "itof") == 0)      fprintf(f, "    %s = (float) %s\n", q->result, q->arg1);
    else if (strcmp(op, "=") == 0)         fprintf(f, "    %s = %s\n", q->result, q->arg1);
    else if (strcmp(op, "goto") == 0)      fprintf(f, "    goto %s\n", q->result);
    else if (strcmp(op, "ifFalse") == 0)   fprintf(f, "    ifFalse %s goto %s\n", q->arg1, q->result);
    else if (strncmp(op, "ifFalse", 7) == 0)
        fprintf(f, "    ifFalse %s %s %s goto %s\n", q->arg1, op + 7, q->arg2, q->result);
    else if (strcmp(op, "param") == 0)     fprintf(f, "    param %s\n", q->arg1);
    else if (strcmp(op, "call") == 0)      fprintf(f, "    %s = call %s, %s\n", q->result, q->arg1, q->arg2);
    else if (strcmp(op, "return") == 0)    fprintf(f, "    return %s\n", q->arg1);
    else fprintf(f, "    %s %s %s %s\n", op, c(q->arg1), c(q->arg2), c(q->result));
}

void ci_imprimir_texto(FILE *f) {
    for (int i = 0; i < nquads; i++) ci_imprimir_instrucao(f, &quads[i]);
}

void ci_imprimir_quadruplas(FILE *f) {
    fprintf(f, "%-4s %-10s %-16s %-10s %s\n", "N", "op", "arg1", "arg2", "result");
    for (int i = 0; i < nquads; i++) {
        Quadrupla *q = &quads[i];
        fprintf(f, "%-4d %-10s %-16s %-10s %s\n", i, q->op, c(q->arg1), c(q->arg2), c(q->result));
    }
}

/* ========== 6. CODIGO-ALVO ========== */

/*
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

/* ----- saida ----- */

static FILE *saida;

static void instr(const char *fmt, ...) {
    va_list ap;
    va_start(ap, fmt);
    fprintf(saida, "    ");
    vfprintf(saida, fmt, ap);
    fprintf(saida, "\n");
    va_end(ap);
}

/* ----- classificacao dos operandos ----- */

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

/* ----- nomes na memoria ----- */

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

/* ----- trecho em traducao -----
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

/* ----- analise de vivacidade -----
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

/* ----- operacoes sobre os descritores ----- */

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

/* ----- getReg ----- */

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

/* ----- traducao de cada quadrupla ----- */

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

/* ----- o que o codigo-alvo nao suporta ----- */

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
