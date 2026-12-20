/**
 * MAREA Control · guardado en Google Drive
 *
 * Este programa corre en la cuenta de Google de MAREA (gratis) y guarda todos
 * los datos de MAREA Control en la carpeta "MAREA Datos" de su Drive:
 *   - marea-datos.json      → la versión actual de todos los datos
 *   - Respaldos/            → una copia por día (se guardan los últimos 90 días)
 *   - Fotos/ y Adjuntos/    → fotos y archivos cargados desde la app
 * Los movimientos nuevos se copian a la hoja "Movimientos" de la planilla.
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
  SpreadsheetApp.openById(PLANILLA_ID).getSheetByName(HOJA_MOVIMIENTOS); // pide permiso a la planilla
  // Respaldo diario aunque nadie abra la app.
  if (!ScriptApp.getProjectTriggers().some(t => t.getHandlerFunction() === 'respaldoDiario')) {
    ScriptApp.newTrigger('respaldoDiario').timeBased().everyDays(1).atHour(3).create();
  }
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
    case 'movimientos': return movimientos_(p.correr === true || p.correr === 'true');
    case 'subir': return subir_(p);
    case 'ping': return { status: 200, body: { ok: true } };
  }
  return { status: 400, body: { error: 'Acción desconocida' } };
}

// ───────── datos ─────────
function cargar_(p) {
  const revision = Number(props.getProperty('REVISION') || 0);
  const catalogUpdatedAt = props.getProperty('CATALOGO') || '';
  if (p.revision !== undefined && p.revision !== '' && Number(p.revision) === revision) {
    return { status: 200, body: { revision, catalogUpdatedAt, sinCambios: true } };
  }
  const archivo = archivoDatos_();
  const data = archivo ? JSON.parse(archivo.getBlob().getDataAsString() || '{}') : {};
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
    if (anterior) {
      const antes = JSON.parse(anterior.getBlob().getDataAsString() || '{}');
      if (antes.marea_catalogo !== p.data.marea_catalogo) props.setProperty('CATALOGO', new Date().toISOString());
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
function movimientos_(correr) {
  const archivo = archivoDatos_();
  const data = archivo ? JSON.parse(archivo.getBlob().getDataAsString() || '{}') : {};
  let cola = [];
  try { cola = JSON.parse(data.marea_movimientos || '[]'); } catch (e) {}
  const hoja = SpreadsheetApp.openById(PLANILLA_ID).getSheetByName(HOJA_MOVIMIENTOS);
  const ultima = hoja.getLastRow();
  const enPlanilla = new Set(ultima > 1 ? hoja.getRange(2, 8, ultima - 1, 1).getValues().map(r => String(r[0])) : []);
  const desde = props.getProperty('DESDE') || '';
  const entries = [], errors = [];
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
        hoja.insertRowBefore(2);
        if (hoja.getLastRow() >= 3) hoja.getRange(3, 1, 1, 9).copyFormatToRange(hoja, 1, 9, 2, 2);
        hoja.getRange(2, 1, 1, 9).setValues([[new Date(a, mes - 1, d), String(m.fecha).slice(0, 7), tipo, m.categoria || '', m.descripcion || '', m.proveedor || '', monto, m.id,
          JSON.stringify([m.fecha, tipo, m.categoria || '', m.descripcion || '', m.proveedor || '', monto])]]);
        hoja.getRange(2, 2).setNumberFormat('@').setValue(String(m.fecha).slice(0, 7));
        enPlanilla.add(String(m.id));
        entries.push({ id: m.id, status: 'confirmed' });
      } catch (err) { errors.push({ id: m.id, error: String(err.message || err) }); }
    }
    if (correr) SpreadsheetApp.flush();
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
