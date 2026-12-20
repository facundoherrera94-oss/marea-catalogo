# Marea Módulos 0.25.0

## Corrección de L superior
La L moderna de melamina y su calado llegan al borde superior real del casco,
en lugar de terminar en la cota del frente (que deja luz perimetral).
Cuando hay un techo sobre la gola se respeta su cara inferior.
No cambia la separación entre frentes. Se conserva la altura total configurable
medida desde el nuevo remate superior. Si no alcanza para agarre y espesor,
se informa la altura mínima necesaria.
Esta corrección se basó en la descripción del borde flotante; no se recibió fotografía.
Regenerar los módulos/corridas existentes para aplicar el nuevo cálculo.

## Perfiles completos
Guardar y aplicar incluye toda la configuración: nombre, medidas, distribución,
estructura, materiales, herrajes, cantos individuales y ajustes de piezas.
Usar al iniciar carga esa configuración completa en módulos nuevos.
Editar un módulo existente sigue cargando los datos de ese módulo.
Los perfiles anteriores recuperan la configuración que efectivamente tenían guardada.

## Herrajes agrupados
El HTML y CSV muestran un total por herraje equivalente.
Bisagras y accesorios: unidades; correderas: pares izquierda + derecha del mismo
módulo, marca y longitud. Las sueltas sin pareja quedan identificadas.
Pistones comunes e inversos se separan por tipo y marca, sin inventar fuerza nominal.
Las manijas iguales en distinta orientación se agrupan como un mismo producto.
Los perfiles cortados conservan la longitud de corte al agrupar.

## Avisos para fabricación
El panel muestra mensajes con piezas afectadas y sugerencias de corrección.
- Cruces entre placas: distingue material y vacío de calados; bloquea generación
  y despiece cuando detecta una interferencia geométrica.
- Cajas bajas: altura útil aproximada menor de 60 mm dispara revisión; menor de
  35 mm se considera error geométrico, además de controles previos del generador.
- Correderas: reserva de profundidad y exceso sobre fondo interior.
- Calados: profundidad remanente menor a max(60 mm, tres espesores) o franjas
  menores a dos espesores se señalan para revisión.
Estos son umbrales heurísticos de revisión, no una verificación de resistencia.
No evalúa cargas, fijaciones, herrajes reales ni interferencias al abrir con el ambiente.
Los avisos también se incluyen en el despiece; los errores impiden exportarlo.

## Frentes siempre disponibles
Tabla de ancho, alto y separación con el vecino derecho/superior, después de golas
 y ajustes. Disponible en todas las pestañas y tanto en frente como en 3D.
El guion indica ausencia de vecino en el mismo plano. No confundir solape de
corredizas con separación libre. Los datos se borran al recalcular o ante un error.
Completar espacio también informa medidas y avisos antes de generar.

## Verificación
Pasan las pruebas 0.22, 0.23 actualizada al comportamiento de perfiles completos,
0.24 y 0.25, vínculos compartidos, plantillas, detalles, imán y aperturas verticales.
Verificados 36 casos combinando tipos de gola, tapas y distribuciones sin falsos
cruces. Probada la interfaz con DOM simulado: carga de perfiles, medidas visibles,
cambio de pestaña/vista e invalidación de datos obsoletos.
Falta la validación visual y funcional en SketchUp y contrastar la foto del usuario.
Las limitaciones de pruebas antiguas de 0.23 continúan documentadas allí.
