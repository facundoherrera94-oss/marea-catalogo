# Marea Módulos 0.31.0 · Materiales en conjunto

Seleccionar uno o varios muebles/zócalos Marea en el nivel principal de SketchUp. Barra Marea o Extensiones → Materiales en conjunto. Marcar estructura/interiores, frentes/zócalos y/o tapas individuales existentes. Escribir el material o elegir un nombre Marea ya presente. Ver cambios muestra los valores anteriores/nuevos y avisos de fabricación. Aceptar la regeneración y aplicar; Ctrl+Z deshace el lote completo.

Las opciones desmarcadas se conservan. Los módulos sin cambios aplicables no se regeneran. La tapa no se crea si no existe. Los zócalos independientes usan el material de frentes; las piezas que heredan estructura/frentes (incluida la L de melamina) siguen la configuración normal del generador.

El alcance es la selección original al abrir, aunque luego se cambie la selección en SketchUp. Cerrar y abrir para elegir otro conjunto. Una fuente eliminada, bloqueada, movida o con parámetros/definición cambiados impide aplicar.

Se conservan medidas, distribución, ubicación y orientación configuradas. Se regeneran las piezas internas: se pierden ediciones manuales y los frentes quedan cerrados. Las copias no seleccionadas mantienen sus definiciones. El lote se valida antes de iniciar y se aborta completo si falla la generación.

Mesadas y piezas corridas no se recolorean ni regeneran desde este comando. El resumen muestra las vinculadas; los cambios de parámetros dejan sus huellas desactualizadas. Usar Revisión del proyecto y sus comandos específicos después del lote.

Se reutilizan materiales con prefijo Marea | Placa |. Un nombre nuevo genera un material de color simple: no descarga texturas, no consulta precios, no establece veta ni cambia el material de canto. El nombre de un material externo al esquema Marea no importa automáticamente su textura.

No admite interiores insertados, mesadas o corridas como selección directa, ni módulos escalados, reflejados o inclinados. La operación no iguala dimensiones ni alinea módulos.

Pruebas: preparación sin mutación, alcance por campo, medidas, tapas, nombres inválidos, operación única y aborto ante fallo (API simulada), respuesta antigua y aceptación en DOM; regresiones 0.27–0.30. Pendiente validación visual en SketchUp 2025 y OpenCutList real.
