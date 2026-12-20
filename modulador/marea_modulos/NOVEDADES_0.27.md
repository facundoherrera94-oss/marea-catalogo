# Marea Módulos 0.27.0

## Instalar y probar
Instalar el RBZ desde el Administrador de extensiones y reiniciar SketchUp.
Probar primero en una copia del modelo. Las piezas ya dibujadas no cambian por
instalar: usar Editar módulo → Actualizar para aplicar el nuevo agrupamiento.
Regenerar luego la lista de OpenCutList. Los largos manuales de módulos antiguos
se conservan al abrirlos; activar Automática cuando se quiera usar la nueva regla.

## Correderas automáticas y compra por pares
En Frentes y herrajes, activar «Elegir corredera automáticamente».
El motor elige la mayor entre 250, 300, 350, 400, 450 y 500 mm que cabe en la
profundidad útil, descontando frente, fondo, luz de montaje y reserva trasera.
La reserva inicial es 30 mm; puede cambiarse a 20 mm en Holguras del cajón.
Ejemplo con frente de 18, luz 2 y fondo 3: profundidad TOTAL 500 y reserva 20
admite corredera 450; con reserva 30 admite 400. No se confunde profundidad total
con profundidad libre del casco. Detrás de Classic y dentro de espacios se
calcula con el espacio realmente disponible. Si no entra 250, se informa el error.
Desactivar Automática permite fijar otro largo, siempre sujeto a control de ajuste.
La vista previa muestra el largo elegido para cada cajón.

En OpenCutList los dos laterales comparten definición y material; se configura
«instancias por pieza» en 2. La cantidad es la de pares. Mantener ambos laterales
visibles y seleccionar el módulo completo al generar la lista. Una selección
de una única corredera se redondea al par comercial según OpenCutList.
Las definiciones se comparten entre módulos equivalentes para sumar cantidades.

## Kit Classic y etiquetas
El sistema corredizo Euro Classic pasa a ser un componente de compra completo,
con guías, manijas, felpas, ruedas, patines y retenes agrupados. Para tres hojas
la referencia indica el kit base más un CLH. Los perfiles ya no se compran otra
vez como piezas sueltas. La descripción conserva sus largos de corte. Revisar
el contenido real del kit comercial. Configuraciones geométricas distintas
pueden aparecer en filas distintas con la misma referencia comercial.
Las hojas de melamina siguen siendo placas independientes para el despiece.
Los accesorios móviles acompañan la apertura del sistema.

Las etiquetas de SketchUp se agrupan en carpetas:
01 Placas, 02 Frentes, 03 Herrajes, 04 Mesadas y 05 Tornillería.
El comando «Organizar etiquetas Marea» ordena las etiquetas existentes de Marea.
También se agregan categorías a las etiquetas de piezas de OpenCutList.
La geometría cruda queda en Sin etiqueta; cada componente lleva su categoría.

## Tapa dentro del alto total
En Estructura: seleccionar Dos fajas horizontales y activar Tapa adicional.
Se configura espesor, material y vuelo frontal/lateral; el fondo no lleva vuelo.
El casco y sus frentes se recalculan descontando el espesor de tapa del alto total.
Ejemplo: alto total 800, tapa 18 → casco hasta 782 y tapa hasta 800 mm.
Se incluyen tornillos de fijación desde abajo, con largo comercial limitado para
no atravesar la cara superior. No hay perforaciones en la cara vista.
Esta tapa individual admite módulos rectos con fajas horizontales.

## Mesada de conjunto, alzadas y zócalos
1. Seleccionar los módulos de apoyo completos.
2. Usar «Mesada de conjunto» en la barra o menú Marea.
3. Elegir espesor, material y vuelos.
4. Agregar alzada posterior y/o zócalos inferiores faltantes si se necesitan.
5. Revisar la planta y crear.

La mesada agrega su espesor SOBRE la altura de los módulos (a diferencia de la
tapa individual). Requiere apoyos a la misma altura; admite un conjunto continuo
recto, L o U con giros de 90°, incluidos esquineros en L y ciegos. No admite aún
esquinero diagonal ni módulos con tapa individual. Para tramos separados crear
mesadas separadas. No rellena el vacío central de una U.
Alzadas sobre los bordes posteriores expuestos. Los zócalos inferiores se generan
por tramo/módulo con patas; no duplica los zócalos individuales ya existentes.
Si existe un zócalo corrido vinculado, dejar desactivada la opción inferior.
En esquineros usar su zócalo individual. No agrega retornos laterales automáticos.
La mesada tiene contorno real, pero el despiece muestra envolvente y coordenadas;
no es un optimizador de piedra ni define juntas, refuerzos o método de fabricación.
Al mover/redimensionar apoyos, seleccionar la mesada y actualizarla. El despiece
avisa y bloquea una mesada desactualizada respecto de sus apoyos.

## Bacha con calado vinculado
En Mesada de conjunto, activar bacha y configurar por separado las medidas
exteriores de la bacha, profundidad de cuba, ancho/profundidad/radio del CALADO,
posición del centro y giro 0°/90°. Usar la plantilla del fabricante.
El hueco es pasante y respeta el margen mínimo configurable respecto del contorno.
Se avisa si la cuba invade placas de los muebles; no se modifican los cascos.

Para moverla, seleccionar la mesada completa y usar «Ubicar / mover bacha».
El cursor muestra el hueco verde o rojo; un clic en una ubicación válida coloca
la bacha y reconstruye la mesada, cerrando el hueco anterior en la misma operación.
Esc cancela; Deshacer revierte el cambio. También se puede editar X/Y en el diálogo.
La actualización automática corresponde a ESTA herramienta. Mover directamente
la geometría interior con Mover de SketchUp no recalcula el hueco; el despiece
detecta esos desplazamientos y exige regenerar. No se instalan observadores que
modifiquen la geometría durante las transacciones nativas de SketchUp.
Desactivar la bacha desde el diálogo elimina la bacha y cierra la perforación.
Una bacha por mesada; modelo esquemático de apoyo superior, sin grifería ni desagüe.

## Tornillería
Opción independiente en Frentes y herrajes. Se estiman encuentros ortogonales
entre placas del casco, fajas, separadores, bauleras y fondos; también cajas y
fijación interior de frentes de cajones. Fondos finos de mueble: 3 × 16 mm.
Diámetro y largo de unión configurables (inicial 4 × 50), separación máxima y
retiro de extremos configurables. Tapa y frentes usan largos limitados para no
atravesar la cara vista. Se agrupan por referencia en OpenCutList y en el despiece.
Los tornillos de cajones acompañan su apertura.
Es una estimación para armado atornillado, sin taladros ni verificación de
resistencia. No incluye tornillos de bisagras, correderas, patas, otros herrajes,
fondos finos de cajón, estantes regulables ni uniones de piezas con contorno/giradas.
Revisar uniones, pretaladro y material real antes de fabricar.

## Verificación
Pruebas 0.22–0.27, plantillas, detalles, aperturas verticales, vínculos, soportes,
ubicación, imán y redimensionado aprobadas. Pruebas de interfaz con DOM simulado
y del adaptador de agrupamiento con API simulada: definición compartida entre
módulos, dos instancias por par, kit sin subcomponentes contables y carpetas.
No se ejecutó SketchUp/OpenCutList real en este entorno: verificar visualmente
la primera generación y su lista antes de usarla para fabricación.
