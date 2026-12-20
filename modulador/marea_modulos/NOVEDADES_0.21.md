# Marea · Módulos 0.21.0

Compatible con el flujo existente de SketchUp 2025 / OpenCutList 7.1.0.

## Editor por secciones

Medidas, Estructura, Interior, Frentes y herrajes, Materiales y cantos, Piezas y Plantillas.
Los cambios se conservan al cambiar de sección. Interior muestra una columna a la vez.
Las explicaciones extensas quedan bajo Ayuda y criterios de construcción.

## Vista frontal editable

- Elegí Frente editable o Vista 3D en el panel derecho.
- Activá Cotas para ver ancho, alto y profundidad exteriores.
- Hacé clic sobre un espacio: debajo aparecen su ancho, alto y profundidad libres nominales, en mm.
- Elegí Estantes / abierto o Cajones, indicá la cantidad y pulsá Aplicar contenido.
- Dividir en dos espacios conserva el contenido en el espacio inferior y agrega otro abierto arriba; ambos empiezan con altura automática. Puede requerir ajustar las alturas fijas de cajones o barrales para que quepan. Las columnas mixtas se configuran desde Interior.
- En espacios configurables, indicá una altura libre o * y usá Subir espacio / Bajar espacio para intercambiar el espacio completo con el vecino. E1 es el inferior. Los frentes dentro de espacios son embutidos, como en versiones anteriores.
- Hacé clic en un estante: podés subirlo/bajarlo de a 10 mm o escribir la altura de su cara inferior desde la base exterior del módulo. Se comprueban los límites nominales del espacio y los cruces con otras placas del cálculo actual.
- Más opciones de este interior lleva al formulario del espacio seleccionado: puertas, aperturas, barrales, alturas de frentes y demás parámetros.
- Deshacer edición visual conserva hasta 20 pasos de la edición visual actual. Editar el formulario o cargar una plantilla reinicia ese historial; no es el Deshacer de SketchUp.

Los cambios se aplican al modelo de SketchUp al pulsar Crear o Actualizar módulo.
No hay arrastre libre en 3D: la edición se hace seleccionando el alzado y usando sus controles.
Subir/Bajar mueve espacios completos, no cajones individuales dentro de una cajonera. Para alturas diferentes, se mantiene el campo de frentes (por ejemplo *; *; 150).
Las cotas interiores son nominales, anteriores a los ajustes individuales de piezas. El movimiento de un estante se guarda como ajuste por nombre de pieza; revisalo si después cambiás cantidades, espacios o medidas. No recalcula las piezas vecinas ni valida cargas o mecanizados.
Los zócalos independientes mantienen la vista y cotas exteriores, sin controles de interiores.

## Instalación

En SketchUp: Extensiones → Administrador de extensiones → Instalar extensión.
Elegí Marea_Modulos_0.21.0.rbz y reiniciá SketchUp para cargar los archivos actualizados.

## Verificación

Motor Ruby: compilación de archivos, regresiones de espacios y de L/fajas; comprobación de cotas/regiones en módulos normales y Classic.
Interfaz en Chromium con el motor Ruby conectado: pestañas sin pérdida de datos, crear cajones, mover estantes, dividir e intercambiar espacios, deshacer, errores de alturas y recuperación, alternar vista 3D, tamaños 1100×820 y 800×650.
No se ejecutó SketchUp nativo en este entorno. La instalación y el funcionamiento dentro de su HtmlDialog deben comprobarse en Windows.
