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
#include "sintatico.h"
void erro_lexico(char *);
int nlinha = 1;
char atomo[100];
void yyerror(const char *);
%}

identificador [a-zA-Z]([a-zA-Z]|[0-9])*
numero [0-9]+
espaco [ \t\r]+
novalinha [\n]

%%
programa          { return T_PROG; }
inicio            { return T_INICIO; }
fimprograma       { return T_FIM; }
leia              { return T_LEIA; }
escreva           { return T_ESCREVA; }
se                { return T_SE; }
entao             { return T_ENTAO; }
senao             { return T_SENAO; }
fimse             { return T_FIMSE; }
enquanto          { return T_ENQTO; }
faca              { return T_FACA; }
fimenquanto       { return T_FIMENQTO; }

fn                { return T_FN; }
fimfn             { return T_FIMFN; }
retorne           { return T_RETORNE; }

inteiro           { return T_INTEIRO; }
logico            { return T_LOGICO; }

V                 { return T_V; }
F                 { return T_F; }

"+"               { return T_MAIS; }
"-"               { return T_MENOS; }
"*"               { return T_VEZES; }
div               { return T_DIV; }
">"               { return T_MAIOR; }
"<"               { return T_MENOR; }
"="               { return T_IGUAL; }
e                 { return T_E; }
ou                { return T_OU; }
nao               { return T_NAO; }
"<-"              { return T_ATRIB; }
"("               { return T_ABRE; }
")"               { return T_FECHA; }

{identificador}   {
                    /* Identificador seguido IMEDIATAMENTE de "(" (sem espaco)
                       e' nome de funcao (declaracao ou chamada). */
                    int c;
                    strncpy(atomo, yytext, sizeof(atomo) - 1);
                    atomo[sizeof(atomo) - 1] = 0;
                    c = input();
                    if (c > 0)
                        unput(c);
                    if (c == '(')
                        return T_IDFUNC;
                    return T_IDENTIF;
                  }
{numero}          {
                    strncpy(atomo, yytext, sizeof(atomo) - 1);
                    atomo[sizeof(atomo) - 1] = 0;
                    return T_NUMERO;
                  }
{espaco}          {  }
{novalinha}       { nlinha++; }

.                 {   
                    char msg[100];
                    sprintf(msg, "Simbolo %s desconhecido", yytext);
                    yyerror(msg);
                  }
%%

void erro_lexico(char *s) {
    fprintf(stderr, "Erro Léxico.%d\n", nlinha);
    fprintf(stderr, "  símbolo %s desconhecido\n\n", s);
    exit(10);
}

int yywrap() {
  return 1;
}
