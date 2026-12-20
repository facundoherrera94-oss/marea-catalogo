const DEFAULT_CATEGORIES = [
  // INGRESOS
  {n:"Anticipo de cliente", t:"I", f:1},
  {n:"Pago/Cobro de trabajo", t:"I", f:1, amb:true},
  {n:"Venta de producto", t:"I", f:1},
  {n:"Retiro de reserva", t:"I", amb:true},
  {n:"Saldo inicial", t:"I", amb:true},
  {n:"Otros ingreso (revisar)", t:"I"},
  // EGRESOS
  {n:"Materiales/Insumos", t:"E", f:1},
  {n:"Proveedor CDH (herrajes)", t:"E", f:1},
  {n:"Proveedor Gentile (vidrios)", t:"E", f:1},
  {n:"Proveedor Aselec", t:"E"},
  {n:"Proveedor pinturería", t:"E"},
  {n:"Combustible", t:"E", f:1},
  {n:"Comida/Varios", t:"E", f:1},
  {n:"Herramientas/Equipo", t:"E"},
  {n:"Flete/Envío", t:"E"},
  {n:"Mano de obra/Terceros", t:"E"},
  {n:"Sueldo/Adelanto Tomás", t:"E"},
  {n:"Sueldo/Adelanto Vale", t:"E"},
  {n:"Alquiler", t:"E"},
  {n:"Servicios (luz/agua/internet)", t:"E"},
  {n:"Impuestos/Bancarios", t:"E"},
  {n:"Pago tarjeta/Banco", t:"E"},
  {n:"Publicidad", t:"E"},
  {n:"Seguro", t:"E"},
  {n:"Varios/Caja", t:"E", amb:true},
  {n:"Retiro socio (Facu)", t:"E"},
  {n:"Retiro socio (Daniel)", t:"E"},
  {n:"Retiro/Entrega socio", t:"E", amb:true},
  {n:"Aporte a reserva", t:"E", amb:true},
  {n:"Otros egreso (revisar)", t:"E"}
];
const QKEY='marea_movimientos',CATKEY='marea_mov_categories';
const $=s=>document.querySelector(s);let selected='',kind='E';
function newId(){return typeof crypto.randomUUID==='function'?crypto.randomUUID():Date.now().toString(36)+'-'+Array.from(crypto.getRandomValues(new Uint32Array(4)),n=>n.toString(36)).join('-')}
function todayISO(){return new Intl.DateTimeFormat('en-CA',{timeZone:'America/Argentina/Buenos_Aires',year:'numeric',month:'2-digit',day:'2-digit'}).format(new Date())}
function fmt(n){return new Intl.NumberFormat('es-AR',{maximumFractionDigits:2}).format(n)}
function getQueue(){try{return JSON.parse(localStorage.getItem(QKEY)||'[]')}catch{return []}}
function categories(){const saved=JSON.parse(localStorage.getItem(CATKEY)||'null');return Array.isArray(saved)?saved:DEFAULT_CATEGORIES.map((c,i)=>({id:'default-'+i,n:c.n,t:c.t,active:true}))}
function persistCategories(list){localStorage.setItem(CATKEY,JSON.stringify(list));renderCategories();renderManager();top.MareaCloud.save()}
function setKind(t){kind=t;selected='';$('#categorySearch').value='';$('#income').setAttribute('aria-pressed',String(t==='I'));$('#expense').setAttribute('aria-pressed',String(t==='E'));$('#newCategoryType').value=t;$('#saveMovement').textContent=t==='I'?'Guardar ingreso':'Guardar egreso';renderCategories()}
function renderCategories(){const q=$('#categorySearch').value.toLocaleLowerCase('es').trim(),list=categories();if(!list.some(c=>c.id===selected&&c.active&&c.t===kind))selected='';const chosen=list.find(c=>c.id===selected);$('#selectedCategory').textContent=chosen?'✓ '+chosen.n:'Elegí una opción';const root=$('#categoryGrid');root.replaceChildren();for(const c of list.filter(c=>c.active&&c.t===kind&&c.n.toLocaleLowerCase('es').includes(q))){const b=document.createElement('button');b.type='button';b.textContent=c.n;b.setAttribute('aria-pressed',String(c.id===selected));b.onclick=()=>{selected=c.id;renderCategories()};root.append(b)}if(!root.children.length){const p=document.createElement('p');p.className='empty';p.textContent='No hay categorías. Podés agregar una desde Administrar.';root.append(p)}}
function renderManager(){const root=$('#manageList'),q=$('#manageSearch').value.toLocaleLowerCase('es').trim();root.replaceChildren();for(const c of categories().filter(c=>c.active&&c.n.toLocaleLowerCase('es').includes(q))){const row=document.createElement('div');row.className='manage-row';const name=document.createElement('span');name.textContent=c.n;const type=document.createElement('small');type.textContent=c.t==='I'?'Ingreso':'Egreso';name.append(type);const b=document.createElement('button');b.type='button';b.textContent='Quitar';b.setAttribute('aria-label','Quitar '+c.n);b.onclick=()=>{const list=categories();list.find(x=>x.id===c.id).active=false;persistCategories(list);$('#categoryMessage').textContent='Categoría quitada. Podés recuperarla agregando el mismo nombre y tipo.'};row.append(name,b);root.append(row)}}
function paintPend(){const root=$('#recentList');root.replaceChildren();const list=getQueue();if(!list.length){root.textContent='Todavía no hay movimientos cargados aquí.';return}for(const m of [...list].reverse().slice(0,8)){const row=document.createElement('div');row.className='recent-row';const label=document.createElement('div');label.textContent=m.descripcion||m.categoria;const date=document.createElement('small');date.textContent=m.fecha.split('-').reverse().join('/')+' · '+m.categoria;label.append(date);const amount=document.createElement('strong');amount.textContent=(String(m.tipo).toLowerCase()==='ingreso'?'+':'−')+' $'+fmt(m.monto);row.append(label,amount);root.append(row)}}
async function syncQueue(){await top.MareaCloud.save()}
$('#income').onclick=()=>setKind('I');$('#expense').onclick=()=>setKind('E');$('#categorySearch').oninput=renderCategories;$('#manageSearch').oninput=renderManager;
$('#manageLink').onclick=()=>{$('#manageDetails').open=true;$('#categoryManager').scrollIntoView({behavior:'smooth',block:'start'});$('#newCategory').focus()};
$('#addCategory').onclick=()=>{const name=$('#newCategory').value.trim(),t=$('#newCategoryType').value;const msg=$('#categoryMessage');if(!name||name.length>200||/^[=+@-]/.test(name)){msg.textContent='Escribí un nombre sin =, +, @ o - al comienzo.';return}const list=categories(),old=list.find(c=>c.t===t&&c.n.toLocaleLowerCase('es')===name.toLocaleLowerCase('es'));if(old?.active){msg.textContent='Esa categoría ya existe.';return}if(old)old.active=true;else list.push({id:newId(),n:name,t,active:true});persistCategories(list);$('#newCategory').value='';msg.textContent=old?'Categoría recuperada.':'Categoría agregada.'};
function parseAmount(raw){let s=raw.trim().replace(/\s/g,'');if(/^\d{1,3}(\.\d{3})+(,\d{1,2})?$/.test(s))s=s.replace(/\./g,'').replace(',','.');else if(/^\d+(,\d{1,2})?$/.test(s))s=s.replace(',','.');else if(!/^\d+\.\d{1,2}$/.test(s))return NaN;return Number(s)}
$('#movementForm').onsubmit=e=>{e.preventDefault();const message=$('#formMessage'),c=categories().find(c=>c.id===selected&&c.active&&c.t===kind),monto=parseAmount($('#amountInput').value),fecha=$('#dateInput').value,descripcion=$('#descriptionInput').value.trim(),proveedor=$('#providerInput').value.trim();if(!Number.isFinite(monto)||monto<=0||monto>Number.MAX_SAFE_INTEGER/100){message.textContent='Ingresá un importe mayor a cero. Ejemplo: 25000 o 25.000,50.';$('#amountInput').focus();return}if(!c){message.textContent='Elegí una categoría.';$('#categorySearch').focus();return}const d=new Date(fecha+'T12:00:00Z');if(!Number.isFinite(+d)||d.toISOString().slice(0,10)!==fecha||+fecha.slice(0,4)<2000){message.textContent='Revisá la fecha.';return}if(/^[=+@-]/.test(descripcion)||/^[=+@-]/.test(proveedor)){message.textContent='El detalle y el proveedor no pueden comenzar con =, +, @ o -.';return}const mov={id:newId(),fecha,tipo:kind==='I'?'INGRESO':'EGRESO',categoria:c.n,descripcion,proveedor,monto:Math.round(monto*100)/100,creado:new Date().toISOString()};const q=getQueue();q.push(mov);localStorage.setItem(QKEY,JSON.stringify(q));paintPend();$('#amountInput').value='';$('#descriptionInput').value='';$('#providerInput').value='';message.textContent='Movimiento registrado. Consultá su confirmación en «Conexión con la planilla».';syncQueue();};
$('#dateInput').value=todayISO();setKind('E');renderManager();paintPend();
window.addEventListener('marea-cloud-updated',()=>{renderCategories();renderManager();paintPend()});
window.addEventListener('message',e=>{if(e.source!==parent)return;const d=e.data||{};if(d._mareaCmd==='resync'){renderCategories();renderManager();paintPend()}if(d._mareaCmd==='prefill'){const c=categories().find(c=>c.active&&c.n===d.cat);if(c){setKind(c.t);selected=c.id;renderCategories()}if(d.monto)$('#amountInput').value=String(d.monto);if(d.nota)$('#descriptionInput').value=d.nota;}});
parent.postMessage({_marea:1,from:'mov',event:'mounted'},location.origin);
