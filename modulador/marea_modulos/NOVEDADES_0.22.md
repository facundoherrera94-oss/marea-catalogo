# Marea · Módulos 0.22.0

## Valores iniciales

- Fondo general: 3 mm superpuesto.
- Cajón/corredera: 500 mm; fondo de cajón: 3 mm. El motor avisa si no entra en la profundidad elegida.
- Bajo mesada: fajas verticales, patas plásticas a 105 mm y zócalo frontal. Cantidad automática: 4 hasta 800 mm inclusive, 6 para mayor ancho.
- Alacena: módulo completo, fondo de 3 mm embutido, suspendido, dos escuadras aleteadas como accesorios. La cantidad de escuadras es editable. Representación esquemática sin especificación de capacidad de carga.
- Columna de cocina: módulo completo y patas a 105 mm; mismo criterio automático 4/6.
- Placard: módulo cerrado con Euro Classic como configuración inicial principal; también se ofrece una configuración batiente. Baulera y barrales aparecen solo en Placard. Cambiar a otra categoría desactiva baulera y barrales.
- Nuevos módulos libres: profundidad inicial 580 mm para permitir cajones de 500 mm con holguras. Placard inicial: profundidad 650 mm para dejar lugar al sistema corredizo.

Los valores por tipo se aplican con Tipo de trabajo → Configuración inicial → Aplicar configuración inicial. Elegir una categoría no reemplaza por sí solo todo el mueble. Las medidas y opciones guardadas en módulos y plantillas anteriores se conservan al cargarlos. Desactivar Patas automáticas permite elegir la cantidad manualmente.

## Manijas y golas

Cuatro opciones principales: Sin manija, Manija exterior, Gola Grupo Euro y Gola de melamina en L. Los módulos que utilizan una opción anterior siguen cargándola bajo Configuración anterior.

Gola Euro: GS arriba y GM en niveles intermedios. Se emplean las envolventes de los esquemas oficiales (GS 71,8 × 26 mm; GM 72,8 × 26 mm). Sección simplificada, sin radios exactos ni felpa. Largo máximo por perfil: 3000 mm. Los perfiles se computan como accesorios con su código y largo de corte.

Gola de melamina: base horizontal más faja posterior, en material de estructura o frentes. Luz de agarre inicial 25 mm, editable (incluye sugerencia de 30 mm). Las dos piezas aparecen como placas en OpenCutList. Su encastre se modifica desde las opciones de gola; no mediante ajustes aislados de esas placas.

Ambas admiten:
- Entre laterales: recorrido interior, sin calar los laterales exteriores.
- De punta a punta: recorrido exterior y calados reales en los laterales. Los frentes de la fila deben cubrir todo el ancho del módulo y estar alineados.

Se comparte una gola entre frentes alineados, evitando duplicarla por puerta. Las divisiones interiores que la gola atraviesa también se calan. Las fajas delanteras se retiran detrás de la gola. Las cajas se ajustan para dejar paso; si un estante o separador cruza el perfil, se avisa en lugar de superponerlo.

Los calados son rectangulares según la envolvente, abiertos hacia el frente. Cada lateral permanece como un único componente de placa, con sus ejes para OpenCutList. Las tolerancias y radios de fresado se verifican con el perfil real: no son archivos CNC ni instrucciones de mecanizado certificadas.

La luz de agarre se descuenta de los frentes. Por ejemplo, una altura configurada de 150 mm con reserva de 35 mm da un frente final de 115 mm si no interviene otro límite. La vista muestra la medida final resultante. Las corredizas Classic conservan sus manijas propias.

## Cotas interiores

En Frente editable, activar Cotas muestra:
- Luces verticales libres entre estantes, considerando sus posiciones actuales.
- Ancho y alto finales de los frentes de cajón, después de reservar golas.
- Medidas exteriores y dimensiones del espacio seleccionado.

El desplegable Medidas interiores del espacio permite consultar los números cuando el mueble tiene muchos huecos y no entran todas las etiquetas en el dibujo. Los límites del casco se basan en la distribución nominal; revisar ajustes manuales de laterales, techo o piso.

## Instalación y verificación

Instalar Marea_Modulos_0.22.0.rbz en el Administrador de extensiones y reiniciar SketchUp.
Probado: compilación Ruby; nuevos valores; límites 800/801 mm de patas; escuadras; golas Euro y melamina, entre laterales y de punta a punta, con techo o fajas, puertas o cajones; calados de divisiones; cotas de estantes desplazados; cubiertero de 150 mm con fajas; interfaz con cálculo Ruby real y cambios de categoría.
No se ejecutó SketchUp nativo en este entorno. Falta comprobar la instalación, el HtmlDialog y los nuevos contornos calados con OpenCutList en SketchUp 2025 sobre Windows.

Referencias técnicas oficiales consultadas:
https://www.grupoeurosa.com/ar/producto/gs
https://www.grupoeurosa.com/ar/producto/gm
https://admin.grupoeurosa.com/wp-content/uploads/2025/05/ESQ_GS_01.webp
https://admin.grupoeurosa.com/wp-content/uploads/2025/05/ESQ_GM_01.webp
