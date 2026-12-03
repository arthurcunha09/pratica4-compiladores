CC     = gcc
CFLAGS = -Wall -Wno-unused-function

compilador: lexico.l sintatico.y
	bison -d sintatico.y
	flex lexico.l
	$(CC) $(CFLAGS) sintatico.tab.c lex.yy.c -o compilador

# mostra a saida de todos os testes
testes: compilador
	@for f in testes/*/*.txt; do echo "===== $$f"; ./compilador $$f; echo; done

# compila os problemas do TP e guarda .tac, .asm e a saida do compilador
programas: compilador
	@mkdir -p saidas/programas
	@for f in programas/*.txt; do b=saidas/programas/$$(basename $$f .txt); \
	  ./compilador $$f $$b.tac > $$b.txt && echo "$$f -> $$b.tac, $$b.asm" || exit 1; done

# regrava saidas/ (um erro de compilacao aqui e esperado: ha testes invalidos)
saidas: compilador programas
	@for f in testes/*/*.txt; do \
	  ./compilador $$f > saidas/$$(basename $$(dirname $$f))__$$(basename $$f) 2>&1 || true; done

# confere a memoria final dos problemas num interpretador proprio (Python 3).
# E so uma checagem rapida: a validacao do TP e no simulador do Moodle.
verificar: programas
	python3 ferramentas/simular.py programas/*.txt

# copia os fontes para a pasta de entrega e monta entrega/tp-final.zip
entrega: lexico.l sintatico.y
	@mkdir -p entrega/tp-final
	cp lexico.l sintatico.y entrega/tp-final/
	python3 ferramentas/montar_entrega.py

clean:
	rm -f compilador sintatico.tab.c sintatico.tab.h lex.yy.c
	rm -f testes/*/*.tac testes/*/*.asm programas/*.tac programas/*.asm

.PHONY: testes programas saidas verificar entrega clean
