# Marea Módulos 0.32.0

## Planos integrados

Seleccioná módulos Marea en el nivel principal y usá **Planos y referencias…** en la barra. Sin selección toma los módulos visibles. Cerrá los frentes antes de exportar. Ingresá el proyecto y guardá el HTML; abrilo en un navegador y usá **Imprimir / guardar PDF**, A4 horizontal, sin encabezados del navegador. El documento es autónomo y tiene un botón para descargar CSV.

Incluye índice de módulos, vistas frontal/planta/lateral con cotas exteriores de las placas, referencias en vista frontal, fichas acotadas por pieza, posición local X/Y/Z, cantos, coordenadas de contornos, listado de placas y totales de herrajes. M01-P01 identifica la misma pieza en vista, ficha y listado. Las referencias P se recalculan si cambia la composición del módulo.

Las cotas son nominales en milímetros, sin descuento de canto. Los dibujos se ajustan a la hoja: no son plantillas a escala. Las vistas incluyen líneas de piezas ocultas. Los cantos de contornos complejos requieren definición en taller. No incluye perforaciones comerciales de herrajes, archivos CNC, plano conjunto de instalación, mesadas ni piezas compartidas. Estas últimas conservan su exportación desde Despiece para taller.

Se comprueban configuración, cantidad de placas, datos, transformaciones y dimensiones exteriores antes de emitir. No se detectan todas las alteraciones manuales que conservan las mismas dimensiones exteriores: regenerá los módulos modificados manualmente. Usá también Revisión del proyecto para cruces entre módulos. El documento no se actualiza automáticamente después de editar el modelo: volvé a exportarlo.

## Numeración

Cada creación recibe el siguiente número del modelo: M01, M02… Editar conserva el número y eliminar un módulo no reutiliza su número. Los módulos antiguos reciben número al actualizar o exportar. Las copias nativas de SketchUp se renumeran al editar o exportar; no se intercepta el comando Copiar. Guardá el modelo para conservar los números asignados durante la exportación.

## Edición libre

La creación nueva sigue siendo guiada. Al editar se habilitan todas las pestañas, incluida Categoría. Revisar y actualizar lleva a una comprobación completa; cualquier cambio posterior invalida la revisión anterior. Si elegís una configuración predefinida, aplicala antes de actualizar.

## Prueba en SketchUp

1. Instalá el RBZ desde el Administrador de extensiones y reiniciá SketchUp.
2. En un modelo nuevo creá dos módulos: deben aparecer M01 y M02.
3. Editá M01, saltá directamente a Materiales y luego a Categoría. Revisá y actualizá: debe conservar M01.
4. Seleccioná ambos y exportá Planos y referencias. Comprobá M01-P01 en ficha, vista y listado, y guardá el documento como PDF.
5. Copiá M01 con SketchUp y exportá los tres: la copia debe recibir M03.

Verificado con pruebas automatizadas Ruby, simulación de interfaz y revisión del documento impreso. Falta validar la integración en SketchUp 2025 real y su impresión desde el navegador de Windows.
