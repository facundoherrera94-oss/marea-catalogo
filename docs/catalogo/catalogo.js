(function(){'use strict';
const $=s=>document.querySelector(s),$$=s=>[...document.querySelectorAll(s)];
let items=[],filtro='Todos',tab='Todos',pagina=1,abierto=null;
const POR_PAGINA=40,DIAS=30*86400000;
const pesos=(n,m)=>n===null||n===undefined||n===''?'Sin precio':new Intl.NumberFormat('es-AR',{style:'currency',currency:m||'ARS',maximumFractionDigits:2}).format(n);
const fecha=s=>s?new Date(s).toLocaleDateString('es-AR',{day:'2-digit',month:'short',year:'numeric'}):'';
const norm=s=>String(s||'').normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase();
const porVerificar=i=>!i.archived&&(!i.verifiedAt||Date.now()-new Date(i.verifiedAt)>DIAS);
function aviso(t){const a=$('#aviso');a.textContent=t;a.hidden=false;clearTimeout(a._t);a._t=setTimeout(()=>a.hidden=true,3500)}
function estado(t,mal){$('#estado').textContent=t;$('#estado').className='estado'+(mal?' bad':'')}

async function api(url,opt){const r=await fetch(url,opt);const d=await r.json();if(!r.ok)throw Error(d.error||'No se pudo completar.');return d}

async function cargar(){
  estado('Cargando…');
  try{const d=await api('/api/items');items=d.items||[];estado('Guardado en tu Google Drive');pintar();
    if(!items.length)aviso('Tu catálogo está vacío. Usá "Importar respaldo" con el archivo del catálogo anterior.');}
  catch(e){estado(e.message,true)}
}

function pintar(){
  const activos=items.filter(i=>!i.archived);
  $('#cTodos').textContent=activos.length;$('#cFav').textContent=activos.filter(i=>i.favorite).length;$('#cArch').textContent=items.length-activos.length;
  $('#sActivos').textContent=activos.length;$('#sSinPrecio').textContent=activos.filter(i=>i.price===null||i.price===undefined).length;$('#sVerificar').textContent=activos.filter(porVerificar).length;
  const cats={};activos.forEach(i=>cats[i.category||'Otros']=(cats[i.category||'Otros']||0)+1);
  $('#categorias').replaceChildren(...Object.keys(cats).sort((a,b)=>a.localeCompare(b,'es')).map(c=>{const b=document.createElement('button');b.className='side-item'+(filtro===c?' on':'');b.dataset.filtro=c;b.innerHTML='<i></i><span></span>';b.firstChild.replaceWith(c);b.lastChild.textContent=cats[c];b.onclick=()=>elegir(c);return b}));
  $$('.side>.side-item').forEach(b=>b.classList.toggle('on',b.dataset.filtro===filtro));
  const provs=[...new Set(items.map(i=>i.supplier).filter(Boolean))].sort();const sel=$('#proveedor'),val=sel.value;
  sel.replaceChildren(new Option('Todos los proveedores',''),...provs.map(p=>new Option(p,p)));sel.value=val;
  const lista=(id,vals)=>$(id).replaceChildren(...[...new Set(vals.filter(Boolean))].sort().map(v=>new Option(v)));
  lista('#listaCategorias',items.map(i=>i.category));lista('#listaUnidades',items.map(i=>i.unit));lista('#listaProveedores',provs);
  const auto=items.filter(i=>i.autoPrice&&!i.archived&&/^https?:\/\//.test(i.url||'')).length;
  $('#autoTexto').textContent=auto+' artículos se actualizan solos todos los días desde el enlace del proveedor.';
  const faltan=sinAuto();$('#activarTodos').hidden=!faltan.length;$('#activarTodos').textContent='Activar en '+faltan.length+' artículos con enlace';
  pintarLista();if(typeof pintarPlan==='function')pintarPlan();
}

function filtrados(){
  const q=norm($('#buscar').value),prov=$('#proveedor').value,orden=$('#orden').value;
  return items.filter(i=>{
    if(filtro==='Archivados'||tab==='Archivados'){if(!i.archived)return false}else if(i.archived)return false;
    if(filtro==='Favoritos'&&!i.favorite)return false;
    if(!['Todos','Favoritos','Archivados'].includes(filtro)&&(i.category||'Otros')!==filtro)return false;
    if(tab==='Favoritos'&&!i.favorite)return false;
    if(tab==='Sin precio'&&!(i.price===null||i.price===undefined))return false;
    if(tab==='Por verificar'&&!porVerificar(i))return false;
    if(prov&&i.supplier!==prov)return false;
    return !q||norm([i.name,i.code,i.category,i.description,i.brand,i.material,i.color,i.dimensions,i.supplier,i.notes].join(' ')).includes(q);
  }).sort((a,b)=>orden==='updated'?String(b.updatedAt).localeCompare(String(a.updatedAt)):orden==='code'?String(a.code).localeCompare(String(b.code),undefined,{numeric:true}):String(a.name).localeCompare(String(b.name),'es'));
}

function etiqueta(i){
  const s=document.createElement('span');s.className='etq';
  if(i.price===null||i.price===undefined){s.textContent='Sin precio';s.classList.add('bad')}
  else if(porVerificar(i)){s.textContent=i.verifiedAt?'Revisar · '+fecha(i.verifiedAt):'Sin verificar';s.classList.add('warn')}
  else{s.textContent=(i.priceSource==='provider'?'Automático · ':'Verificado · ')+fecha(i.verifiedAt);s.classList.add('ok')}
  return s;
}

function pintarLista(){
  const lista=filtrados(),paginas=Math.max(1,Math.ceil(lista.length/POR_PAGINA));pagina=Math.min(pagina,paginas);
  $('#titulo').textContent=filtro==='Todos'?(tab==='Archivados'?'Artículos archivados':'Catálogo de artículos'):filtro;
  $('#cantidad').textContent=lista.length+' resultados';
  $('#lista').replaceChildren(...lista.slice((pagina-1)*POR_PAGINA,pagina*POR_PAGINA).map(i=>{
    const tr=document.createElement('tr');tr.onclick=()=>abrir(i);
    const fav=document.createElement('button');fav.className='fav';fav.textContent=i.favorite?'★':'☆';fav.title='Favorito';
    fav.onclick=async e=>{e.stopPropagation();await guardar({id:i.id,favorite:!i.favorite},false)};
    const celdas=[fav,null,null,null,etiqueta(i)].map(x=>{const td=document.createElement('td');if(x)td.append(x);return td});
    celdas[1].innerHTML='<div class="nombre"></div><div class="sub"></div>';celdas[1].firstChild.textContent=i.name;celdas[1].lastChild.textContent=i.code+(i.unit?' · '+i.unit:'')+(i.presentation?' · '+i.presentation:'');
    celdas[2].innerHTML='<div></div><div class="sub"></div>';celdas[2].firstChild.textContent=i.category||'Otros';celdas[2].lastChild.textContent=i.supplier||'';
    celdas[3].className='der nombre';celdas[3].textContent=pesos(i.price,i.currency);
    tr.append(...celdas);return tr}));
  $('#paginas').replaceChildren(...(paginas>1?Array.from({length:paginas},(_,n)=>{const b=document.createElement('button');b.textContent=n+1;b.className=n+1===pagina?'on':'';b.onclick=()=>{pagina=n+1;pintarLista();scrollTo({top:$('.panel').offsetTop,behavior:'smooth'})};return b}):[]));
}

function elegir(f){filtro=f;pagina=1;if(f==='Archivados'){tab='Todos'}pintar()}
$$('.side>.side-item').forEach(b=>b.onclick=()=>elegir(b.dataset.filtro));
$$('#tabs button').forEach(b=>b.onclick=()=>{tab=b.dataset.tab;pagina=1;$$('#tabs button').forEach(x=>x.classList.toggle('on',x===b));pintarLista()});
['#buscar','#proveedor','#orden'].forEach(s=>$(s).addEventListener('input',()=>{pagina=1;pintarLista()}));

// ───── ficha ─────
const form=$('#form');
async function abrir(i){
  abierto=i||null;form.reset();$('#fichaError').textContent='';
  $('#fichaTitulo').textContent=i?i.name:'Nuevo artículo';
  const v=i||{currency:'ARS',unit:'unidad',tax:'Sin especificar',category:filtro!=='Todos'&&filtro!=='Favoritos'&&filtro!=='Archivados'?filtro:''};
  for(const el of form.elements){if(!el.name||el.name==='verify')continue;if(el.type==='checkbox')el.checked=!!v[el.name];else el.value=v[el.name]??''}
  form.elements.price.value=v.price===null||v.price===undefined?'':String(v.price).replace('.',',');
  $('#historialCaja').hidden=!i;$('#historial').textContent=i?'Cargando historial…':'';
  $('#ficha').showModal();
  if(i){try{const h=(await api('/api/history?id='+encodeURIComponent(i.id))).history;if(abierto!==i)return;
    $('#historial').replaceChildren(...(h.length?h.map(x=>{const p=document.createElement('p');p.textContent=fecha(x.changed_at)+' · '+pesos(x.old_price,x.old_currency)+' → '+pesos(x.new_price,x.currency)+(x.note?' · '+x.note:'');return p}):[document.createTextNode('Sin cambios registrados.')]))}
  catch{$('#historial').textContent='No se pudo cargar el historial.'}}
}
function leerForm(){
  const it={};for(const el of form.elements){if(!el.name)continue;it[el.name]=el.type==='checkbox'?el.checked:el.value.trim()}
  const p=it.price.replace(/\./g,'').replace(',','.');it.price=it.price===''?null:Number(it.price.includes(',')?p:it.price);
  if(it.price!==null&&!isFinite(it.price))throw Error('El precio no es un número válido.');
  it.priceFactor=it.priceFactor===''?undefined:Number(String(it.priceFactor).replace(',','.'));
  const verify=it.verify;delete it.verify;if(abierto)it.id=abierto.id;return {item:it,verify};
}
async function guardar(item,verify){
  estado('Guardando…');
  const d=await api('/api/items',{method:item.id?'PUT':'POST',body:JSON.stringify({item,verify})});
  items=[...items.filter(x=>x.id!==d.item.id),d.item];estado('Guardado en tu Google Drive');pintar();return d.item;
}
$('#guardar').onclick=async e=>{e.preventDefault();if(!form.reportValidity())return;
  try{const {item,verify}=leerForm();$('#guardar').disabled=true;await guardar(item,verify);$('#ficha').close();aviso('Artículo guardado. Ya se usa en los presupuestos.')}
  catch(x){$('#fichaError').textContent=x.message;estado('Guardado en tu Google Drive')}finally{$('#guardar').disabled=false}};
$('#cerrar').onclick=$('#cancelar').onclick=()=>$('#ficha').close();
$('#nuevo').onclick=()=>abrir(null);

// ───── precios automáticos ─────
const COMPATIBLE=/^https?:\/\/(www\.)?robertogentile\.com\.ar\//;
const sinAuto=()=>items.filter(i=>!i.archived&&!i.autoPrice&&COMPATIBLE.test(i.url||''));
$('#activarTodos').onclick=async()=>{const lista=sinAuto();if(!lista.length)return;
  if(!confirm('Se va a activar "Actualizar el precio solo" en '+lista.length+' artículos que tienen enlace a Roberto Gentile. Su precio pasará a ser el de la página del proveedor. ¿Continuar?'))return;
  const b=$('#activarTodos');b.disabled=true;let n=0;
  try{for(const i of lista){b.textContent='Activando '+(++n)+' de '+lista.length+'…';await guardar(Object.assign({},i,{autoPrice:true}),false)}
    aviso('Listo: '+lista.length+' artículos activados. Ahora consulto sus precios.');$('#autoBtn').click()}
  catch(e){aviso(e.message)}finally{b.disabled=false;pintar()}};
$('#autoBtn').onclick=async()=>{const b=$('#autoBtn');b.disabled=true;b.textContent='Consultando…';
  try{let total=0,fallas=[];for(let n=0;n<10;n++){const d=await api('/api/auto-prices',{method:'POST',body:JSON.stringify({maximo:40})});total+=d.actualizados;fallas=fallas.concat(d.fallas||[]);if(!d.remaining)break}
    await cargar();aviso(total+' precios cambiaron.'+(fallas.length?' No se pudo leer: '+fallas.map(f=>f.name).join(', '):' Los ya consultados hoy no se repiten.'))}
  catch(e){aviso(e.message)}finally{b.disabled=false;b.textContent='Consultar precios ahora'}};

// ───── exportar / importar ─────
function bajar(nombre,texto,tipo){const a=document.createElement('a');a.href=URL.createObjectURL(new Blob([texto],{type:tipo}));a.download=nombre;a.click();setTimeout(()=>URL.revokeObjectURL(a.href),1000)}
const hoy=()=>new Date().toISOString().slice(0,10);
$('#exportarJson').onclick=()=>bajar('Marea_Catalogo_'+hoy()+'.json',JSON.stringify({format:'marea-central-v1',exportedAt:new Date().toISOString(),items},null,2),'application/json');
$('#exportarCsv').onclick=()=>{const k=['code','name','category','description','brand','material','color','dimensions','presentation','unit','price','currency','tax','supplier','url','notes','verifiedAt','archived'];
  const c=v=>{let t=String(v??'');if(/^[=+@\-\t\r]/.test(t))t="'"+t;return '"'+t.replaceAll('"','""')+'"'};
  bajar('Marea_Catalogo_'+hoy()+'.csv','\ufeff'+[['Código','Artículo','Categoría','Descripción','Marca','Material','Color','Medidas','Presentación','Unidad','Precio','Moneda','IVA','Proveedor','Enlace','Notas','Verificado','Archivado'].map(c).join(';'),...items.map(i=>k.map(x=>c(i[x])).join(';'))].join('\r\n'),'text/csv;charset=utf-8')};
$('#importar').onclick=()=>$('#archivo').click();
$('#archivo').onchange=async()=>{const f=$('#archivo').files[0];$('#archivo').value='';if(!f)return;
  try{const d=JSON.parse(await f.text());const lista=d.items;if(!Array.isArray(lista)||!lista.length||!lista[0].name)throw Error('Elegí el archivo "Artículos en JSON" exportado desde el catálogo.');
    if(!confirm('Se van a cargar '+lista.length+' artículos. Los que ya existen con el mismo identificador se actualizan. ¿Continuar?'))return;
    estado('Importando…');const r=await api('/api/items/import',{method:'POST',body:JSON.stringify({items:lista,historial:d.historial})});
    await cargar();aviso('Listo: '+r.cantidad+' artículos en tu catálogo.')}
  catch(e){alert(e.message);estado('Guardado en tu Google Drive')}};

// ───── cambios preparados (ordenar.json) ─────
let plan=null;
function pendientes(){if(!plan)return [];return plan.cambios.map(c=>({c,i:items.find(x=>x.code===c.code)})).filter(({c,i})=>i&&Object.entries(c.cambios).some(([k,v])=>i[k]!==v))}
function pintarPlan(){const p=pendientes();$('#plan').hidden=!p.length;if(!p.length)return;$('#planTitulo').textContent=plan.nombre;$('#planTexto').textContent=p.length+' artículos para actualizar: se archivan los repetidos, se cambian categorías y las opciones "sin" quedan en $0.'}
fetch('ordenar.json',{cache:'no-store'}).then(r=>r.ok?r.json():null).then(j=>{plan=j;pintarPlan()}).catch(()=>{});
$('#planBtn').onclick=async()=>{const p=pendientes();if(!p.length)return;const b=$('#planBtn');b.disabled=true;let n=0;
  try{for(const {c,i} of p){b.textContent='Aplicando '+(++n)+' de '+p.length+'…';await guardar(Object.assign({},i,c.cambios),false)}aviso('Listo: '+p.length+' artículos actualizados.')}
  catch(e){aviso(e.message)}finally{b.disabled=false;b.textContent='Aplicar cambios';pintarPlan()}};
window.addEventListener('focus',()=>{if(!$('#ficha').open)cargar()});
cargar();
})();
