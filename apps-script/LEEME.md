# MAREA Drive: guardado gratis en tu Google Drive

Este programa (`Codigo.gs`) corre en tu propia cuenta de Google, gratis, y guarda
los datos de MAREA Control en la carpeta **MAREA Datos** de tu Drive:

- `marea-datos.json`: tus datos actuales.
- `Respaldos/`: una copia automática por día (se guardan 90 días).
- `Fotos/` y `Adjuntos/`: lo que subas desde la app.
- Los movimientos nuevos se copian a la hoja **Movimientos** de la planilla "Control Marea (nuevo)".

## Antes de empezar: pasar la planilla a la cuenta de MAREA

Todo (planilla, datos y respaldos) queda en la cuenta de Google de MAREA, no en la personal.

1. Con tu cuenta personal, abrí la planilla **Control Marea (nuevo)** → **Compartir** → agregá el email de MAREA como **Editor** → Enviar.
2. En ese mismo cuadro de Compartir, al lado del email de MAREA, elegí **Transferir la propiedad** y confirmá.
3. Entrá al Gmail de MAREA y aceptá la transferencia (llega un email; tocá **Aceptar**).
   La planilla sigue siendo la misma (mismo enlace), solo cambia de dueño.

## Instalación (una sola vez, unos 5 minutos)

Hacé todos estos pasos con la cuenta de MAREA. Lo más fácil es abrir una **ventana de incógnito**
(Ctrl+Shift+N) y entrar ahí solo con la cuenta de MAREA, así Google no mezcla las dos cuentas.

1. Entrá a https://script.google.com con la cuenta de MAREA y tocá **Nuevo proyecto**.
2. Borrá lo que aparece escrito y pegá todo el contenido de `Codigo.gs`. Arriba, cambiá el nombre a **MAREA Drive** y guardá (ícono de disquete).
3. Tocá **Implementar → Nueva implementación**. En el engranaje elegí **Aplicación web**.
   - Ejecutar como: **Yo**
   - Quién tiene acceso: **Cualquier persona**
   Tocá **Implementar** y después **Autorizar acceso**. Elegí tu cuenta. Si aparece "Google no verificó esta app",
   tocá **Configuración avanzada → Ir a MAREA Drive** y luego **Permitir** (es tu propio programa).
   Fijate que arriba diga el email de MAREA, no el personal.
4. Volvé al editor. Arriba, en la lista de funciones, elegí **configurar** y tocá **▶ Ejecutar**.
5. Abrí el Drive de MAREA: en la carpeta **MAREA Datos** está el documento **ABRIR MAREA**. Tocá el enlace que tiene,
   en cada computadora o celular donde quieras usar MAREA.

Nadie más puede entrar sin ese enlace: no lo compartas.

## Actualizar el programa (cuando haya una versión nueva)

1. Abrí el proyecto **MAREA Drive** en https://script.google.com con la cuenta de MAREA.
2. En `Código.gs`: **Ctrl+A** y pegá el código nuevo encima. Guardá.
3. **Implementar → Gestionar implementaciones → ✏️**. En "Versión" elegí **Nueva versión** → **Implementar**.
   La dirección no cambia.
4. En la lista de funciones elegí **configurar** y tocá **▶ Ejecutar**. Si Google pide permisos nuevos, aceptalos.

## Catálogo central

Está en la página MAREA, botón **Catálogo central** (o agregando `catalogo/` a la dirección).
La primera vez: en el sitio anterior, Catálogo central → **Exportar → Artículos en JSON**;
en el catálogo nuevo → **Importar respaldo** y elegí ese archivo.
Los precios con enlace a Roberto Gentile y "Actualizar el precio solo" marcado se actualizan todos los días a la mañana.
