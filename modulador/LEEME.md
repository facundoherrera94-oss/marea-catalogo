# Marea · Módulos (extensión de SketchUp)

Versión guardada: **0.51.1** (la que usa Facundo).

- `Marea_Modulos_0.51.1.rbz`: el archivo para instalar en SketchUp
  (Extensiones → Extension Manager → Instalar extensión).
- `marea_modulos.rb` y `marea_modulos/`: el mismo contenido descomprimido, para
  poder modificarlo más adelante. Para armar un .rbz nuevo, comprimir
  `marea_modulos.rb` + la carpeta `marea_modulos/` en un .zip y cambiarle la
  extensión a `.rbz` (subir también el número de versión en `marea_modulos.rb`).

## Cómo llegan los precios

El modulador **no se conecta a internet** ni depende de ChatGPT. Al terminar un
trabajo se usa «Exportar a Marea Control», que guarda un archivo `.marea.json`
(formato `marea.sketchup.quote.v1`) con placas, cantos y herrajes.

Ese archivo se abre en MAREA Control → Presupuestos → «Importar desde SketchUp».
Ahí cada renglón se elige de la lista de artículos, que se carga sola desde el
Catálogo central nuevo (guardado en el Drive de MAREA). Por eso sigue
funcionando después del 31/12/2026 sin cambios en la extensión.
