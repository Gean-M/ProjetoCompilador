%{
/*+----------------------------------------------------------------------
| UNIFAL - Universidade Federal de Alfenas.
| BACHARELADO EM CIENCIA DA COMPUTACAO.
| Trabalho..: Funcao com retorno
| Disciplina: Teoria de Linguagens e Compiladores
| Professor.: Luiz Eduardo da Silva
| Aluno.....: Gean Marques
| Data......: 03/12/2026
+----------------------------------------------------------------------*/
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "utils.c"
#include "lexico.c"

int yylex();
void yyerror(const char *);
extern FILE *yyin;
extern int nlinha;

#define DEBUG(x)    /* troque por: #define DEBUG(x) x  para depurar */

int contavar = 0;   /* variaveis globais declaradas */
int rotulo = 0;     /* ultimo rotulo gerado (L0 e' o desvio sobre as funcoes) */
int tipo;           /* tipo corrente numa declaracao */

int temfuncao = 0;  /* 1 se o programa declarou alguma funcao */
int emfuncao = 0;   /* 1 enquanto se compila o corpo de uma funcao */
int posfunc;        /* posicao, na tabela de simbolos, da funcao corrente */
int contapar;       /* parametros ja declarados da funcao corrente */
int contalocais;    /* variaveis locais da funcao corrente */
%}

%define parse.error verbose

%token T_PROG
%token T_INICIO
%token T_FIM
%token T_IDENTIF
%token T_IDFUNC
%token T_LEIA
%token T_ESCREVA
%token T_ENQTO
%token T_FACA
%token T_FIMENQTO
%token T_SE
%token T_ENTAO
%token T_SENAO
%token T_FIMSE
%token T_FN
%token T_FIMFN
%token T_RETORNE
%token T_ATRIB
%token T_VEZES
%token T_DIV
%token T_MAIS
%token T_MENOS
%token T_MAIOR
%token T_MENOR
%token T_IGUAL
%token T_E
%token T_OU
%token T_V
%token T_F
%token T_NUMERO
%token T_NAO
%token T_ABRE
%token T_FECHA
%token T_LOGICO
%token T_INTEIRO

%start programa

%left T_OU
%left T_E
%left T_MAIOR T_MENOR T_IGUAL
%left T_MAIS T_MENOS
%left T_VEZES T_DIV

%%

programa
    : cabecalho
        { fprintf(yyout, "\tINPP\n"); }
      variaveis
        {
            DEBUG(mostratabela());
            empilha(contavar, 'c');
            if (contavar > 0)
                fprintf(yyout, "\tAMEM\t%d\n", contavar);
        }
      funcoes
      T_INICIO
        {
            /* fim do desvio sobre o codigo das funcoes */
            if (temfuncao)
                fprintf(yyout, "L0\tNADA\n");
        }
      lista_comandos T_FIM
        {
            int conta = desempilha('c');
            if (conta > 0)
                fprintf(yyout, "\tDMEM\t%d\n", conta);
            fprintf(yyout, "\tFIMP\n");
        }
    ;

cabecalho
    : T_PROG T_IDENTIF
    ;

variaveis
    :
    | declaracao_variaveis
    ;

declaracao_variaveis
    : tipo lista_variaveis declaracao_variaveis
    | tipo lista_variaveis
    ;

tipo
    : T_LOGICO
        { tipo = LOG; }
    | T_INTEIRO
        { tipo = INT; }
    ;

lista_variaveis
    : lista_variaveis T_IDENTIF
        {
            if (emfuncao)
                declara(atomo, tipo, contalocais++, 'L', 'V');
            else
                declara(atomo, tipo, contavar++, 'G', 'V');
        }
    | T_IDENTIF
        {
            if (emfuncao)
                declara(atomo, tipo, contalocais++, 'L', 'V');
            else
                declara(atomo, tipo, contavar++, 'G', 'V');
        }
    ;

/*----------------------------------------------------------------------
 * Funcoes
 *----------------------------------------------------------------------*/
funcoes
    :
    | funcoes funcao
    ;

funcao
    : T_FN tipo T_IDFUNC
        {
            /* a primeira funcao abre o desvio sobre o codigo das funcoes */
            if (!temfuncao)
            {
                fprintf(yyout, "\tDSVS\tL0\n");
                temfuncao = 1;
            }
            posfunc = posatab;
            declarafuncao(atomo, tipo, ++rotulo);
            contapar = 0;
            contalocais = 0;
        }
      T_ABRE parametros T_FECHA
        {
            tabsimb[posfunc].npar = contapar;
            ajustaparametros(posfunc);
            emfuncao = 1;
            fprintf(yyout, "L%d\tENSP\n", tabsimb[posfunc].rot);
        }
      variaveis T_INICIO
        {
            if (contalocais > 0)
                fprintf(yyout, "\tAMEM\t%d\n", contalocais);
        }
      lista_comandos T_FIMFN
        {
            /* descarta parametros e variaveis locais da tabela de simbolos */
            emfuncao = 0;
            posatab = posfunc + 1;
        }
    ;

parametros
    :
    | lista_parametros
    ;

lista_parametros
    : lista_parametros parametro
    | parametro
    ;

parametro
    : tipo T_IDENTIF
        {
            if (contapar >= MAX_PAR)
                yyerror("Numero maximo de parametros excedido");
            /* endereco provisorio; corrigido por ajustaparametros() */
            declara(atomo, tipo, contapar, 'L', 'P');
            tabsimb[posfunc].par[contapar] = tipo;
            contapar++;
        }
    ;

/*----------------------------------------------------------------------
 * Comandos
 *----------------------------------------------------------------------*/
lista_comandos
    :
    | comando
        { DEBUG(mostrapilha()); }
      lista_comandos
    ;

comando
    : leitura
    | escrita
    | repeticao
    | selecao
    | atribuicao
    | retorno
    ;

leitura
    : T_LEIA T_IDENTIF
        {
            int pos = buscasimbolo(atomo);
            fprintf(yyout, "\tLEIA\n");
            emiteArmazena(pos);
        }
    ;

escrita
    : T_ESCREVA expressao
        {
            desempilha('t');
            fprintf(yyout, "\tESCR\n");
        }
    ;

repeticao
    : T_ENQTO
        {
            fprintf(yyout, "L%d\tNADA\n", ++rotulo);
            empilha(rotulo, 'r');
        }
      expressao T_FACA
        {
            int t = desempilha('t');
            if (t != LOG)
                yyerror("Incompatibilidade de tipo");
            fprintf(yyout, "\tDSVF\tL%d\n", ++rotulo);
            empilha(rotulo, 'r');
        }
      lista_comandos T_FIMENQTO
        {
            int y = desempilha('r');
            int x = desempilha('r');
            fprintf(yyout, "\tDSVS\tL%d\n", x);
            fprintf(yyout, "L%d\tNADA\n", y);
        }
    ;

selecao
    : T_SE expressao T_ENTAO
        {
            int t = desempilha('t');
            if (t != LOG)
                yyerror("Incompatibilidade de tipo");
            fprintf(yyout, "\tDSVF\tL%d\n", ++rotulo);
            empilha(rotulo, 'r');
        }
      lista_comandos T_SENAO
        {
            int x = desempilha('r');
            fprintf(yyout, "\tDSVS\tL%d\n", ++rotulo);
            fprintf(yyout, "L%d\tNADA\n", x);
            empilha(rotulo, 'r');
        }
      lista_comandos T_FIMSE
        {
            int y = desempilha('r');
            fprintf(yyout, "L%d\tNADA\n", y);
        }
    ;

atribuicao
    : T_IDENTIF
        {
            int pos = buscasimbolo(atomo);
            empilha(pos, 'p');
        }
      T_ATRIB expressao
        {
            int t = desempilha('t');
            int pos = desempilha('p');
            if (t != tabsimb[pos].tipo)
                yyerror("Incompatibilidade de tipo");
            emiteArmazena(pos);
        }
    ;

/* retorne expressao: so' dentro de funcao; o valor vai para a posicao
 * reservada (AMEM 1) pelo chamador, em -(npar+3) */
retorno
    : T_RETORNE expressao
        {
            int t = desempilha('t');
            if (!emfuncao)
                yyerror("Comando retorne so pode ser usado dentro de funcao");
            if (t != tabsimb[posfunc].tipo)
                yyerror("Incompatibilidade de tipo no retorno da funcao");
            fprintf(yyout, "\tARZL\t%d\n", -(tabsimb[posfunc].npar + 3));
            if (contalocais > 0)
                fprintf(yyout, "\tDMEM\t%d\n", contalocais);
            fprintf(yyout, "\tRTSP\t%d\n", tabsimb[posfunc].npar);
        }
    ;

/*----------------------------------------------------------------------
 * Expressoes
 *----------------------------------------------------------------------*/
expressao
    : expressao T_VEZES expressao
        {
            testaTipo(INT, INT, INT);
            fprintf(yyout, "\tMULT\n");
        }
    | expressao T_DIV expressao
        {
            testaTipo(INT, INT, INT);
            fprintf(yyout, "\tDIVI\n");
        }
    | expressao T_MAIS expressao
        {
            testaTipo(INT, INT, INT);
            fprintf(yyout, "\tSOMA\n");
        }
    | expressao T_MENOS expressao
        {
            testaTipo(INT, INT, INT);
            fprintf(yyout, "\tSUBT\n");
        }
    | expressao T_MAIOR expressao
        {
            testaTipo(INT, INT, LOG);
            fprintf(yyout, "\tCMMA\n");
        }
    | expressao T_MENOR expressao
        {
            testaTipo(INT, INT, LOG);
            fprintf(yyout, "\tCMME\n");
        }
    | expressao T_IGUAL expressao
        {
            testaTipo(INT, INT, LOG);
            fprintf(yyout, "\tCMIG\n");
        }
    | expressao T_E expressao
        {
            testaTipo(LOG, LOG, LOG);
            fprintf(yyout, "\tCONJ\n");
        }
    | expressao T_OU expressao
        {
            testaTipo(LOG, LOG, LOG);
            fprintf(yyout, "\tDISJ\n");
        }
    | termo
    ;

termo
    : T_IDENTIF
        {
            int pos = buscasimbolo(atomo);
            emiteCarrega(pos);
            empilha(tabsimb[pos].tipo, 't');
        }
    | T_NUMERO
        {
            fprintf(yyout, "\tCRCT\t%s\n", atomo);
            empilha(INT, 't');
        }
    | T_V
        {
            fprintf(yyout, "\tCRCT\t1\n");
            empilha(LOG, 't');
        }
    | T_F
        {
            fprintf(yyout, "\tCRCT\t0\n");
            empilha(LOG, 't');
        }
    | T_NAO termo
        {
            int t = desempilha('t');
            if (t != LOG)
                yyerror("Incompatibilidade de tipo");
            fprintf(yyout, "\tNEGA\n");
            empilha(LOG, 't');
        }
    | T_ABRE expressao T_FECHA
    | chamada
    ;

/* Chamada de funcao: nome( arg1 arg2 ... )
 * Pilha semantica durante a chamada: ... 'p'(funcao) 'n'(args lidos) */
chamada
    : T_IDFUNC
        {
            int pf = buscafuncao(atomo);
            empilha(pf, 'p');
            empilha(0, 'n');
            fprintf(yyout, "\tAMEM\t1\n");    /* lugar do valor de retorno */
        }
      T_ABRE argumentos T_FECHA
        {
            int n = desempilha('n');
            int pf = desempilha('p');
            if (n != tabsimb[pf].npar)
                yyerror("Numero de argumentos incompativel com a declaracao da funcao");
            fprintf(yyout, "\tSVCP\n");
            fprintf(yyout, "\tDSVS\tL%d\n", tabsimb[pf].rot);
            empilha(tabsimb[pf].tipo, 't');
        }
    ;

argumentos
    :
    | lista_argumentos
    ;

lista_argumentos
    : lista_argumentos argumento
    | argumento
    ;

argumento
    : expressao
        {
            int t = desempilha('t');
            int n = desempilha('n');
            int pf = desempilha('p');
            if (n >= tabsimb[pf].npar)
                yyerror("Numero de argumentos incompativel com a declaracao da funcao");
            if (t != tabsimb[pf].par[n])
                yyerror("Incompatibilidade de tipo no argumento da chamada da funcao");
            empilha(pf, 'p');
            empilha(n + 1, 'n');
        }
    ;

%%

void yyerror(const char *mensagem)
{
    fprintf(stderr, "Erro na linha %d,\n", nlinha);
    fprintf(stderr, "%s\n\n", mensagem);
    exit(30);
}

int main(int argc, char *argv[])
{
    char nameIn[512], nameOut[512], *s;
    if (argc < 2 || strlen(argv[1]) > 400)
    {
        printf("Uso:\n \t%s <nomeprog>[.simples]\n\n", argv[0]);
        exit(20);
    }
    s = strstr(argv[1], ".simples");
    if (s)
        *s = 0;
    strcpy(nameIn, argv[1]);
    strcat(nameIn, ".simples");
    strcpy(nameOut, argv[1]);
    strcat(nameOut, ".mvs");

    yyin = fopen(nameIn, "rt");
    if (yyin == NULL)
    {
        fprintf(stderr, "Erro: nao foi possivel abrir o arquivo %s\n", nameIn);
        exit(21);
    }
    yyout = fopen(nameOut, "wt");
    if (yyout == NULL)
    {
        fprintf(stderr, "Erro: nao foi possivel criar o arquivo %s\n", nameOut);
        exit(22);
    }
    yyparse();
    fclose(yyin);
    fclose(yyout);
    return 0;
}
