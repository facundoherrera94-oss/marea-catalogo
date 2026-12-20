(()=>{
 const $=id=>document.getElementById(id);let editing=false;
 function option(label,value){const el=document.createElement('option');el.textContent=label;el.value=value;return el}
 const section=document.createElement('section');section.dataset.editorTab='medidas';
 section.innerHTML=`<h2>Perfiles de opciones predeterminadas</h2><p class="note">Guarda toda la configuración actual: nombre, medidas, distribución, construcción, materiales, herrajes, cantos y ajustes de piezas. Aplicar un perfil reemplaza esos valores del formulario; el modelo cambia al pulsar Crear o Actualizar.</p><div class="grid"><label>Perfil<select id="profiles-list"><option value="">Elegir perfil…</option></select></label><label>Nombre del perfil<input id="profiles-name" maxlength="80" placeholder="Cocina con L de melamina"></label></div><div id="profiles-buttons"></div><p id="profiles-status" class="note" role="status"></p>`;
 $('category-section').after(section);
 function send(action){const id=$('profiles-list').value,name=$('profiles-name').value.trim();if(['load','copy','update','delete'].includes(action)&&!id){$('profiles-status').textContent='Elegí un perfil.';return}if(['save','copy','update'].includes(action)&&!name){$('profiles-status').textContent='Escribí un nombre.';return}if(['delete','update'].includes(action)&&!confirm(action==='delete'?'¿Eliminar este perfil?':'¿Reemplazar este perfil con las opciones actuales?'))return;sketchup.profiles_action(JSON.stringify({action,id,name,parameters:formData()}))}
 for(const [action,label] of [['load','Aplicar perfil'],['save','Guardar nuevo'],['update','Actualizar'],['copy','Duplicar'],['default','Usar al iniciar'],['delete','Eliminar']]){const b=document.createElement('button');b.type='button';b.textContent=label;b.onclick=()=>send(action);$('profiles-buttons').append(b)}
 let items=[];
 $('profiles-list').onchange=()=>{$('profiles-name').value=items.find(x=>x.id===$('profiles-list').value)?.name||''};
 const oldLoad=loadForm;loadForm=function(p,edit){editing=edit;oldLoad(p,edit)};
 window.MareaProfiles={
 receive(data){if(data.error){$('profiles-status').textContent=data.error;return}items=data.items||[];const selected=data.selected??$('profiles-list').value;$('profiles-list').replaceChildren(option('Opciones de fábrica / sin perfil',''));for(const item of items)$('profiles-list').append(option(item.name+(item.id===data.default_id?' · Al iniciar':''),item.id));$('profiles-list').value=selected;$('profiles-name').value=items.find(x=>x.id===selected)?.name||'';$('profiles-status').textContent=data.message||'Elegí un perfil o guardá las opciones actuales.'},
 loaded(data){const p={...formData(),...data.options};if(data.options.drawer_auto==null&&data.options.drawer_depth!=null)p.drawer_auto=false;loadForm(p,editing);window.MareaPreview?.schedule()}
 };
})();
