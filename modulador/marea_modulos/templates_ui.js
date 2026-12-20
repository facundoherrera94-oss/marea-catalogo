(()=>{
 const section=document.createElement('section');section.id='templates-section';
 section.innerHTML='<details id="templates-details"><summary>Plantillas de Marea</summary><p class="note">Guardá la configuración del formulario para reutilizarla. Cargar una plantilla reemplaza las opciones del formulario; el mueble se genera al pulsar Crear o Actualizar.</p><label>Plantillas guardadas<select id="templates-list"><option value="">Cargando…</option></select></label><p id="templates-dimensions" class="note"></p><label>Nombre de plantilla<input id="templates-name" maxlength="80" placeholder="Ej.: Bajo mesada 3 cajones"></label><div class="templates-buttons"><button type="button" data-template="load">Cargar seleccionada</button><button type="button" data-template="save">Guardar como nueva</button><button type="button" data-template="update">Actualizar seleccionada</button><button type="button" data-template="copy">Duplicar seleccionada</button><button type="button" data-template="delete">Eliminar seleccionada</button></div><div class="templates-buttons"><button type="button" data-template="export">Exportar todas</button><button type="button" data-template="import">Importar archivo</button><button type="button" data-template="list">Actualizar lista</button></div><p class="note">Para una variante, duplicá la plantilla y luego cargá la copia. Exportar genera un archivo JSON para respaldo o para otra computadora. Se guardan parámetros y nombres de materiales; las texturas y los cambios manuales de geometría no forman parte de la plantilla.</p><p id="templates-status" class="note" role="status"></p></details>';
 document.getElementById('form').before(section);
 const style=document.createElement('style');style.textContent='.templates-buttons{display:flex;gap:8px;flex-wrap:wrap;margin-top:12px}.templates-buttons button{font-size:12px;padding:9px 11px}#templates-status{white-space:pre-wrap}';document.head.append(style);
 const select=document.getElementById('templates-list'),name=document.getElementById('templates-name'),status=document.getElementById('templates-status');
 let items=[],busy=false;
 function state(){
   for(const b of section.querySelectorAll('button'))b.disabled=busy||(['load','update','copy','delete'].includes(b.dataset.template)&&!select.value);
   select.disabled=busy;name.disabled=busy;
   const item=items.find(i=>i.id===select.value);document.getElementById('templates-dimensions').textContent=item?`${item.width} × ${item.height} × ${item.depth} mm (ancho × alto × profundidad)`:'Todavía no seleccionaste una plantilla.';
 }
 select.onchange=()=>{const item=items.find(i=>i.id===select.value);name.value=item?item.name:'';state()};
 function send(action){
   const payload={action,id:select.value,name:name.value.trim()};
   if(['save','update'].includes(action)){
     if(!document.getElementById('form').reportValidity())return;
     if(!payload.name){status.textContent='Escribí un nombre para la plantilla.';name.focus();return}
     payload.parameters=window.formData();
   }
   if(action==='copy'){
     const item=items.find(i=>i.id===select.value);
     payload.name=window.prompt('Nombre de la copia:',(item?.name||'Plantilla').slice(0,65)+' — copia');
     if(payload.name===null)return;
   }
   if(!window.sketchup?.templates_action){status.textContent='Abrí Plantillas desde SketchUp.';return}
   busy=true;state();status.textContent='Procesando…';window.sketchup.templates_action(JSON.stringify(payload));
 }
 section.querySelectorAll('button').forEach(b=>b.onclick=()=>send(b.dataset.template));
 window.MareaTemplates={
   receive(data){
     busy=false;
     if(data.items){
       const old=data.selected??select.value;items=data.items;select.replaceChildren();
       const placeholder=document.createElement('option');placeholder.value='';placeholder.textContent=items.length?'Elegí una plantilla…':'Aún no hay plantillas';select.append(placeholder);
       for(const item of items){const o=document.createElement('option');o.value=item.id;o.textContent=item.name;select.append(o)}
       select.value=items.some(i=>i.id===old)?old:'';
       const selected=items.find(i=>i.id===select.value);if(data.selected!==undefined&&data.selected!==null)name.value=selected?.name||'';
     }
     status.textContent=data.error||data.message||'Guardá tu primera configuración o importá un respaldo.';status.style.color=data.error?'#a52920':'';state();
   },
   loaded(data){
     window.loadForm(data.parameters,data.edit);
     document.getElementById('edge_editor').hidden=true;
     for(const id of ['classic_summary','rods_summary','error'])document.getElementById(id).textContent='';
     name.value=data.name;
   },
   focus(){document.getElementById('templates-details').open=true;section.scrollIntoView({behavior:'smooth'});select.focus()}
 };
 state();
})();
