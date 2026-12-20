#!/usr/bin/env python3
"""Arma la versión publicable de MAREA Control en la carpeta docs/.

Toma la copia original (marea-suite/) sin tocarla y aplica los cambios para que
funcione sin el servidor de ChatGPT, guardando en Google Drive.

Uso:  python3 herramientas/armar-sitio.py [/prefijo/]
      prefijo por defecto: /marea-catalogo/  (GitHub Pages)
"""
import json, shutil, sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
ORIGEN, EXTRA, DESTINO = RAIZ / 'marea-suite', RAIZ / 'sitio-extra', RAIZ / 'docs'
PRE = sys.argv[1] if len(sys.argv) > 1 else '/marea-catalogo/'
ASSETS = PRE + 'control-assets/'


def cambiar(texto, cambios, archivo):
    for viejo, nuevo in cambios:
        if viejo not in texto:
            sys.exit(f'No encontré en {archivo}: {viejo[:70]!r}')
        texto = texto.replace(viejo, nuevo)
    return texto


if DESTINO.exists():
    shutil.rmtree(DESTINO)
(DESTINO / 'control-assets').mkdir(parents=True)
for f in ORIGEN.iterdir():
    shutil.copy2(f, DESTINO / 'control-assets' / f.name)
for f in EXTRA.iterdir():
    shutil.copy2(f, DESTINO / 'control-assets' / f.name)
a = DESTINO / 'control-assets'
shutil.copytree(RAIZ / 'catalogo', DESTINO / 'catalogo')

# Página principal (antes /control)
t = (a / 'control.html').read_text()
t = cambiar(t, [
    ('<script defer src="/control-assets/install.js',
     '<script src="/control-assets/drive-api.js"></script><script defer src="/control-assets/install.js'),
    ('<a href="/" target="_blank">Catálogo central ↗</a>',
     f'<a href="{PRE}catalogo/" target="_blank">Catálogo central ↗</a>'),
], 'control.html')
t = t.replace('/control-assets/', ASSETS)
(DESTINO / 'index.html').write_text(t)
(a / 'control.html').unlink()

# Guardado: el resto lo hace drive-api.js
t = (a / 'cloud.js').read_text()
t = cambiar(t, [
    ("el('app').src='/control-assets/app.html", f"el('app').src='{ASSETS}app.html"),
    ("status('Guardado en línea · cuenta privada')", "status('Guardado en tu Google Drive')"),
    ("const cat=values.marea_catalogo;values={...b.data,marea_catalogo:cat};",
     "const cat=values.marea_catalogo??b.data.marea_catalogo;values={...b.data};if(cat!==undefined)values.marea_catalogo=cat;"),
    ("'Guardado en línea · '+new Date", "'Guardado en tu Drive · '+new Date"),
    ("status('Guardado en línea · datos actualizados')", "status('Guardado en tu Drive · datos actualizados')"),
], 'cloud.js')
(a / 'cloud.js').write_text(t)

# Los módulos dentro de la app usan la conexión de la página principal
t = (a / 'contacts.js').read_text()
t = cambiar(t, [
    ("const photoURL=id=>'/api/control/fotos?id='+encodeURIComponent(id);", "const photoURL=id=>top.MareaDrive.fotoURL(id);"),
    ("a.href=photoURL(photo);a.target='_blank';a.rel='noopener';img.src=a.href;",
     "a.href=top.MareaDrive.fotoEnlace(photo);a.target='_blank';a.rel='noopener';img.src=photoURL(photo);"),
    ("link.href='/api/control/adjuntos?id='+encodeURIComponent(key.slice(4));", "link.href=top.MareaDrive.archivoURL(key.slice(4));link.target='_blank';"),
    ("await fetch('/api/control/fotos'", "await top.fetch('/api/control/fotos'"),
    ("await fetch('/api/control/adjuntos'", "await top.fetch('/api/control/adjuntos'"),
], 'contacts.js')
(a / 'contacts.js').write_text(t)

t = (a / 'movement-sync.js').read_text()
t = cambiar(t, [("await fetch('/api/control/movements'", "await top.fetch('/api/control/movements'"),
                ("Conexión con la planilla</h3>", "Conexión con la planilla (Control Marea)</h3>")], 'movement-sync.js')
(a / 'movement-sync.js').write_text(t)

t = (a / 'catalog-link.js').read_text()
t = cambiar(t, [("document.getElementById('centralImport').onclick=()=>window.open('/','_blank')",
                 f"document.getElementById('centralImport').onclick=()=>window.open('{PRE}catalogo/','_blank')")], 'catalog-link.js')
(a / 'catalog-link.js').write_text(t)

for nombre in ['app.html']:
    t = (a / nombre).read_text().replace('/control-assets/', ASSETS)
    (a / nombre).write_text(t)

# Instalar como aplicación
t = (a / 'install.js').read_text()
t = cambiar(t, [
    ("navigator.serviceWorker.register('/control-sw.js', {scope: '/control'})",
     f"navigator.serviceWorker.register('{PRE}sw.js', {{scope: '{PRE}'}})"),
    ("(await response.json()).id !== '/control'", f"(await response.json()).id !== '{PRE}'"),
    ("new URL('/control', location.origin).href", f"new URL('{PRE}', location.origin).href"),
], 'install.js')
(a / 'install.js').write_text(t)

m = json.loads((a / 'manifest.webmanifest').read_text())
m.update(start_url=PRE, scope=PRE, id=PRE)
m.pop('share_target', None)
m['icons'] = [i for i in m['icons'] if (a / i['src']).exists()]
(a / 'manifest.webmanifest').write_text(json.dumps(m, ensure_ascii=False, indent=2))

(DESTINO / 'sw.js').write_text("self.addEventListener('install',()=>self.skipWaiting());\n"
                               "self.addEventListener('activate',e=>e.waitUntil(self.clients.claim()));\n"
                               "self.addEventListener('fetch',()=>{});\n")
(DESTINO / '.nojekyll').write_text('')
print('Listo:', DESTINO, 'prefijo', PRE)
