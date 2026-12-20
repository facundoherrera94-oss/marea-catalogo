# Marea Módulos 0.28.0 · Asistente guiado

## Uso
Instalar el RBZ desde el Administrador de extensiones y reiniciar SketchUp.
Nuevo módulo y Editar módulo usan el mismo recorrido:
1. Tipo de mueble: categoría, configuración inicial, perfiles o muebles guardados.
2. Medidas exteriores y espesores.
3. Estructura, apoyo, tapa y configuración de esquinero cuando corresponda.
4. Distribución interior: columnas, espacios, estantes y cajones.
5. Frentes, manijas, correderas y tornillería.
6. Materiales y terminaciones; cantos por pieza y ajustes individuales desplegables.
7. Revisión final: resumen, accesos Cambiar, comprobación geométrica y avisos.

Continuar valida la etapa y habilita la siguiente. Atrás y los pasos ya
habilitados permiten volver sin perder datos. Al cambiar una etapa anterior,
se invalidan sus comprobaciones y las siguientes: recorrerlas otra vez.
Crear / Actualizar solo aparece al final y queda habilitado tras comprobar
el diseño vigente. Las respuestas de cálculos anteriores no habilitan datos nuevos.
Los avisos de revisión se muestran; los errores geométricos impiden generar.
Al elegir una nueva configuración del desplegable, aplicarla antes de continuar.
Aplicar un perfil o plantilla reinicia el recorrido con sus valores cargados.

La vista previa y las medidas finales de frentes permanecen disponibles. Los
controles para modificar el alzado se habilitan en Distribución interior.
El zócalo independiente omite Interior y Frentes. El esquinero omite Interior,
porque sus estantes y forma se configuran en Estructura. No se borran opciones.
Para volver a comprobar el último paso, usar Comprobar nuevamente.

Mesada de conjunto tiene cuatro etapas: Mesada, Alzadas y zócalos, Bacha y
Revisión. La planta se comprueba al llegar al último paso; modificar un paso
anterior exige recorrer nuevamente los siguientes antes de crear.

## Alcance
Esta versión reorganiza el uso; conserva el motor de piezas, perfiles, kits,
tapas, tornillería y mesadas de 0.27. No cambia automáticamente los módulos
existentes ni instala licencias, pagos, actualizaciones automáticas o protección
del código. Es una base de experiencia de uso para futuras pruebas comerciales.
El asistente conserva los datos mientras la ventana está abierta; no agrega
recuperación de borradores después de cerrar. Usar perfiles/plantillas para guardar.

## Verificación
Pruebas de etapas y variantes en Ruby; pruebas de interfaz con DOM simulado:
orden, bloqueo de saltos, errores, revisión final, retorno, invalidación de pasos,
respuestas obsoletas, edición y recorrido de mesadas. Pruebas de regresión del
motor 0.22–0.28. No se ejecutó esta versión en SketchUp/OpenCutList real.
