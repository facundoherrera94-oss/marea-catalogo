# Marea Módulos 0.26.0

## Alacena con dos puertas horizontales
En Cocina, elegir «Alacena · 2 puertas arriba/abajo» y aplicar la configuración.
Un solo casco contiene dos espacios, con una puerta superpuesta por espacio.
Ambas abren hacia arriba de forma independiente; se incluyen dos pistones comunes
por puerta cuando se generan herrajes. Alturas iguales de inicio, regulables en
Interior → Espacios. La separación entre frentes es 2 mm de inicio y responde
al campo de luz/separación. Las medidas finales aparecen en la tabla de frentes.
La elección de fuerza y montaje del pistón depende del herraje real.

## Esquineros bajo mesada
Configuraciones iniciales en Cocina: ciego izquierdo, ciego derecho, en L y diagonal.
Ancho y profundidad representan la ocupación exterior total en planta.
En L y diagonal, «Profundidad de brazos» define ambos brazos; en los ciegos,
«Ancho de sector ciego» define el panel fijo y el resto es la abertura accesible.
La orientación izquierda/derecha del ciego se observa mirando el frente.
La planta muestra el encuentro; puede rotarse el módulo completo al colocarlo.

- En L: dos puertas independientes, no un sistema articulado de dos hojas.
- Diagonal: una puerta angular. La bisagra representada es esquemática;
  verificar modelo, ángulo de montaje y encuentro antes de fabricar.
- Estantes regulables en cantidad y opción de omitir puertas.
- L/diagonal: piso entre laterales, fajas verticales o sin techo, fondo
  superpuesto o sin fondo; seis patas esquemáticas cuando se elige esa base.
- Sin mecanismos extraíbles. Se admiten manijas exteriores o sin manija.
- Sin golas ni zócalos compartidos con tramos rectos. No se admiten ajustes
  individuales de piezas en estos modelos; usar sus campos de medidas.

Pisos y estantes en L/diagonal tienen contorno real, también en la vista 3D.
El despiece indica la envolvente rectangular y los vértices XY del corte;
la envolvente no es el contorno final de la pieza. Definir los cantos del
perímetro irregular en taller. Revisar apertura y holgura con muebles vecinos.
Las colisiones consideran el vacío de la L y los frentes girados. No se calcula
la separación entre frentes que se encuentran en planos distintos.
Los perfiles guardan las nuevas configuraciones completas.

## Instalación y verificación
Instalar el RBZ desde el Administrador de extensiones y reiniciar SketchUp.
Pasan las pruebas de versiones 0.22–0.26, plantillas, detalles, aperturas
verticales, vínculos y soportes. Se verificaron 16 combinaciones de esquineros,
las puertas apiladas, exportación y perfiles. La interfaz se probó con DOM
simulado. No se ejecutó esta versión dentro de SketchUp en este entorno.
