/* MAREA · conexión con Google Drive.
   Reemplaza el servidor del sitio original (/api/control…) por el programa
   "MAREA Drive" que corre en la cuenta de Google del dueño (ver apps-script/). */
(function(){'use strict';
const KEY='marea_drive_conexion';
const native=window.localStorage;
let conexion=null,conocida,conocidaCat='';

// 1) ¿Llegó por el enlace privado? (#conexion=…&clave=…)
try{
  const h=new URLSearchParams(location.hash.slice(1));
  if(h.get('clave')&&!h.get('conexion')){
    const previa=JSON.parse(native.getItem(KEY)||'null')||{};
    native.setItem(KEY,JSON.stringify({url:/\/exec/.test(previa.url||'')?previa.url:'',clave:h.get('clave')}));
    history.replaceState(null,'',location.pathname+location.search+'#reconectar');
  }
  if(h.get('conexion')&&h.get('clave')){
    native.setItem(KEY,JSON.stringify({url:h.get('conexion'),clave:h.get('clave')}));
    history.replaceState(null,'',location.pathname+location.search);
  }
  conexion=JSON.parse(native.getItem(KEY)||'null');
}catch{}

let listo;
const ready=new Promise(r=>listo=r);
const pedirDeNuevo=/reconectar/.test(location.hash)||(conexion&&!/\/exec(\?|$)/.test(conexion.url||''));
if(conexion&&conexion.url&&conexion.clave&&!pedirDeNuevo)listo();
else document.addEventListener('DOMContentLoaded',()=>pedirConexion());

// Si la conexión guardada no responde, volvemos a pedir los datos.
async function verificar(){
  try{const r=await llamar('ping',{});if(r.status===200)return true}catch{}
  return false;
}
let pidiendo=false;
function pedirConexion(motivo){
  if(pidiendo)return;pidiendo=true;
  const d=document.createElement('dialog');d.id='driveSetup';
  d.innerHTML='<form method="dialog" style="display:flex;flex-direction:column;gap:12px;font:14px system-ui">'
   +'<h2 style="margin:0">Conectar con tu Google Drive</h2>'
   +'<p style="margin:0">Abrí en tu Drive la carpeta <b>MAREA Datos</b> y el documento <b>ABRIR MAREA</b>, y tocá el enlace. '
   +'Si preferís, copiá de ese documento los dos datos acá:</p>'
   +(motivo?'<p style="margin:0;color:#a33a25">'+motivo+'</p>':'')
   +'<label>Dirección de conexión (termina en /exec)<input name="url" required pattern="https://script\\.google\\.com/.*/exec"  placeholder="https://script.google.com/macros/s/…/exec" style="width:100%;padding:8px"></label>'
   +'<label>Clave<input name="clave" required style="width:100%;padding:8px"></label>'
   +'<p id="driveSetupError" style="color:#a33a25;margin:0"></p>'
   +'<button style="background:#13403e;color:#fff">Conectar</button></form>';
  document.body.append(d);
  if(conexion){d.querySelector('[name=clave]').value=conexion.clave||'';if(/\/exec(\?|$)/.test(conexion.url||''))d.querySelector('[name=url]').value=conexion.url||''}
  d.showModal();
  d.addEventListener('cancel',e=>e.preventDefault());
  d.querySelector('form').addEventListener('submit',async e=>{
    e.preventDefault();const f=new FormData(e.target);
    const prueba={url:String(f.get('url')).trim(),clave:String(f.get('clave')).trim()};
    const err=d.querySelector('#driveSetupError');err.textContent='Probando…';
    try{const r=await llamar('ping',{},prueba);if(r.status!==200)throw Error(r.body.error);}
    catch(x){err.textContent=x.message||'No se pudo conectar. Revisá los datos.';return}
    conexion=prueba;native.setItem(KEY,JSON.stringify(prueba));d.close();d.remove();pidiendo=false;
    if(location.hash)history.replaceState(null,'',location.pathname+location.search);
    if(yaListo)location.reload();else listo();
  });
}

async function llamar(accion,datos,con=conexion){
  let r;
  try{
    if(['cargar','ping','catalogo','catalogo_historial'].includes(accion)){
      const q=new URLSearchParams({accion,clave:con.clave,...datos});
      r=await fetch(con.url+'?'+q,{cache:'no-store'});
    }else{
      r=await fetch(con.url,{method:'POST',body:JSON.stringify({accion,clave:con.clave,...datos})});
    }
  }catch{throw Error('Sin conexión con tu Drive. Tus cambios siguen pendientes.')}
  try{return await r.json()}
  catch{throw Error('Tu Drive no respondió bien. Revisá que la conexión esté implementada para "Cualquier persona".')}
}

function base64(blob){return new Promise((ok,mal)=>{const fr=new FileReader();fr.onload=()=>ok(String(fr.result).split(',')[1]||'');fr.onerror=mal;fr.readAsDataURL(blob)})}
const respuesta=(status,body)=>new Response(JSON.stringify(body),{status,headers:{'Content-Type':'application/json'}});

let yaListo=false;ready.then(()=>{yaListo=true});
async function api(path,init={},query=''){
  await ready;
  try{const r=await api2(path,init,query);if(r.status===401)pedirConexion('La clave no es correcta. Copiala de nuevo del documento ABRIR MAREA.');return r}
  catch(e){
    if((path==='/api/control'||path==='/api/items')&&!(await verificar()))pedirConexion('No pudimos comunicarnos con tu Drive. Revisá la dirección: tiene que ser la "URL de la aplicación web" que termina en /exec.');
    throw e;
  }
}
async function api2(path,init,query=''){
  const metodo=(init.method||'GET').toUpperCase();
  let out;
  if(path==='/api/control'){
    if(metodo==='GET'){
      out=await llamar('cargar',conocida===undefined?{}:{revision:String(conocida),catalogo:conocidaCat});
      if(out.status===200){conocida=out.body.revision;conocidaCat=out.body.catalogUpdatedAt||''}
    }else{
      const b=JSON.parse(init.body);
      out=await llamar('guardar',{revision:b.revision,data:b.data});
      if(out.status===200)conocida=out.body.revision;
    }
  }else if(path==='/api/control/movements'){
    let cola;try{cola=JSON.parse(top.MareaCloud.storage.getItem('marea_movimientos')||'[]')}catch{}
    out=await llamar('movimientos',Array.isArray(cola)?{correr:metodo==='POST',cola}:{correr:metodo==='POST'});
  }else if(path==='/api/control/fotos'||path==='/api/control/adjuntos'){
    const b=init.body;
    out=await llamar('subir',{tipo:path.endsWith('fotos')?'foto':'archivo',nombre:b.name||'',mime:b.type||'',contenido:await base64(b)});
  }else if(path==='/api/items'){
    out=metodo==='GET'?await llamar('catalogo',{}):await llamar('catalogo_guardar',JSON.parse(init.body));
  }else if(path==='/api/items/import'){
    out=await llamar('catalogo_importar',JSON.parse(init.body));
  }else if(path==='/api/history'){
    out=await llamar('catalogo_historial',{id:new URLSearchParams(query).get('id')||''});
  }else if(path==='/api/auto-prices'){
    out=await llamar('precios_auto',metodo==='POST'?JSON.parse(init.body||'{}'):{maximo:0});
  }else{
    out={status:404,body:{error:'Función no disponible en esta versión.'}};
  }
  return respuesta(out.status,out.body);
}

const originalFetch=window.fetch.bind(window);
window.fetch=function(input,init){
  const url=typeof input==='string'?input:(input&&input.url)||'';
  const path=url.startsWith(location.origin)?url.slice(location.origin.length):url;
  if(path.startsWith('/api/'))return api(path.split('?')[0],init,path.split('?')[1]||'');
  return originalFetch(input,init);
};

const driveId=id=>String(id||'').startsWith('drive:')?String(id).slice(6):null;
window.MareaDrive={
  fetch:window.fetch,
  fotoURL:id=>{const d=driveId(id);return d?'https://drive.google.com/thumbnail?id='+encodeURIComponent(d)+'&sz=w1600':'data:image/svg+xml,'+encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="160" height="120"><rect width="100%" height="100%" fill="#eee"/><text x="50%" y="50%" text-anchor="middle" font-family="sans-serif" font-size="11" fill="#777">Foto del sitio anterior</text></svg>')},
  fotoEnlace:id=>{const d=driveId(id);return d?'https://drive.google.com/file/d/'+encodeURIComponent(d)+'/view':'#'},
  archivoURL:id=>{const d=driveId(id);return d?'https://drive.google.com/uc?export=download&id='+encodeURIComponent(d):'#'},
  olvidar(){native.removeItem(KEY);location.reload()}
};
})();
