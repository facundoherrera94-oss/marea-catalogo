# Marea Módulos 0.30.0 · Revisión del proyecto

Seleccionar módulos, mesadas o piezas corridas y pulsar Revisión del proyecto en la barra Marea o en Extensiones. Sin selección toma los elementos Marea visibles del nivel principal. No se ejecuta dentro de la edición de componentes.

El informe incluye transitivamente todos los módulos y elementos compartidos relacionados. Conserva ese alcance al localizar avisos: cambiar la selección para mirar un problema no altera los elementos revisados. Para otro conjunto, cerrar y abrir el informe.

## Controles
- Recalcula las configuraciones y reúne los avisos existentes de fabricación: cruces interiores, cajas bajas, correderas fuera del fondo y calados a revisar.
- Detecta cruces entre placas calculadas de distintos módulos, con posición y giro alrededor de Z. Respeta contornos de esquineros y calados; el contacto sin penetración mayor de 0,1 mm no se considera cruce.
- Comprueba vigencia de mesadas y piezas corridas mediante sus controles existentes; informa fuentes faltantes o modificadas.
- Avisa reservas de piezas compartidas sin corrida vinculada y frentes abiertos.
- Mostrar en el modelo selecciona y encuadra los módulos relacionados; no modifica su geometría. Los elementos ocultos deben mostrarse manualmente.
- Filtros de errores y advertencias, lista de elementos incluidos, hora del informe e impresión/guardar PDF desde el diálogo de impresión.

## Alcance
Es una revisión bajo demanda, no un monitor continuo ni una aprobación automática de fabricación. Después de editar, pulsar Revisar nuevamente. Este informe no añade un bloqueo automático al comando de exportación existente.

Usa la configuración calculada del módulo cerrado: no audita las modificaciones manuales de sus piezas ni sus posiciones abiertas. No analiza obstáculos externos, recorridos de apertura, cargas, anclajes o compatibilidad de referencias comerciales de herrajes. Las mesadas y corridas se comprueban con sus reglas propias; no se ensayan todas sus intersecciones con el resto del proyecto. La existencia de una corrida no certifica que estén cubiertas todas las reservas de gola y zócalo.

La selección opera sobre componentes Marea en el nivel principal. No incluye módulos anidados en grupos externos. Los módulos deformados o inclinados se informan como no revisables.

## Pruebas
Cálculo de contacto/penetración, alturas, rotaciones, vacío de esquinero L y módulos completos; expansión transitiva de conjuntos y avisos de referencias desactualizadas con API simulada; filtros, localización y manejo seguro de texto en DOM. Regresiones 0.27–0.29. Pendiente prueba visual en SketchUp 2025 y OpenCutList real.
