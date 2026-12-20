(()=>{
 const $=id=>document.getElementById(id);
 const defaults={filler_side:"none",filler_left_width:18,filler_right_width:18,filler_left_depth:50,filler_right_depth:50,side_cover:"none",cover_right_front:"nominal",cover_right_bottom:"base",cover_left_front:"nominal",cover_left_bottom:"base",side_cover_thickness:18,drawer_auto:true,cap_enabled:false,cap_thickness:18,cap_material:'Blanco MDF',cap_overhang:0,screws_enabled:false,screw_spacing:200,screw_edge_margin:50,screw_length:50,screw_diameter:4};
 fields.push(...Object.keys(defaults));
 const auto=document.createElement('label');auto.className='check';auto.innerHTML='<input id="drawer_auto" type="checkbox"> Elegir corredera automáticamente (250 a 500 mm)';$('drawer_depth').closest('.grid').before(auto);
 const note=document.createElement('p');note.className='note';note.textContent='Elige la más larga que entra después de descontar frente, fondo y reserva trasera. Las dos correderas se computan como un par en OpenCutList.';auto.after(note);
 const cap=document.createElement('section');cap.dataset.editorTab='estructura';cap.innerHTML='<h2>Tapa adicional dentro del alto total</h2><label class="check"><input id="cap_enabled" type="checkbox"> Agregar tapa encima de las fajas horizontales</label><div class="grid"><label>Espesor tapa (mm)<input id="cap_thickness" type="number" min="12" max="60"></label><label>Material tapa<input id="cap_material" maxlength="80"></label><label>Vuelo frontal y laterales (mm)<input id="cap_overhang" type="number" min="0" max="100"></label></div><p class="note">Se descuenta el espesor de la tapa del alto del casco. Fijación desde abajo; sin tornillos en la cara superior. Elegí Dos fajas horizontales. Para varios módulos usá Mesada de conjunto en la barra Marea.</p>';
 $('base_mode').closest('section').after(cap);
 const screws=document.createElement('section');screws.dataset.editorTab='frentes';screws.innerHTML='<h2>Tornillería de armado</h2><label class="check"><input id="screws_enabled" type="checkbox"> Estimar tornillos del casco y tapa</label><div class="grid"><label>Diámetro (mm)<input id="screw_diameter" type="number" min="3" max="7" step="0.5"></label><label>Largo de unión (mm)<input id="screw_length" type="number" min="30" max="70" step="1"></label><label>Separación máxima (mm)<input id="screw_spacing" type="number" min="80" max="500"></label><label>Retiro desde extremos (mm)<input id="screw_edge_margin" type="number" min="20" max="100"></label></div><p class="note">Estimación por encuentros de placas rectas. Fondos finos: 3 × 16 mm; tapa: largo limitado para no atravesarla. Incluye cajas y fijación de frentes de cajones. Sin tornillos de herrajes ni perforaciones. Revisá según tu forma de armado.</p>';
 $('brand').closest('section').after(screws);
 function state(){ $('drawer_depth').disabled=$('drawer_auto').checked;document.querySelectorAll('#cap_thickness,#cap_material,#cap_overhang').forEach(el=>el.disabled=!$('cap_enabled').checked);screws.querySelector('.grid').hidden=!$('screws_enabled').checked;screws.querySelectorAll('.grid input').forEach(el=>el.disabled=!$('screws_enabled').checked) }
 const old=loadForm;loadForm=function(p,edit){old({...defaults,...p,drawer_auto:p.drawer_auto??(p.drawer_depth==null)},edit);state()};$('form').addEventListener('change',state);
 const status=document.createElement('p');status.id='slide-status';status.className='note';$('manufacturing-panel').prepend(status);
 const receive=MareaEditor.receive.bind(MareaEditor);MareaEditor.receive=function(data){receive(data);const info=(data.drawer_lengths||[]).map(d=>d.name+' · corredera '+d.length+' mm (1 par)');
  for(const q of data.parts||[]){
   if(q.lift_grip==='push')info.push(q.name+' · Push-on');
   if(q.name==='Piso' && q.machining_note)info.push(q.machining_note);
   if(q.name.endsWith(' Cubiertero Contrafrente')){
    const width=q.size[0]+2*q.size[1];
    info.push(q.name.replace(' Contrafrente','')+' · '+Number(width.toFixed(2))+' mm de ancho × '+Number(q.size[2].toFixed(2))+' mm de alto');
   }
  }
  status.textContent=data.error?'':info.join(' · ')};
 for(const method of ['pending','invalid']){const prev=MareaEditor[method].bind(MareaEditor);MareaEditor[method]=function(...args){status.textContent='';prev(...args)}}
})();
