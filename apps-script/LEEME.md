# MAREA Drive: guardado gratis en tu Google Drive

Este programa (`Codigo.gs`) corre en tu propia cuenta de Google, gratis, y guarda
los datos de MAREA Control en la carpeta **MAREA Datos** de tu Drive:

- `marea-datos.json`: tus datos actuales.
- `Respaldos/`: una copia automática por día (se guardan 90 días).
- `Fotos/` y `Adjuntos/`: lo que subas desde la app.
- Los movimientos nuevos se copian a la hoja **Movimientos** de la planilla "Control Marea (nuevo)".

## Instalación (una sola vez, unos 5 minutos)

1. Entrá a https://script.google.com con la cuenta de Google donde está tu planilla y tocá **Nuevo proyecto**.
2. Borrá lo que aparece escrito y pegá todo el contenido de `Codigo.gs`. Arriba, cambiá el nombre a **MAREA Drive** y guardá (ícono de disquete).
3. Tocá **Implementar → Nueva implementación**. En el engranaje elegí **Aplicación web**.
   - Ejecutar como: **Yo**
   - Quién tiene acceso: **Cualquier persona**
   Tocá **Implementar** y después **Autorizar acceso**. Elegí tu cuenta. Si aparece "Google no verificó esta app",
   tocá **Configuración avanzada → Ir a MAREA Drive** y luego **Permitir** (es tu propio programa).
4. Volvé al editor. Arriba, en la lista de funciones, elegí **configurar** y tocá **▶ Ejecutar**.
5. Abrí tu Drive: en la carpeta **MAREA Datos** está el documento **ABRIR MAREA**. Tocá el enlace que tiene,
   en cada computadora o celular donde quieras usar MAREA.

Nadie más puede entrar sin ese enlace: no lo compartas.
