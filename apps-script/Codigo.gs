/**
 * MAREA Control · guardado en Google Drive
 *
 * Este programa corre en la cuenta de Google de MAREA (gratis) y guarda todos
 * los datos de MAREA Control en la carpeta "MAREA Datos" de su Drive:
 *   - marea-datos.json      → la versión actual de todos los datos
 *   - Respaldos/            → una copia por día (se guardan los últimos 90 días)
 *   - Fotos/ y Adjuntos/    → fotos y archivos cargados desde la app
 * Los movimientos nuevos se copian a la hoja "Movimientos" de la planilla.
 *   - marea-catalogo.json   → el Catálogo central (artículos, precios e historial)
 * Los precios con enlace a Roberto Gentile se actualizan solos todos los días.
 *
 * Instalación (una sola vez): ver LEEME.md en esta misma carpeta.
 */

// Dirección de la página publicada (se usa para armar el enlace de acceso).
const SITIO = 'https://facundoherrera94-oss.github.io/marea-catalogo/';
// Planilla donde se copian los movimientos.
const PLANILLA_ID = '1ZIl5Yj_9_6tbCwVhBWNhJ9u66dFo3tUzmc19iiDtSUw';
const HOJA_MOVIMIENTOS = 'Movimientos';
const DIAS_DE_RESPALDO = 90;

const props = PropertiesService.getScriptProperties();

/** Ejecutar una vez desde el editor (botón ▶ Ejecutar) después de implementar. */
function configurar() {
  const carpeta = carpetaPrincipal_();
  sub_('Respaldos'); sub_('Fotos'); sub_('Adjuntos');
  if (!props.getProperty('CLAVE')) props.setProperty('CLAVE', Utilities.getUuid().replace(/-/g, '') + Utilities.getUuid().replace(/-/g, ''));
  if (!props.getProperty('DESDE')) props.setProperty('DESDE', new Date().toISOString());
  const corregidas = corregirFechas(); // arregla fechas corridas un día en la hoja Movimientos
  rellenarDetalles(); // detalle vacío → categoría, y actualiza la Vista Simple
  // Respaldo diario aunque nadie abra la app.
  if (!ScriptApp.getProjectTriggers().some(t => t.getHandlerFunction() === 'respaldoDiario')) {
    ScriptApp.newTrigger('respaldoDiario').timeBased().everyDays(1).atHour(3).create();
  }
  if (!ScriptApp.getProjectTriggers().some(t => t.getHandlerFunction() === 'preciosDiarios')) {
    ScriptApp.newTrigger('preciosDiarios').timeBased().everyDays(1).atHour(7).create();
  }
  UrlFetchApp.fetch('https://www.robertogentile.com.ar/', { muteHttpExceptions: true }); // pide permiso para consultar precios
  const clave = props.getProperty('CLAVE');
  let url = props.getProperty('URL_EXEC') || ScriptApp.getService().getUrl() || '';
  if (!/\/exec$/.test(url)) url = '';
  // Si todavía no se conoce la dirección /exec, el enlace lleva solo la clave y la página la pide.
  const enlace = SITIO + (url ? '#conexion=' + encodeURIComponent(url) + '&clave=' + clave : '#clave=' + clave);
  const nombre = 'ABRIR MAREA (enlace privado, no compartir)';
  const viejos = carpeta.getFilesByName(nombre);
  while (viejos.hasNext()) viejos.next().setTrashed(true);
  const doc = DocumentApp.create(nombre);
  const body = doc.getBody();
  body.appendParagraph('Tu acceso a MAREA Control').setHeading(DocumentApp.ParagraphHeading.HEADING1);
  body.appendParagraph('Tocá este enlace en cada computadora o celular donde quieras usar MAREA. La primera vez queda guardado en ese navegador.');
  body.appendParagraph('Abrir MAREA Control').setLinkUrl(enlace);
  body.appendParagraph('');
  body.appendParagraph('Si alguna vez te pide los datos a mano:');
  body.appendParagraph('Dirección de conexión: ' + (url || 'la "URL de la aplicación web" que aparece en Implementar → Gestionar implementaciones (termina en /exec)'));
  body.appendParagraph('Clave: ' + clave);
  body.appendParagraph('');
  body.appendParagraph('No compartas este documento: quien tenga el enlace puede ver y cambiar tus datos.');
  doc.saveAndClose();
  DriveApp.getFileById(doc.getId()).moveTo(carpeta);
  Logger.log('Listo. Abrí en tu Drive la carpeta "MAREA Datos" y el documento "' + nombre + '".');
  Logger.log('Enlace: ' + enlace);
  Logger.log('Fechas corregidas en Movimientos: ' + corregidas);
}

function doGet(e) { return responder_(() => atender_(e.parameter || {})); }
function doPost(e) { return responder_(() => atender_(JSON.parse(e.postData.contents || '{}'))); }

function responder_(fn) {
  let salida;
  try { salida = fn(); } catch (err) { salida = { status: 500, body: { error: String(err && err.message || err) } }; }
  return ContentService.createTextOutput(JSON.stringify(salida)).setMimeType(ContentService.MimeType.JSON);
}

function atender_(p) {
  try { const u = ScriptApp.getService().getUrl(); if (/\/exec$/.test(u) && props.getProperty('URL_EXEC') !== u) props.setProperty('URL_EXEC', u); } catch (e) {}
  const clave = props.getProperty('CLAVE');
  if (!clave || p.clave !== clave) return { status: 401, body: { error: 'La clave de conexión no es correcta. Volvé a abrir el enlace privado desde tu Drive.' } };
  switch (p.accion) {
    case 'cargar': return cargar_(p);
    case 'guardar': return guardar_(p);
    case 'movimientos': return movimientos_(p.correr === true || p.correr === 'true', p.cola);
    case 'subir': return subir_(p);
    case 'ping': return { status: 200, body: { ok: true } };
    case 'catalogo': return { status: 200, body: { items: leerCatalogo_().items, updatedAt: props.getProperty('CATALOGO') || '' } };
    case 'catalogo_guardar': return guardarArticulo_(p);
    case 'catalogo_importar': return importarCatalogo_(p);
    case 'catalogo_historial': return { status: 200, body: { history: (leerCatalogo_().historial[p.id] || []).slice().reverse() } };
    case 'precios_auto': return { status: 200, body: actualizarPrecios_(Number(p.maximo) || 40) };
  }
  return { status: 400, body: { error: 'Acción desconocida' } };
}

// ───────── datos ─────────
function cargar_(p) {
  const revision = Number(props.getProperty('REVISION') || 0);
  const catalogUpdatedAt = props.getProperty('CATALOGO') || '';
  if (p.revision !== undefined && p.revision !== '' && Number(p.revision) === revision && (p.catalogo || '') === catalogUpdatedAt) {
    return { status: 200, body: { revision, catalogUpdatedAt, sinCambios: true } };
  }
  const archivo = archivoDatos_();
  const data = archivo ? JSON.parse(archivo.getBlob().getDataAsString() || '{}') : {};
  mezclarCatalogo_(data);
  return { status: 200, body: { revision, catalogUpdatedAt, updatedAt: props.getProperty('ACTUALIZADO') || '', data } };
}

function guardar_(p) {
  const lock = LockService.getScriptLock();
  lock.waitLock(20000);
  try {
    const revision = Number(props.getProperty('REVISION') || 0);
    if (Number(p.revision) !== revision) return { status: 409, body: { error: 'Otro dispositivo guardó cambios.', revision } };
    if (!p.data || typeof p.data !== 'object') return { status: 400, body: { error: 'Datos inválidos' } };
    const texto = JSON.stringify(p.data);
    const anterior = archivoDatos_();
    if (anterior && anterior.getBlob().getDataAsString().length > 2000 && texto.length < 200) {
      return { status: 400, body: { error: 'Se evitó guardar una copia vacía encima de tus datos.' } };
    }
    respaldoDelDia_(anterior);
    if (anterior) anterior.setContent(texto);
    else props.setProperty('ARCHIVO', carpetaPrincipal_().createFile('marea-datos.json', texto, 'application/json').getId());
    const nueva = revision + 1, ahora = new Date().toISOString();
    props.setProperties({ REVISION: String(nueva), ACTUALIZADO: ahora });
    return { status: 200, body: { revision: nueva, updatedAt: ahora } };
  } finally { lock.releaseLock(); }
}

function respaldoDiario() { respaldoDelDia_(archivoDatos_()); }

function respaldoDelDia_(archivo) {
  if (!archivo) return;
  const hoy = Utilities.formatDate(new Date(), 'America/Argentina/Buenos_Aires', 'yyyy-MM-dd');
  const carpeta = sub_('Respaldos');
  const nombre = 'Marea_Control_Respaldo_' + hoy + '.json';
  if (carpeta.getFilesByName(nombre).hasNext()) return;
  const data = JSON.parse(archivo.getBlob().getDataAsString() || '{}');
  const respaldo = { tipo: 'marea_control_cloud', version: 1, fecha: new Date().toISOString(), revision: Number(props.getProperty('REVISION') || 0), data };
  carpeta.createFile(nombre, JSON.stringify(respaldo), 'application/json');
  const limite = Date.now() - DIAS_DE_RESPALDO * 86400000;
  const todos = carpeta.getFiles();
  while (todos.hasNext()) { const f = todos.next(); if (f.getDateCreated().getTime() < limite) f.setTrashed(true); }
}

// ───────── movimientos → planilla ─────────
function movimientos_(correr, colaDelNavegador) {
  let cola = [];
  if (Array.isArray(colaDelNavegador)) cola = colaDelNavegador;
  else {
    const archivo = archivoDatos_();
    const data = archivo ? JSON.parse(archivo.getBlob().getDataAsString() || '{}') : {};
    try { cola = JSON.parse(data.marea_movimientos || '[]'); } catch (e) {}
  }
  let hoja;
  try { hoja = SpreadsheetApp.openById(PLANILLA_ID).getSheetByName(HOJA_MOVIMIENTOS); }
  catch (err) { return { status: 500, body: { error: 'No se pudo abrir la planilla "Control Marea (nuevo)" con la cuenta de MAREA: ' + (err.message || err) + '. Revisá que la planilla esté compartida con esa cuenta como Editor.' } }; }
  if (!hoja) return { status: 500, body: { error: 'En la planilla no hay una hoja llamada "' + HOJA_MOVIMIENTOS + '".' } };
  const ultima = hoja.getLastRow();
  const enPlanilla = new Set(ultima > 1 ? hoja.getRange(2, 8, ultima - 1, 1).getValues().map(r => String(r[0])) : []);
  const desde = props.getProperty('DESDE') || '';
  const entries = [], errors = [];
  let nuevos = 0;
  const lock = correr ? LockService.getScriptLock() : null;
  if (lock) lock.waitLock(20000);
  try {
    for (const m of cola) {
      if (!m || !m.id) continue;
      if (enPlanilla.has(String(m.id))) { entries.push({ id: m.id, status: 'confirmed' }); continue; }
      if (!m.creado || m.creado < desde) { entries.push({ id: m.id, status: 'confirmed', warning: 'Cargado antes del cambio a Drive: revisalo a mano en la planilla' }); continue; }
      if (!correr) { entries.push({ id: m.id, status: 'pending' }); continue; }
      try {
        const tipo = String(m.tipo || '').toUpperCase() === 'INGRESO' ? 'Ingreso' : 'Egreso';
        const [a, mes, d] = String(m.fecha).split('-').map(Number);
        const monto = Number(m.monto) || 0;
        // Igual que la app anterior: sin detalle, usa proveedor o categoría (en mayúsculas).
        const detalle = String(m.descripcion || m.proveedor || m.categoria || '').trim().toUpperCase();
        hoja.insertRowBefore(2);
        if (hoja.getLastRow() >= 3) hoja.getRange(3, 1, 1, 9).copyFormatToRange(hoja, 1, 9, 2, 2);
        hoja.getRange(2, 1, 1, 9).setValues([[new Date(a, mes - 1, d, 12), String(m.fecha).slice(0, 7), tipo, m.categoria || '', detalle, m.proveedor || '', monto, m.id,
          JSON.stringify([m.fecha, tipo, m.categoria || '', m.descripcion || '', m.proveedor || '', monto])]]);
        hoja.getRange(2, 2).setNumberFormat('@').setValue(String(m.fecha).slice(0, 7));
        enPlanilla.add(String(m.id));
        nuevos++;
        entries.push({ id: m.id, status: 'confirmed' });
      } catch (err) { errors.push({ id: m.id, error: String(err.message || err) }); }
    }
    if (correr) SpreadsheetApp.flush();
    if (nuevos) {
      try { refrescarVistaSimple_(hoja.getParent()); }
      catch (err) { console.warn('Vista Simple: ' + (err.message || err)); }
    }
  } finally { if (lock) lock.releaseLock(); }
  return { status: 200, body: { entries, errors } };
}

// ───────── fotos y archivos ─────────
function subir_(p) {
  const tipo = p.tipo === 'foto' ? 'Fotos' : 'Adjuntos';
  const bytes = Utilities.base64Decode(p.contenido || '');
  if (bytes.length > 25 * 1024 * 1024) return { status: 413, body: { error: 'El archivo es demasiado grande.' } };
  const nombre = (p.nombre || (tipo === 'Fotos' ? 'foto.jpg' : 'archivo')).replace(/[\\/:*?"<>|]/g, '_');
  const blob = Utilities.newBlob(bytes, p.mime || 'application/octet-stream', Utilities.formatDate(new Date(), 'America/Argentina/Buenos_Aires', 'yyyy-MM-dd HH.mm ') + nombre);
  const f = sub_(tipo).createFile(blob);
  return { status: 200, body: { id: 'drive:' + f.getId() } };
}

// ───────── carpetas ─────────
function carpetaPrincipal_() {
  const id = props.getProperty('CARPETA');
  if (id) { try { const c = DriveApp.getFolderById(id); if (!c.isTrashed()) return c; } catch (e) {} }
  const c = DriveApp.createFolder('MAREA Datos');
  props.setProperty('CARPETA', c.getId());
  return c;
}
function sub_(nombre) {
  const padre = carpetaPrincipal_();
  const it = padre.getFoldersByName(nombre);
  return it.hasNext() ? it.next() : padre.createFolder(nombre);
}
function archivoDatos_() {
  const id = props.getProperty('ARCHIVO');
  if (!id) return null;
  try { const f = DriveApp.getFileById(id); return f.isTrashed() ? null : f; } catch (e) { return null; }
}

// ───────── catálogo central ─────────
function archivoCatalogo_() {
  const id = props.getProperty('ARCHIVO_CATALOGO');
  if (id) { try { const f = DriveApp.getFileById(id); if (!f.isTrashed()) return f; } catch (e) {} }
  return null;
}
function leerCatalogo_() {
  const f = archivoCatalogo_();
  const c = f ? JSON.parse(f.getBlob().getDataAsString() || '{}') : {};
  return { items: c.items || [], historial: c.historial || {} };
}
function escribirCatalogo_(c) {
  const texto = JSON.stringify(c);
  const f = archivoCatalogo_();
  if (f) f.setContent(texto);
  else props.setProperty('ARCHIVO_CATALOGO', carpetaPrincipal_().createFile('marea-catalogo.json', texto, 'application/json').getId());
  props.setProperty('CATALOGO', new Date().toISOString());
}
function anotarPrecio_(c, viejo, nuevo, nota) {
  if (viejo.price === nuevo.price && viejo.currency === nuevo.currency) return;
  (c.historial[nuevo.id] = c.historial[nuevo.id] || []).push({ id: Utilities.getUuid(), old_price: viejo.price ?? null, new_price: nuevo.price ?? null,
    old_currency: viejo.currency || 'ARS', currency: nuevo.currency || 'ARS', changed_at: new Date().toISOString(), note: nota });
}
const CAMPOS_ = ['code','name','category','description','brand','material','color','dimensions','presentation','unit','price','currency','tax','supplier','url','notes','favorite','archived','autoPrice','priceFactor'];

function guardarArticulo_(p) {
  const lock = LockService.getScriptLock(); lock.waitLock(20000);
  try {
    const c = leerCatalogo_(), entrada = p.item || {}, ahora = new Date().toISOString();
    if (!String(entrada.name || '').trim()) return { status: 400, body: { error: 'Falta el nombre del artículo.' } };
    let item = entrada.id ? c.items.find(i => i.id === entrada.id) : null;
    const code = String(entrada.code || '').trim();
    if (code && c.items.some(i => i.code === code && i.id !== entrada.id)) return { status: 409, body: { error: 'Ya existe otro artículo con el código ' + code + '.' } };
    const antes = item ? Object.assign({}, item) : { price: null, currency: 'ARS' };
    if (!item) { item = { id: Utilities.getUuid(), createdAt: ahora, revision: 0, verifiedAt: null }; c.items.push(item); }
    CAMPOS_.forEach(k => { if (entrada[k] !== undefined) item[k] = entrada[k]; });
    if (item.price !== null && item.price !== '' && item.price !== undefined) item.price = Math.round(Number(item.price) * 100) / 100; else item.price = null;
    if (!item.code) item.code = 'MA-' + item.id.slice(0, 8).toUpperCase();
    item.currency = item.currency || 'ARS';
    item.revision = (item.revision || 0) + 1; item.updatedAt = ahora;
    if (p.verify || antes.price !== item.price) item.verifiedAt = ahora;
    if (antes.price !== item.price) item.priceSource = 'manual';
    anotarPrecio_(c, antes, item, 'Cambio manual');
    escribirCatalogo_(c);
    return { status: 200, body: { item } };
  } finally { lock.releaseLock(); }
}

function importarCatalogo_(p) {
  const lock = LockService.getScriptLock(); lock.waitLock(20000);
  try {
    const nuevos = p.items || [];
    if (!Array.isArray(nuevos) || !nuevos.length) return { status: 400, body: { error: 'El archivo no tiene artículos.' } };
    const c = leerCatalogo_();
    if (c.items.length) respaldoCatalogo_(c);
    const porId = new Map(c.items.map(i => [i.id, i]));
    nuevos.forEach(n => { if (n && n.id && n.name) porId.set(n.id, Object.assign(porId.get(n.id) || {}, n)); });
    c.items = Array.from(porId.values());
    if (p.historial) Object.keys(p.historial).forEach(k => { c.historial[k] = p.historial[k]; });
    escribirCatalogo_(c);
    return { status: 200, body: { cantidad: c.items.length } };
  } finally { lock.releaseLock(); }
}
function respaldoCatalogo_(c) {
  const hoy = Utilities.formatDate(new Date(), 'America/Argentina/Buenos_Aires', 'yyyy-MM-dd');
  const carpeta = sub_('Respaldos'), nombre = 'Marea_Catalogo_' + hoy + '.json';
  if (!carpeta.getFilesByName(nombre).hasNext()) carpeta.createFile(nombre, JSON.stringify({ format: 'marea-central-v1', exportedAt: new Date().toISOString(), items: c.items, historial: c.historial }), 'application/json');
}

// Lleva los artículos del catálogo central a la lista que usa el presupuestador (marea_catalogo).
function mezclarCatalogo_(data) {
  const c = leerCatalogo_();
  if (!c.items.length) return;
  let lista = [];
  try { lista = JSON.parse(data.marea_catalogo || '[]'); } catch (e) {}
  const porCentral = new Map(lista.filter(x => x.centralId).map(x => [x.centralId, x]));
  c.items.forEach(i => {
    let x = porCentral.get(i.id);
    if (!x) {
      if (i.archived) return;
      x = { cod: i.code, tipo: i.category === 'Herrajes' ? 'HRJ' : 'MAT', actualizacion_automatica: false, centralId: i.id };
      lista.push(x);
    }
    if (x.precio !== (i.price ?? 0)) x.act = Date.now();
    Object.assign(x, { cod: i.code, nombre: i.name, precio: i.price ?? 0, link: i.url || '', proveedor: i.supplier || '', unidad: i.unit || '',
      presentacion: i.presentation || '', moneda: i.currency || 'ARS', centralCode: i.code, centralArchivado: !!i.archived,
      centralRevision: i.revision || 0, centralVerificado: i.verifiedAt || null });
  });
  data.marea_catalogo = JSON.stringify(lista);
}

// ───────── precios automáticos (Roberto Gentile) ─────────
function preciosDiarios() { actualizarPrecios_(200); }

function precioDePagina_(html) {
  const prod = html.indexOf('"@type":"Product"');
  const desde = prod >= 0 ? html.slice(prod) : html;
  let m = desde.match(/"price":"?([0-9]+(?:\.[0-9]+)?)/);
  if (m) return Number(m[1]);
  m = html.match(/<p class="price">[\s\S]{0,400}?([0-9][0-9.,]*)<\/bdi>/);
  if (m) return Number(m[1].replace(/,/g, ''));
  return null;
}

function actualizarPrecios_(maximo) {
  const lock = LockService.getScriptLock(); lock.waitLock(20000);
  try {
    const c = leerCatalogo_(), hoy = new Date().toISOString().slice(0, 10);
    const pendientes = c.items.filter(i => i.autoPrice && !i.archived && /^https?:\/\//.test(i.url || '') && String(i.lastPriceAttempt || '').slice(0, 10) !== hoy);
    const lote = pendientes.slice(0, maximo), fallas = [];
    let actualizados = 0;
    const respuestas = UrlFetchApp.fetchAll(lote.map(i => ({ url: i.url, muteHttpExceptions: true, followRedirects: true })));
    lote.forEach((i, n) => {
      const ahora = new Date().toISOString();
      i.lastPriceAttempt = ahora;
      const r = respuestas[n];
      const fuente = r.getResponseCode() === 200 ? precioDePagina_(r.getContentText()) : null;
      if (!fuente) { fallas.push({ id: i.id, name: i.name, error: 'No se encontró el precio en la página' }); return; }
      const antes = Object.assign({}, i);
      i.sourcePrice = fuente;
      i.price = Math.round(fuente * (Number(i.priceFactor) || 1) * 100) / 100;
      i.priceSource = 'provider'; i.verifiedAt = ahora;
      if (antes.price !== i.price) { i.revision = (i.revision || 0) + 1; i.updatedAt = ahora; actualizados++; }
      anotarPrecio_(c, antes, i, 'Actualización automática · ' + (i.supplier || 'proveedor'));
    });
    if (lote.length) escribirCatalogo_(c);
    return { consultados: lote.length, actualizados, fallas, remaining: pendientes.length - lote.length,
      compatibles: c.items.filter(i => i.autoPrice && !i.archived && /^https?:\/\//.test(i.url || '')).length };
  } finally { lock.releaseLock(); }
}

// Las fechas se guardaban a medianoche y la planilla está en otra zona horaria,
// así que algunas aparecían un día antes. Usa la fecha real guardada en MAREA_MOV_DATOS_V6.
function corregirFechas() {
  const ss = SpreadsheetApp.openById(PLANILLA_ID), hoja = ss.getSheetByName(HOJA_MOVIMIENTOS);
  const ultima = hoja.getLastRow();
  if (ultima < 2) return 0;
  const tz = ss.getSpreadsheetTimeZone();
  const filas = hoja.getRange(2, 1, ultima - 1, 9).getValues();
  let n = 0;
  const col = filas.map(f => {
    let real = null;
    try { const d = JSON.parse(f[8]); if (Array.isArray(d) && /^\d{4}-\d{2}-\d{2}$/.test(d[0])) real = d[0]; } catch (e) {}
    if (!real || !(f[0] instanceof Date)) return [f[0]];
    if (Utilities.formatDate(f[0], tz, 'yyyy-MM-dd') === real) return [f[0]];
    const [a, m, d] = real.split('-').map(Number);
    n++;
    return [new Date(a, m - 1, d, 12)];
  });
  if (n) hoja.getRange(2, 1, col.length, 1).setValues(col);
  return n;
}

// ───────── detalle vacío y Vista Simple ─────────
// Movimientos sin detalle: completa con proveedor o categoría (en mayúsculas).
// Nunca toca un detalle que ya está escrito.
function rellenarDetalles() {
  const ss = SpreadsheetApp.openById(PLANILLA_ID), hoja = ss.getSheetByName(HOJA_MOVIMIENTOS);
  const ultima = hoja.getLastRow();
  let n = 0;
  if (ultima >= 2) {
    const filas = hoja.getRange(2, 4, ultima - 1, 3).getValues(); // D categoría, E detalle, F proveedor
    const col = filas.map(f => {
      if (String(f[1]).trim()) return [f[1]];
      const nuevo = String(f[2] || f[0] || '').trim().toUpperCase();
      if (nuevo) n++;
      return [nuevo];
    });
    if (n) hoja.getRange(2, 5, col.length, 1).setValues(col);
  }
  refrescarVistaSimple_(ss);
  return n;
}

// Copia del refresco de la hoja "Vista Simple" del script de la planilla, para que
// se actualice apenas llega un movimiento desde MAREA Control.
const VS_TZ = 'America/Argentina/Buenos_Aires';
const VS_VERDE = '#2D4A3E', VS_TERRA = '#A1543F', VS_DORADO = '#C8A96E';
const VS_FONDO = '#FAF7F0', VS_CLARO = '#F1EBDD', VS_GRIS = '#8a8174';

function leerMovimientosVS_(ss) {
  const hoja = ss.getSheetByName(HOJA_MOVIMIENTOS);
  const n = hoja.getLastRow() - 1;
  if (n < 1) return [];
  return hoja.getRange(2, 1, n, 7).getValues().map(r => {
    let fecha = r[0];
    if (!(fecha instanceof Date)) {
      const m = String(fecha).trim().match(/^(\d{1,2})\/(\d{1,2})\/(\d{4})$/);
      fecha = m ? new Date(+m[3], +m[2] - 1, +m[1]) : null;
    }
    let periodo = r[1];
    periodo = (periodo instanceof Date) ? Utilities.formatDate(periodo, VS_TZ, 'yyyy-MM') : String(periodo).trim();
    return {
      fecha: fecha, periodo: periodo,
      tipo: String(r[2]).trim().toLowerCase(),
      categoria: String(r[3]).trim(),
      descripcion: String(r[4]).trim(),
      monto: Math.round(Number(r[6]) || 0)
    };
  }).filter(m => m.monto > 0 && m.fecha);
}

function refrescarVistaSimple_(ss) {
  const h = ss.getSheetByName('Vista Simple');
  if (!h) return;
  let mes = h.getRange('C4').getValue();
  mes = (mes instanceof Date) ? Utilities.formatDate(mes, VS_TZ, 'yyyy-MM') : String(mes).trim();
  let dia = h.getRange('G4').getValue();
  if (!(dia instanceof Date)) dia = null;

  const todos = leerMovimientosVS_(ss);
  const movs = todos.filter(m => {
    if (m.periodo !== mes) return false;
    if (dia && (m.fecha.getDate() !== dia.getDate() || m.fecha.getMonth() !== dia.getMonth() ||
                m.fecha.getFullYear() !== dia.getFullYear())) return false;
    return true;
  });
  const orden = (a, b) => a.fecha - b.fecha;
  const ingresos = movs.filter(m => m.tipo === 'ingreso').sort(orden);
  const egresos = movs.filter(m => m.tipo === 'egreso').sort(orden);

  // Totales siempre del mes completo (aunque haya filtro de día)
  const delMes = todos.filter(m => m.periodo === mes);
  const suma = arr => arr.reduce((s, m) => s + m.monto, 0);
  const totIng = suma(delMes.filter(m => m.tipo === 'ingreso'));
  const totEgr = suma(delMes.filter(m => m.tipo === 'egreso'));
  const retFacu = suma(delMes.filter(m => m.categoria === 'Retiro socio (Facu)'));
  const retDaniel = suma(delMes.filter(m => m.categoria === 'Retiro socio (Daniel)'));
  const resMes = suma(delMes.filter(m => m.categoria === 'Aporte a reserva')) -
                 suma(delMes.filter(m => m.categoria === 'Retiro de reserva'));
  const resTotal = suma(todos.filter(m => m.categoria === 'Aporte a reserva')) -
                   suma(todos.filter(m => m.categoria === 'Retiro de reserva'));

  // Limpiar zona de datos (de la fila 6 para abajo)
  const ultima = Math.max(h.getLastRow() + 5, 100);
  const zona = h.getRange(6, 2, ultima - 5, 10);
  zona.clear();
  zona.setBackground(VS_FONDO).setFontFamily('Arial');

  const tituloDia = dia ? ' — ' + Utilities.formatDate(dia, VS_TZ, 'dd/MM') : '';
  h.getRange('B6:D6').merge().setValue('ENTRA  💵  (INGRESOS)' + tituloDia)
    .setBackground(VS_VERDE).setFontColor('#ffffff').setFontWeight('bold')
    .setFontSize(13).setHorizontalAlignment('center').setVerticalAlignment('middle');
  h.getRange('F6:H6').merge().setValue('SALE  🔻  (EGRESOS)' + tituloDia)
    .setBackground(VS_TERRA).setFontColor('#ffffff').setFontWeight('bold')
    .setFontSize(13).setHorizontalAlignment('center').setVerticalAlignment('middle');
  h.setRowHeight(6, 32);

  h.getRange('B7').setValue('FECHA'); h.getRange('C7').setValue('QUÉ FUE'); h.getRange('D7').setValue('CUÁNTO');
  h.getRange('F7').setValue('FECHA'); h.getRange('G7').setValue('QUÉ FUE'); h.getRange('H7').setValue('CUÁNTO');
  h.getRange('B7:H7').setFontWeight('bold').setFontColor('#6b6354').setFontSize(10);
  h.getRange('B7:D7').setBorder(false, false, true, false, false, false, VS_VERDE, SpreadsheetApp.BorderStyle.SOLID);
  h.getRange('F7:H7').setBorder(false, false, true, false, false, false, VS_TERRA, SpreadsheetApp.BorderStyle.SOLID);

  const escribirLista = (lista, col) => {
    if (lista.length === 0) {
      h.getRange(8, col + 1).setValue('— nada cargado —').setFontColor(VS_GRIS).setFontStyle('italic');
      return 8;
    }
    const filas = lista.map(m => [m.fecha, m.descripcion, m.monto]);
    h.getRange(8, col, filas.length, 3).setValues(filas).setFontSize(11).setFontColor('#3a3326');
    h.getRange(8, col, filas.length, 1).setNumberFormat('dd/mm');
    h.getRange(8, col + 2, filas.length, 1).setNumberFormat('$#,##0').setHorizontalAlignment('right');
    for (let i = 0; i < filas.length; i++) {
      if (i % 2 === 1) h.getRange(8 + i, col, 1, 3).setBackground(VS_CLARO);
    }
    const rTot = 8 + filas.length;
    h.getRange(rTot, col + 1).setValue('TOTAL').setFontWeight('bold').setFontSize(11);
    h.getRange(rTot, col + 2).setValue(suma(lista)).setNumberFormat('$#,##0')
      .setFontWeight('bold').setFontSize(12).setHorizontalAlignment('right');
    h.getRange(rTot, col, 1, 3).setBorder(true, false, false, false, false, false, '#6b6354', SpreadsheetApp.BorderStyle.SOLID);
    return rTot;
  };
  escribirLista(ingresos, 2);  // columnas B-C-D
  escribirLista(egresos, 6);   // columnas F-G-H

  h.getRange('J6:K6').merge().setValue('RESUMEN DE ' + mes)
    .setBackground(VS_DORADO).setFontColor('#3a3326').setFontWeight('bold')
    .setFontSize(12).setHorizontalAlignment('center').setVerticalAlignment('middle');
  const filasResumen = [
    ['Entró en total', totIng, false],
    ['Salió en total', totEgr, false],
    ['QUEDA', totIng - totEgr, true],
    ['', null, false],
    ['Retiró Facu', retFacu, false],
    ['Retiró Daniel', retDaniel, false],
    ['Guardado en reserva este mes', resMes, false],
    ['', null, false],
    ['RESERVA TOTAL (todo lo ahorrado)', resTotal, true]
  ];
  filasResumen.forEach((fila, i) => {
    const r = 7 + i;
    h.getRange(r, 10).setValue(fila[0]).setFontSize(11).setFontColor('#3a3326').setWrap(true);
    if (fila[1] !== null) {
      h.getRange(r, 11).setValue(fila[1]).setNumberFormat('$#,##0')
        .setFontSize(fila[2] ? 15 : 12).setHorizontalAlignment('right');
    }
    if (fila[2]) {
      h.getRange(r, 10, 1, 2).setBackground(VS_CLARO).setFontWeight('bold');
      h.getRange(r, 11).setFontColor(fila[1] >= 0 ? VS_VERDE : VS_TERRA);
    }
  });
  h.getRange('J6:K15').setBorder(true, true, true, true, false, false, VS_DORADO, SpreadsheetApp.BorderStyle.SOLID);
}
