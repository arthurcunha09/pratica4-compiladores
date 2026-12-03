"""Monta entrega/tp-final.zip com tudo o que o enunciado pede.

uso (na raiz do projeto): python3 ferramentas/montar_entrega.py
"""
import os
import subprocess
import zipfile

# caminho no projeto -> caminho no zip
ARQUIVOS = {
    'entrega/tp-final/LEIAME.md': 'LEIAME.md',
    'relatorio/relatorio.pdf': 'relatorio.pdf',
    'lexico.l': 'lexico.l',
    'sintatico.y': 'sintatico.y',
    'Makefile': 'Makefile',
}
PASTAS = ['programas', 'saidas', 'testes', 'ferramentas']

destino = 'entrega/tp-final.zip'
# so o que esta no git: nada de executavel ou arquivo temporario
versionados = subprocess.run(['git', 'ls-files', '--'] + PASTAS,
                             capture_output=True, text=True, check=True).stdout.split()
for f in versionados:
    if not f.endswith(('montar_entrega.py', 'gerar_pdf.py')):
        ARQUIVOS[f] = f

with zipfile.ZipFile(destino, 'w', zipfile.ZIP_DEFLATED) as z:
    for origem, nome in sorted(ARQUIVOS.items()):
        z.write(origem, 'tp-final/' + nome)
print('%s: %d arquivos, %d KB' % (destino, len(ARQUIVOS), os.path.getsize(destino) // 1024))
