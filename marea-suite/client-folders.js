(function(){
'use strict';
const title=document.getElementById('quoteTitle'),client=document.getElementById('cliente');
const esc=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const folder=p=>p.clienteCarpeta||p.data?.clienteCarpeta||'';
const heading=p=>p.titulo||p.data?.titulo||p.cliente||'Sin título';
const oldGet=getStateData;getStateData=function(){return {...oldGet(),titulo:title.value.trim(),clienteCarpeta:client.value.trim(),mareaProjectId:client.dataset.projectId||''}};
const oldApply=applyState;applyState=function(d){client.dataset.projectId=d.mareaProjectId||'';const modern=Object.hasOwn(d,'clienteCarpeta');oldApply({...d,cliente:modern?d.clienteCarpeta:''});title.value=d.titulo||(modern?'':d.cliente)||'';};
const oldSave=savePresupuestoLocal;savePresupuestoLocal=function(){if(!client.value.trim()){toast('Elegí o escribí el cliente para guardar en su carpeta.');client.focus();return}if(oldSave()===false)return;const list=getPresupuestos(),p=list.find(p=>p.id===currentPresupuestoId);if(p){p.clienteCarpeta=client.value.trim();p.titulo=title.value.trim()||'Presupuesto';p.data.titulo=p.titulo;p.data.clienteCarpeta=p.clienteCarpeta;lsSet('marea_presupuestos',list)}renderHistorial();};
const oldNew=nuevoPresupuesto;nuevoPresupuesto=function(){if(!items.length&&!client.value.trim()&&title.value.trim()&&!confirm('¿Empezar un presupuesto nuevo? Guardá antes los cambios que quieras conservar.'))return;return oldNew()};
const search=document.getElementById('histSearch');search.placeholder='Buscar por cliente, título o número…';
const opened=new Set();let first=true;
renderHistorial=function(){
 const root=document.getElementById('histList'),q=search.value.toLocaleLowerCase('es').trim();
 root.querySelectorAll('details[data-folder]').forEach(d=>{if(d.open)opened.add(d.dataset.folder);else opened.delete(d.dataset.folder)});
 const rows=getPresupuestos().filter(p=>[folder(p),heading(p),p.numero].join(' ').toLocaleLowerCase('es').includes(q));
 const groups=new Map();for(const p of rows){const name=folder(p)||'Sin asignar',key=folder(p)?name.toLocaleLowerCase('es'):'__unassigned';if(!groups.has(key))groups.set(key,{name,rows:[]});groups.get(key).rows.push(p)}
 root.innerHTML='';if(!rows.length){root.innerHTML='<div class="empty-state">No hay presupuestos en esta búsqueda.</div>';return}
 const names=[...new Set([...getPresupuestos().map(folder),...lsGet('marea_clientes',[])].filter(Boolean))];
 for(const [key,g] of [...groups].sort((a,b)=>a[0]==='__unassigned'?-1:b[0]==='__unassigned'?1:a[1].name.localeCompare(b[1].name,'es'))){
  const d=document.createElement('details');d.className='client-folder';d.dataset.folder=key;d.open=!!q||opened.has(key)||(first&&key==='__unassigned');
  const summary=document.createElement('summary');summary.textContent='📁 '+g.name+' · '+g.rows.length+' presupuesto'+(g.rows.length===1?'':'s');d.append(summary);
  if(key==='__unassigned'){const note=document.createElement('p');note.className='folder-note';note.textContent='Conservamos los títulos originales. Asigná cada presupuesto al cliente que corresponda.';d.append(note)}
  for(const p of g.rows){const row=document.createElement('div');row.className='hist-card';
   row.innerHTML='<div class="hist-top"><div><div class="hist-num">'+esc(p.numero)+'</div><div class="hist-cliente">'+esc(heading(p))+'</div><div class="hist-meta">'+esc(new Date(p.fecha).toLocaleDateString('es-AR'))+' · '+(p.data?.items?.length||0)+' ítems</div></div><div class="hist-total">'+esc(top.MareaOptions.label(p,lsGet("marea_trabajos",{})[p.id]))+'</div></div>';
   const actions=document.createElement('div');actions.className='hist-actions';const state=document.createElement('select');state.className='estado-select';state.setAttribute('aria-label','Estado de '+p.numero);for(const name of ESTADOS){const o=document.createElement('option');o.value=name;o.textContent=name[0].toUpperCase()+name.slice(1);o.selected=p.estado===name;state.append(o)}state.onchange=()=>{if(state.value==='aprobado'&&p.data?.alternativas){state.value=p.estado;top.MareaJobs.open(p.id);return}cambiarEstado(p.id,state.value)};actions.append(state);
   for(const [label,fn] of [['Abrir',abrirPresupuesto],['Seña y entrega',id=>top.MareaJobs.open(id)],['Duplicar',duplicarPresupuesto],['Eliminar',eliminarPresupuesto]]){const b=document.createElement('button');b.className='btn btn-secondary';b.textContent=label;b.onclick=()=>fn(p.id);actions.append(b)}row.append(actions);
   const move=document.createElement('div');move.className='folder-move';const input=document.createElement('input');input.placeholder='Asignar o cambiar cliente…';input.setAttribute('aria-label','Cliente de '+p.numero);input.setAttribute('list','folderClientOptions');input.value=folder(p);const assign=document.createElement('button');assign.className='btn btn-secondary';assign.textContent='Guardar cliente';assign.onclick=()=>{const name=input.value.trim();if(!name){toast('Escribí el nombre del cliente.');return}const all=getPresupuestos(),record=all.find(x=>x.id===p.id);if(!record)return;record.titulo=heading(record);record.clienteCarpeta=name;record.cliente=name;record.data={...record.data,titulo:record.titulo,clienteCarpeta:name,cliente:name};record.modificado=new Date().toISOString();lsSet('marea_presupuestos',all);saveCliente(name);if(currentPresupuestoId===record.id){client.value=name;title.value=record.titulo}opened.add(name.toLocaleLowerCase('es'));renderHistorial();toast('Presupuesto asignado a '+name)};move.append(input,assign);row.append(move);d.append(row);
  }root.append(d);
 }
 const options=document.createElement('datalist');options.id='folderClientOptions';for(const n of names){const o=document.createElement('option');o.value=n;options.append(o)}root.append(options);first=false;
};
const draft=lsGet('marea_draft',null);if(draft){client.dataset.projectId=draft.mareaProjectId||'';title.value=draft.titulo||(!Object.hasOwn(draft,'clienteCarpeta')?draft.cliente:'')||'';client.value=draft.clienteCarpeta||''}
renderHistorial();
})();
window.addEventListener('message',event=>{
 if(event.source!==parent || event.data?._mareaCmd!=='contactQuote')return;
 if(event.data.id)abrirPresupuesto(event.data.id);
 else if(event.data.name){
   if(!nuevoPresupuesto())return;
   const input=document.getElementById('cliente');
   input.value=event.data.name;input.dataset.projectId=event.data.projectId||'';document.getElementById('quoteTitle').value=event.data.projectTitle||'';
   input.dispatchEvent(new Event('input',{bubbles:true}));
 }else showTab('historial');
});
