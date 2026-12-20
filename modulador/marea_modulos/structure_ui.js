// Mueve los controles originales: un único valor por opción y sin duplicados.
(()=>{
 const $=id=>document.getElementById(id),section=$('base_mode').closest('section');
 section.querySelector('h2').textContent='Acceso rápido';
 const quick=document.createElement('div');quick.className='grid';quick.id='structure-quick';
 section.querySelector('h2').after(quick);
 for(const id of ['back_mode','top_mode','bottom_mode','base_mode','scribe_rail','scribe_lift'])quick.append($(id).closest('label'));
 const grip=document.createElement('label');
 grip.innerHTML='Retiro del piso para elevables (mm)<input id="lift_setback" type="number" min="1" max="50" step="0.1" required>';
 quick.append(grip);
 const gripNote=document.createElement('p');
 gripNote.className='note';
 gripNote.textContent='En alacenas suspendidas sin manija, la elevable inferior superpuesta usa el retiro del piso. Las superiores y embutidas llevan push-on. El retiro afecta todo el piso compartido. Podés elegir el agarre en cada espacio.';
 quick.append(gripNote);
 const capSection=$('cap_enabled').closest('section');
 quick.append($('cap_enabled').closest('label'));
 const capDetails=document.createElement('div');capDetails.id='structure-cap';
 capDetails.append(...capSection.querySelectorAll('.grid,p.note'));quick.after(capDetails);capSection.remove();
 const cover=document.createElement('div');cover.className='grid';
 cover.innerHTML='<label>Tapa lateral de terminación<select id="side_cover"><option value="none">Sin tapa lateral</option><option value="left">Izquierda</option><option value="right">Derecha</option><option value="both">Ambas</option></select></label><label>Espesor por lado (mm)<input id="side_cover_thickness" type="number" min="12" max="36" step="0.1"></label><p class="note" id="cover-width"></p>';
 for(const [s,label] of [['left','izquierda'],['right','derecha']]){
  cover.insertAdjacentHTML('beforeend',`<label data-side="${s}">Tapa ${label} · borde inferior<select id="cover_${s}_bottom"><option value="base">Sobre el zócalo</option><option value="floor">Hasta el piso</option></select></label><label data-side="${s}">Tapa ${label} · alineación<select id="cover_${s}_front"><option value="nominal">Profundidad nominal</option><option value="body">Al ras del casco</option><option value="front">Al ras del frente cerrado</option></select></label>`);
 }
 cover.insertAdjacentHTML('beforeend','<p class="note" id="cover-cut" role="status"></p>');
 cover.insertAdjacentHTML('beforeend','<label>Doble espesor frontal<select id="filler_side"><option value="none">Sin listones</option><option value="left">Izquierdo</option><option value="right">Derecho</option><option value="both">Ambos</option></select></label>');
 for(const [s,label] of [['left','izquierdo'],['right','derecho']]){
  for(const [key,title] of [['width','Ancho que completa el hueco'],['depth','Profundidad desde el frente']]){
   cover.insertAdjacentHTML('beforeend',`<label data-filler="${s}">Listón ${label} · ${title} (mm)<input id="filler_${s}_${key}" type="number" min="1" step="0.1"></label>`);
  }
 }
 cover.insertAdjacentHTML('beforeend','<p class="note" id="filler-guide">Con el ancho o la profundidad igual al espesor de placa se corta un solo listón. Si ambas medidas son mayores, se arma con frente y retorno en L.</p>');
 quick.after(cover);
 const receive=MareaEditor.receive.bind(MareaEditor);MareaEditor.receive=function(data){
  receive(data);
  $('cover-cut').textContent=(data.parts||[]).filter(p=>(p.name.startsWith('Tapa lateral ')||p.tag==='Dobles espesores')).map(p=>p.name+' · corte (alto × ancho de tira × espesor): '+(p.thickness_axis===1?[p.size[2],p.size[0],p.size[1]]:[p.size[2],p.size[1],p.size[0]]).map(v=>Number(v.toFixed(2))).join(' × ')+' mm').join(' / ');
 };
 for(const method of ['pending','invalid']){
  const old=MareaEditor[method].bind(MareaEditor);MareaEditor[method]=function(...args){$('cover-cut').textContent='';old(...args)};
 }
 const details=document.createElement('details');details.id='structure-details';details.className='wizard-advanced';
 const summary=document.createElement('summary');summary.textContent='Ajustes de casco, patas y zócalos';details.append(summary);
 for(const child of [...section.children])if(![quick,capDetails,cover].includes(child)&&child.tagName!=='H2')details.append(child);
 section.append(details);
 // La forma del módulo es secundaria en un mueble recto.
 const corner=$('corner-section'),shape=document.createElement('details');shape.className='wizard-advanced';
 const shapeTitle=document.createElement('summary');shapeTitle.textContent='Forma del módulo · recto / esquinero';shape.append(shapeTitle,...corner.childNodes);corner.append(shape);section.after(corner);
 const note=document.createElement('p');note.id='structure-cap-status';note.className='note';note.setAttribute('role','status');capDetails.append(note);
 const modeLabel=document.createElement('label');
 modeLabel.innerHTML='Medir ancho como<select id="width_mode"><option value="body">Ancho de casco</option><option value="finished">Ancho final con tapas y listones</option></select>';
 $('width').closest('label').before(modeLabel);
 function extensions(p){
  const over=p.cap_enabled ? Number(p.cap_overhang||0) : 0;
  return ['left','right'].reduce((sum,s)=>sum+Math.max(over,([s,'both'].includes(p.side_cover)?Number(p.side_cover_thickness):0)+([s,'both'].includes(p.filler_side)?Number(p['filler_'+s+'_width']):0)),0);
 }
 function state(){
  const visible=$('module_type').value==='cabinet' && $('front_system').value==='columns' && $('corner_type').value==='none' && ($('suspended').checked || columns.some(c=>[c,...(c.spaces||[])].some(s=>s.lift_grip==='recess')));
  grip.hidden=gripNote.hidden=!visible;
  $('lift_setback').disabled=!visible;
  const side=$('side_cover').value;
  cover.querySelectorAll('[data-side]').forEach(el=>el.hidden=side!=='both' && side!==el.dataset.side);
  $('side_cover_thickness').disabled=side==='none';
  const filler=$('filler_side').value;
  cover.querySelectorAll('[data-filler]').forEach(el=>{
   el.hidden=filler!=='both' && filler!==el.dataset.filler;
   el.querySelector('input').disabled=el.hidden;
  });
  $('filler-guide').hidden=filler==='none';
  const extra=extensions({filler_side:filler,filler_left_width:$('filler_left_width').value,filler_right_width:$('filler_right_width').value,side_cover:side,side_cover_thickness:$('side_cover_thickness').value,cap_enabled:$('cap_enabled').checked,cap_overhang:$('cap_overhang').value});
  const final=$('width_mode').value==='finished', input=Number($('width').value),body=input-(final?extra:0);
  $('width').closest('label').firstChild.textContent=final?'Ancho final (mm)':'Ancho de casco (mm)';
  $('cover-width').textContent='Casco '+body+' mm · Terminado '+(body+extra)+' mm.';
  const on=$('cap_enabled').checked;
  capDetails.hidden=!on;
  capDetails.querySelectorAll('input').forEach(el=>el.disabled=!on);
  const total=Number($('height').value),thickness=Number($('cap_thickness').value);
  note.textContent=on?`Alto total ${total} mm = cuerpo y apoyo ${total-thickness} mm + tapa ${thickness} mm.`:'';
  shape.open=$('corner_type').value!=='none';
 }
 $('cap_enabled').addEventListener('change',()=>{
  if($('cap_enabled').checked){$('top_mode').value='rails';$('top_mode').dispatchEvent(new Event('change',{bubbles:true}))}
 });
 $('top_mode').addEventListener('change',()=>{if($('top_mode').value!=='rails')$('cap_enabled').checked=false});
 const old=loadForm;loadForm=function(p,...args){
  $('lift_setback').value=p.lift_setback??10;
  $('width_mode').value=p.width_mode||'body';
  old(p,...args);
  if(p.width_mode==='finished')$('width').value=Number(p.width)+extensions(p);
  state();
 };
 const read=formData;formData=function(){
  const p=read();p.lift_setback=Number($('lift_setback').value);p.scribe_rail=p.scribe_rail && p.top_mode==='rails_vertical' && p.front_system==='columns' && $('corner_type').value==='none';p.width_mode=$('width_mode').value;
  if(p.width_mode==='finished')p.width=Math.round((p.width-extensions(p))*10000)/10000;
  return p;
 };
 $('form').addEventListener('change',state);$('form').addEventListener('input',state);
})();
