"""Gera relatorio/relatorio.pdf a partir de relatorio/relatorio.md.

uso, no Windows: python ferramentas/gerar_pdf.py
precisa do Microsoft Edge e do gh (GitHub CLI) com login feito.
"""
import io, json, os, subprocess, tempfile, time
P = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + '/'
md = io.open(P + 'relatorio/relatorio.md', encoding='utf-8').read()
req = os.path.join(tempfile.gettempdir(), 'md.json')
io.open(req, 'w', encoding='utf-8').write(json.dumps({'text': md, 'mode': 'markdown'}))
html = subprocess.run(['gh', 'api', 'markdown', '--input', req], capture_output=True, check=True).stdout.decode('utf-8')
css = '''@page{size:A4;margin:18mm 16mm}
body{font:10.5pt/1.45 "Segoe UI",Arial,sans-serif;color:#111;margin:0}
h1{font-size:19pt;margin:0 0 8pt} h2{font-size:14.5pt;margin:20pt 0 6pt;border-bottom:1px solid #999;padding-bottom:3pt}
h3{font-size:12pt;margin:14pt 0 4pt} h1,h2,h3{break-after:avoid}
table{border-collapse:collapse;width:100%;margin:6pt 0 10pt;font-size:9.2pt} th,td{border:1px solid #bbb;padding:3pt 5pt;text-align:left;vertical-align:top}
th{background:#eee} tr{break-inside:avoid} a{color:#111;text-decoration:none} .anchor{display:none}
code{font-family:Consolas,monospace;font-size:.93em;background:#f2f2f2;padding:0 2pt}
pre{background:#f6f6f6;border:1px solid #ddd;padding:6pt 8pt;font-size:8.6pt;line-height:1.3;white-space:pre-wrap}
pre code{background:none;padding:0;font-size:1em} hr{display:none} p:has(+pre){break-after:avoid} svg{display:none}'''
h = os.path.join(tempfile.gettempdir(), 'relatorio.html')
io.open(h, 'w', encoding='utf-8').write('<!doctype html><html lang="pt-BR"><head><meta charset="utf-8"><title>Relatório técnico – Compiladores</title><style>' + css + '</style></head><body>' + html + '</body></html>')
out = os.path.normpath(P + 'relatorio/relatorio.pdf')
if os.path.exists(out): os.remove(out)
subprocess.run([r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe', '--headless', '--disable-gpu', '--no-pdf-header-footer',
    '--user-data-dir=' + tempfile.mkdtemp(), '--print-to-pdf=' + out, 'file:///' + h.replace('\\', '/')], capture_output=True, timeout=90)
for _ in range(60):
    if os.path.exists(out) and os.path.getsize(out) > 0: break
    time.sleep(.5)
print(os.path.getsize(out))
