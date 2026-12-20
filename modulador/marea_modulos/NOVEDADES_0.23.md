# Marea Módulos 0.23.0

## Instalación
En SketchUp: Extensiones → Administrador de extensiones → Instalar extensión.
Elegir el RBZ nuevo y reiniciar SketchUp para que se recarguen todos los archivos.

## Perfiles de opciones
En la pestaña Medidas aparece Perfiles de opciones predeterminadas.
Configurar el formulario, escribir un nombre y pulsar Guardar nuevo.
Permite aplicar, actualizar, duplicar, eliminar y elegir Usar al iniciar.
Seleccionar Opciones de fábrica y Usar al iniciar para quitar el perfil inicial.
Los perfiles se guardan en el equipo, separados de las plantillas.
Aplicar un perfil conserva nombre, medidas, distribución, cantos individuales y ajustes de piezas.
Al editar un módulo existente se carga su propia configuración, sin imponer el perfil inicial.

## Gola de melamina
En Frentes y herrajes, elegir Gola de melamina · L de dos piezas.
Se elimina la faja delantera; la trasera se conserva.
Altura total superior inicial: 80 mm. Altura intermedia inicial: 43 mm.
Ambas son editables, independientes de profundidad y luz de agarre.
La altura total debe cubrir luz de agarre más espesor de placa.
La base horizontal queda abajo de la L y la faja posterior completa su altura.

Desmarcar Generar piezas de gola para reservar espacio y calar laterales de punta a punta.
Se ajustan frentes y cajas, pero las piezas de gola se omiten del módulo y del despiece.
La gola corrida se debe modelar/cotizar aparte: esta opción no crea automáticamente una pieza entre módulos.

## Cajones
La gola superior usa la misma luz que las puertas de módulos equivalentes.
Las intermedias tienen separación final independiente, de 25 mm inicialmente y hasta 30 mm.
El cálculo incluye la luz original entre frentes; no se suma otra vez.
La altura de la L intermedia debe ajustarse si se amplía la separación o el espesor.

## Zócalo compartido
En Estructura, activar Reservar frente para zócalo corrido.
Conserva altura de base, patas y apoyos. Omite el frente individual.
Los laterales y el trasero del bastidor, si existen, se conservan.
El frente continuo debe generarse/cotizarse aparte.

## Comprobaciones
Verificada sintaxis Ruby y JavaScript, lógica del formulario, perfiles persistentes,
alineación superior, separación final de frentes, alturas de L, calados y patas.
Pasan las pruebas específicas 0.22 y 0.23 y las pruebas existentes de detalles,
imán, regiones, melamina, colocación, redimensionado, apoyos, plantillas y aperturas.
Algunas pruebas antiguas (planner, fajas e infill y sus dependientes) fallan también
con el archivo original 0.22; no se presentan como pruebas aprobadas.
No ejecutado dentro de SketchUp: verificar allí vista 3D, instalación y despiece
antes de usar las medidas para fabricación. Los perfiles Euro siguen siendo esquemáticos.
