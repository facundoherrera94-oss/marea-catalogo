# Marea Módulos 0.24.0

## Piezas corridas
1. Colocar dos o más módulos juntos en una fila recta, con frente y base alineados.
2. Seleccionar los módulos completos, fuera de la edición de componentes.
3. Pulsar Generar / actualizar piezas corridas en la barra o el menú Marea.
4. Elegir Gola, Zócalo o Ambos. Indicar largo máximo de placa y perfil.
5. Revisar la confirmación: se regenera el interior de los módulos y se crea un componente independiente.

La gola requiere Euro o L de melamina en todos los módulos de la fila.
Las golas intermedias solo se unen entre cajoneras compatibles y contiguas.
Materiales, cantos, cotas o secciones diferentes generan tramos separados.
La geometría conserva calados y elimina las piezas individuales sustituidas.
Para zócalos con patas, se conservan las patas. En bastidores se conserva el apoyo
lateral y trasero; el frente continuo se ubica delante del bastidor, adelantado
un espesor respecto del retiro de base configurado.
Los bastidores deben tener retiro lateral cero para unir sus frentes.

Los largos mayores al límite se dividen preferentemente en límites de módulo.
Si un módulo supera el largo máximo, se divide dentro de él: revisar apoyos y uniones.
Los perfiles Euro se limitan por defecto a 3000 mm; placas a 2600 mm.

Repetir la herramienta sobre todos los módulos de la misma fila reemplaza las piezas
corridas previas, sin duplicarlas. Si ya existían gola y zócalo, se regeneran ambos.
No une esquinas ni filas curvas. Para una cocina en L, procesar cada fila por separado.
No hay actualización automática al mover o editar: volver a generar sobre esa fila.
Las modificaciones manuales internas se pierden al regenerar; la operación admite Deshacer.

## Despiece para taller
Seleccionar módulos o corridas y pulsar Despiece para taller.
Sin selección, exporta los módulos/corridas visibles a nivel principal del modelo.
Cuando hay una corrida vinculada, incluye toda su fila y la corrida una sola vez.
Detecta módulos movidos, parámetros cambiados, fuentes eliminadas y corridas desplazadas;
exige regenerarlas antes de exportar. Detecta cambios de dimensiones exteriores de placas.

Guarda un HTML con resumen por material y espesor, listado de piezas y accesorios,
cantos en ejes del módulo, metros de canto, referencias y notas de calado.
Abrirlo en el navegador para imprimir/guardar PDF o descargar CSV separado por punto y coma.
Las medidas son nominales, sin descuento de canto, margen de sierra ni sentido de veta.
La superficie NO representa cantidad de placas: falta optimización de corte.
Las ediciones manuales de contorno o mecanizados deben revisarse en el modelo.
Los componentes manuales sin datos de Marea se omiten y se informa en observaciones.
Las reservas compartidas sin corrida vinculada se indican como piezas no incluidas.

## Validación y límites
Probadas unión y división de tramos, geometría calculada de L/Euro, ausencia de duplicados,
conservación de patas/calados, regeneración idempotente, medidas y cantos del despiece,
escapado HTML/CSV y detección de cambios con API simulada.
Pasan las pruebas 0.22, 0.23, 0.24, detalles, plantillas y confirmación del imán.
No se ejecutó en SketchUp; falta verificar instalación y vista 3D allí.
Continúan las limitaciones de pruebas antiguas documentadas en NOVEDADES_0.23.md.
