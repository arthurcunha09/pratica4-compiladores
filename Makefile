CC     = gcc
CFLAGS = -Wall -Wno-unused-function

compilador: lexico.l sintatico.y
	bison -d sintatico.y
	flex lexico.l
	$(CC) $(CFLAGS) sintatico.tab.c lex.yy.c -o compilador

testes: compilador
	@for f in testes/*/*.txt; do echo "===== $$f"; ./compilador $$f; echo; done

clean:
	rm -f compilador sintatico.tab.c sintatico.tab.h lex.yy.c
