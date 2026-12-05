/*+----------------------------------------------------------------------
| UNIFAL - Universidade Federal de Alfenas.
| BACHARELADO EM CIENCIA DA COMPUTACAO.
| Trabalho..: Funcao com retorno
| Disciplina: Teoria de Linguagens e Compiladores
| Professor.: Luiz Eduardo da Silva
| Aluno.....: Gean Marques
| Data......: 03/12/2026
+----------------------------------------------------------------------*/

/*----------------------------------------------------------------------
 * Rotinas auxiliares do compilador Simples: tabela de simbolos, pilha
 * semantica e emissao de codigo para a MVS.
 * Este arquivo e' incluido (#include) por sintatico.y, antes de lexico.c.
 *----------------------------------------------------------------------*/
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

extern FILE *yyout;
extern int nlinha;
void yyerror(const char *);

/*----------------------------------------------------------------------
 * Tipos da linguagem
 *----------------------------------------------------------------------*/
#define INT 0
#define LOG 1

char *nometipo(int t)
{
    return t == INT ? "inteiro" : "logico";
}

/*----------------------------------------------------------------------
 * Tabela de simbolos
 *
 * esc: escopo     'G' = global           'L' = local (parametro/variavel)
 * cat: categoria  'V' = variavel         'P' = parametro   'F' = funcao
 * end: endereco   global  -> posicao em M (CRVG/ARZG)
 *                 local   -> deslocamento a partir de d (CRVL/ARZL)
 *                            variaveis locais: 0, 1, ...
 *                            parametros: -(n+2), ..., -3  (n = nro de param.)
 * rot, npar, par[]: so' para funcoes (rotulo, nro e tipos dos parametros)
 *----------------------------------------------------------------------*/
#define TAM_TAB 100
#define MAX_PAR 20

struct elemTabSimbolos
{
    char nome[100];
    int tipo;
    int end;
    char esc;
    char cat;
    int rot;
    int npar;
    int par[MAX_PAR];
} tabsimb[TAM_TAB], elemtab;

int posatab = 0; /* proxima posicao livre da tabela */

/* Insere um simbolo; erro se ja existir outro com o mesmo nome no mesmo escopo */
void inseresimbolo(struct elemTabSimbolos elem)
{
    int i;
    char msg[200];
    for (i = posatab - 1; i >= 0; i--)
        if (tabsimb[i].esc == elem.esc && strcmp(tabsimb[i].nome, elem.nome) == 0)
        {
            sprintf(msg, "Identificador <%s> ja declarado", elem.nome);
            yyerror(msg);
        }
    if (posatab >= TAM_TAB)
        yyerror("Tabela de simbolos cheia");
    tabsimb[posatab++] = elem;
}

/* Preenche elemtab com os campos comuns (zerando o resto) */
static void preparaelem(char *nome, int tipo, int end, char esc, char cat)
{
    memset(&elemtab, 0, sizeof(elemtab));
    strcpy(elemtab.nome, nome);
    elemtab.tipo = tipo;
    elemtab.end = end;
    elemtab.esc = esc;
    elemtab.cat = cat;
}

/* Declara variavel (cat 'V') ou parametro (cat 'P') */
void declara(char *nome, int tipo, int end, char esc, char cat)
{
    preparaelem(nome, tipo, end, esc, cat);
    inseresimbolo(elemtab);
}

/* Declara funcao: sempre escopo global, com o rotulo da sua entrada */
void declarafuncao(char *nome, int tipo, int rot)
{
    preparaelem(nome, tipo, 0, 'G', 'F');
    elemtab.rot = rot;
    inseresimbolo(elemtab);
}

/* Busca variavel/parametro: o ultimo declarado vence (locais escondem globais) */
int buscasimbolo(char *s)
{
    int i;
    char msg[200];
    for (i = posatab - 1; i >= 0 && strcmp(tabsimb[i].nome, s); i--)
        ;
    if (i < 0)
    {
        sprintf(msg, "Identificador <%s> nao declarado", s);
        yyerror(msg);
    }
    if (tabsimb[i].cat == 'F')
    {
        sprintf(msg, "<%s> e' uma funcao e nao pode ser usada como variavel", s);
        yyerror(msg);
    }
    return i;
}

/* Busca funcao pelo nome */
int buscafuncao(char *s)
{
    int i;
    char msg[200];
    for (i = posatab - 1;
         i >= 0 && !(tabsimb[i].cat == 'F' && strcmp(tabsimb[i].nome, s) == 0);
         i--)
        ;
    if (i < 0)
    {
        sprintf(msg, "Funcao <%s> nao declarada", s);
        yyerror(msg);
    }
    return i;
}

/* Depois de lidos todos os parametros da funcao em posf (que estao logo
 * a seguir a ela na tabela), calcula seus enderecos: -(n+2) ... -3 */
void ajustaparametros(int posf)
{
    int j, n = tabsimb[posf].npar;
    for (j = 0; j < n; j++)
        tabsimb[posf + 1 + j].end = -(n + 2) + j;
}

void mostratabela()
{
    int i;
    puts("Tabela de Simbolos:");
    puts("Pos  Nome        Tipo     Esc Cat End  Rot NPar");
    for (i = 0; i < posatab; i++)
        printf("%3d  %-10s  %-7s  %c   %c  %4d %3d %3d\n", i,
               tabsimb[i].nome, nometipo(tabsimb[i].tipo), tabsimb[i].esc,
               tabsimb[i].cat, tabsimb[i].end, tabsimb[i].rot, tabsimb[i].npar);
}

/*----------------------------------------------------------------------
 * Pilha semantica
 * Cada elemento guarda um valor e uma marca de tipo:
 *   't' tipo de expressao      'r' rotulo        'p' posicao na tabsimb
 *   'c' contador de variaveis  'n' nro de argumentos ja lidos numa chamada
 *----------------------------------------------------------------------*/
#define TAM_PIL 100

struct
{
    int valor;
    char tipo;
} pilha[TAM_PIL];
int topo = -1;

void empilha(int valor, char tipo)
{
    if (topo >= TAM_PIL - 1)
        yyerror("Pilha semantica cheia");
    topo++;
    pilha[topo].valor = valor;
    pilha[topo].tipo = tipo;
}

int desempilha(char tipo)
{
    char msg[100];
    if (topo < 0)
        yyerror("Pilha semantica vazia");
    if (pilha[topo].tipo != tipo)
    {
        sprintf(msg, "Desempilha esperava '%c' mas o topo e' '%c'", tipo, pilha[topo].tipo);
        yyerror(msg);
    }
    return pilha[topo--].valor;
}

void mostrapilha()
{
    int i;
    printf("Pilha = [");
    for (i = topo; i >= 0; i--)
        printf("(%d,%c) ", pilha[i].valor, pilha[i].tipo);
    puts("]");
}

/* Verifica os tipos dos dois operandos do topo e empilha o tipo do resultado */
void testaTipo(int tp1, int tp2, int ret)
{
    int t1 = desempilha('t');
    int t2 = desempilha('t');
    if (t1 != tp1 || t2 != tp2)
        yyerror("Incompatibilidade de tipo");
    empilha(ret, 't');
}

/*----------------------------------------------------------------------
 * Emissao de codigo: carga e armazenamento de variavel conforme o escopo
 *----------------------------------------------------------------------*/
void emiteCarrega(int pos)
{
    fprintf(yyout, "\t%s\t%d\n", tabsimb[pos].esc == 'G' ? "CRVG" : "CRVL",
            tabsimb[pos].end);
}

void emiteArmazena(int pos)
{
    fprintf(yyout, "\t%s\t%d\n", tabsimb[pos].esc == 'G' ? "ARZG" : "ARZL",
            tabsimb[pos].end);
}
