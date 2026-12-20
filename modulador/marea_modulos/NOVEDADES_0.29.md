# Marea Módulos 0.29.0

## Estructura y apoyo
- Un solo bloque Acceso rápido: fondo, parte superior, piso, apoyo y tapa. Se reutilizan los controles originales, sin valores duplicados.
- Tapa activa las fajas horizontales; espesor, material y vuelo aparecen solo al activarla. Un resumen muestra cómo se descuenta del alto total.
- Cambiar a otro tipo de techo desactiva la tapa adicional. Los valores de tapa se conservan para volver a usarla.
- Retiros, laterales, patas y zócalos se reúnen en Ajustes de casco, patas y zócalos. Forma del módulo se despliega para esquineros.

## Tapa desde la barra Marea
Seleccionar un módulo recto y pulsar Tapa individual. Indicar espesor, material y vuelo. Prepara fajas horizontales y regenera manteniendo el alto total y la ubicación. Usa la validación de fabricación y la confirmación habitual de regeneración; las ediciones manuales internas se reemplazan. Ctrl+Z deshace. También permite editar una tapa existente. Para quitarla, abrir Editar módulo y desmarcar Tapa en el paso 3.

No admite esquineros, zócalos independientes ni frentes Classic. La mesada de conjunto conserva su comando separado.

## Imán directo
- Automático es el modo inicial. Señalar una cara muestra el contorno azul; un clic coloca.
- Costados de grupos/componentes verticales: detecta izquierda/derecha/frente/fondo según sus ejes, alinea bases y borde inicial. Respeta destinos girados alrededor de Z.
- Cara superior/inferior: apoya la base o el techo en el plano y centra el módulo en el punto señalado.
- Cara vertical libre: se orienta contra la cara, conservando la altura inicial.
- Ajustes de precisión: grupo completo o componente interno, orientación, giro, alineación y separaciones. Los modos manuales siguen disponibles.
- Elegir Fijar destino y revisar conserva el flujo de dos pasos. Mover libremente sigue disponible. Esc cancela y Ctrl+Z deshace.

Las caras inclinadas no se aceptan automáticamente. El destino se toma por su envolvente para alinear costados; formas curvas o irregulares pueden dejar espacios. No detecta colisiones con terceros ni crea vínculos permanentes. Solo mueve módulos Marea rígidos, verticales, sin escalar ni reflejar.

## Validación
Pruebas de cálculo de contacto/alineación, detección de caras con destinos girados, confirmación directa o revisada, protección de cambios del destino/origen, pasos del asistente, datos guardados y controles únicos. Regresiones de tapa, herrajes y mesada. API de SketchUp simulada y DOM sin renderizado; falta comprobar interacción visual en SketchUp 2025 real y OpenCutList.
