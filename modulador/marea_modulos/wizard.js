// Flujo único: las etapas siguientes se habilitan después de validarlas en Ruby.
(()=>{
 const $=id=>document.getElementById(id),form=$('form');
 const stages=[['inicio','Tipo de mueble','Elegí una configuración inicial o recuperá un mueble guardado.'],['medidas','Medidas','Definí las medidas exteriores y el espesor de las placas.'],['estructura','Estructura y apoyo','Elegí fondo, techo, fajas, patas o zócalo y tapa.'],['interior','Distribución interior','Organizá las columnas, estantes y cajones.'],['frentes','Frentes y herrajes','Configurá puertas, manijas, correderas y tornillería.'],['materiales','Materiales y terminaciones','Asigná materiales y revisá los cantos.'],['revision','Revisión final','Revisá el resumen y las medidas antes de crear el mueble.']];
 let steps=stages,current=0,completed=new Set(),request=null,sequence=0,revision=0,approved=null,editing=false,routing=false,presetPending=false,loading=false,observed=null;
 $('editor-tabs').hidden=true;
 const nav=document.createElement('nav');nav.id='wizard-nav';nav.setAttribute('aria-label','Pasos para configurar el mueble');$('editor-tabs').after(nav);
 const banner=document.createElement('div');banner.id='wizard-banner';banner.innerHTML='<p id="wizard-progress"></p><h2 id="wizard-title" tabindex="-1"></h2><p id="wizard-description"></p><p id="wizard-message" role="status" aria-live="polite"></p>';document.querySelector('main').prepend(banner);
 const assign=(id,key)=>{const el=$(id);if(el)el.closest('section').dataset.editorTab=key};
 assign('category','inicio');assign('profiles-list','inicio');assign('templates-list','inicio');assign('corner_type','estructura');assign('parts-refresh','materiales');
 // Guardados y ajustes especializados se despliegan solo cuando se necesitan.
 function advancedSection(id,title){const s=$(id)?.closest('section');if(!s)return;const detail=document.createElement('details');detail.className='wizard-advanced';const summary=document.createElement('summary');summary.textContent=title;detail.append(summary,...s.childNodes);s.append(detail)}
 advancedSection('profiles-list','Mis perfiles de trabajo');advancedSection('templates-list','Mis muebles guardados · importar / exportar');advancedSection('parts-refresh','Avanzado · ajustes individuales de piezas');advancedSection('refresh_edges','Avanzado · cantos por pieza');
 const cs=$('category-section');form.prepend(cs);cs.after($('templates-list').closest('section'),$('profiles-list').closest('section'));
 const handleSection=$('handle_style').closest('section');const firstFront=form.querySelector('section[data-editor-tab="frentes"]');if(firstFront && firstFront!==handleSection)firstFront.before(handleSection);
 const gallery=document.createElement('button');gallery.type='button';gallery.textContent='Abrir catálogo visual…';gallery.onclick=()=>sketchup.open_catalog();cs.append(gallery);
 const intro=document.createElement('p');intro.className='wizard-intro';intro.textContent='La vista previa te acompaña durante todo el proceso. Podés volver a pasos anteriores; si cambiás algo, revisaremos nuevamente los pasos que dependen de ese cambio.';$('category-section').prepend(intro);
 const review=document.createElement('section');review.id='wizard-review';review.dataset.editorTab='revision';review.innerHTML='<h2>Tu mueble, antes de generar</h2><dl id="wizard-summary"></dl><h3>Comprobación del diseño</h3><p id="wizard-check-status">Revisando…</p><ul id="wizard-issues"></ul><button type="button" id="wizard-recheck">Comprobar nuevamente</button><p class="note">Las medidas finales de puertas y cajones permanecen visibles junto a la vista previa. Los controles geométricos no sustituyen la comprobación del herraje real.</p><p class="note">Al crear el módulo, ubicá el mueble con un clic en SketchUp. Para agregar una mesada a varios módulos, seleccioná después los muebles y usá Mesada de conjunto en la barra Marea.</p>';form.append(review);
 const describe=document.createElement('button');
 describe.type='button';describe.textContent='Descripción del trabajo…';
 describe.onclick=()=>sketchup.describe_draft(JSON.stringify(formData()));
 review.append(describe);
 const bar=document.querySelector('.bar');bar.querySelector('span')?.remove();const back=document.createElement('button');back.id='wizard-back';back.type='button';back.textContent='← Atrás';const next=document.createElement('button');next.id='wizard-next';next.type='button';bar.prepend(back);bar.append(next);
 function key(){return steps[current][0]}
 function fingerprint(){return JSON.stringify(formData())}
 function reachable(i){return editing||i===0||steps.slice(0,i).every(s=>completed.has(s[0]))}
 function say(text,error=false){$('wizard-message').textContent=text;$('wizard-message').classList.toggle('wizard-error',error)}
 function controls(){
  nav.replaceChildren();steps.forEach(([id,label],i)=>{const b=document.createElement('button');b.type='button';b.dataset.step=id;b.textContent=(editing?'':completed.has(id)?'✓ ':`${i+1}. `)+label;b.disabled=!reachable(i)||!!request;b.setAttribute('aria-current',i===current?'step':'false');b.title=b.disabled?'Completá los pasos anteriores':label;b.onclick=()=>show(i);nav.append(b)});
  $('wizard-progress').textContent=editing?'Editar módulo · elegí cualquier pestaña':`Paso ${current+1} de ${steps.length}`;$('wizard-title').textContent=steps[current][1];$('wizard-description').textContent=steps[current][2];back.disabled=current===0||!!request;
  next.hidden=key()==='revision';next.disabled=!!request;next.textContent=request?'Comprobando…':editing?'Revisar y actualizar →':current===steps.length-2?'Revisar mueble →':'Continuar →';
  $('build').hidden=key()!=='revision';$('build').disabled=key()!=='revision'||!!request||approved!==fingerprint();$('build').textContent=editing?'Actualizar módulo en SketchUp':'Crear módulo en SketchUp';
 }
 function show(index,focus=true){
  if(index<0||index>=steps.length||!reachable(index)||request)return;
  current=index;routing=true;MareaEditor.activate(key());routing=false;
  $('corner-section').hidden=$('module_type').value==='plinth';document.body.dataset.wizardStep=key();$('editor-context').inert=key()!=='interior';$('error').textContent='';say('');controls();document.querySelector('main').scrollTop=0;
  if(focus)$('wizard-title').focus();
  if(key()==='revision'){summary();validate(false)}
 }
 function summary(){
  const p=formData(),out=$('wizard-summary');out.replaceChildren();
  const selected=id=>$(id)?.selectedOptions?.[0]?.textContent||'';
  const rows=[['Mueble',p.name+' · '+selected('category'), 'medidas'],['Medidas',`${$('width').value} × ${p.height} × ${p.depth} mm (${p.width_mode==='finished'?'ancho final':'ancho de casco'} × alto × profundidad)`, 'medidas'],['Placas',`${p.thickness} mm · fondo ${p.back_mode==='none'?'sin fondo':p.back+' mm'}`, 'medidas'],['Estructura',selected('top_mode')+' · '+selected('base_mode')+(p.cap_enabled?` · tapa de ${p.cap_thickness} mm incluida en el alto`:''),'estructura'],['Interior',p.module_type==='plinth'?'Zócalo independiente':p.corner_type!=='none'?selected('corner_type'):p.columns.length+' columna(s): '+p.columns.map(c=>c.kind==='spaces'?(c.spaces||[]).length+' espacios':c.kind==='drawers'?(c.drawers||0)+' cajones':c.kind==='mixed'?'cajones y estantes':(c.shelves||0)+' estantes / '+(c.doors||0)+' puertas').join(' · '),'interior'],['Frentes y herrajes',selected('front_system')+' · '+p.brand+' · correderas '+(p.drawer_auto?'automáticas':p.drawer_depth+' mm'),'frentes'],['Materiales',p.material+' · frentes '+p.front_material+(p.cap_enabled?' · tapa '+p.cap_material:''),'materiales']];
  for(const [label,value,target]of rows){if(!steps.some(s=>s[0]===target))continue;const dt=document.createElement('dt');dt.textContent=label;const dd=document.createElement('dd');const text=document.createElement('span');text.textContent=value;const edit=document.createElement('button');edit.type='button';edit.textContent='Cambiar';edit.onclick=()=>show(steps.findIndex(s=>s[0]===target));dd.append(text,edit);out.append(dt,dd)}
 }
 function dirty(){
  if(loading)return;observed=fingerprint();revision++;request=null;approved=null;
  for(const s of steps.slice(current))completed.delete(s[0]);
  if(key()==='revision'){$('wizard-check-status').textContent='Hay cambios pendientes: volvé al paso que querés corregir y continuá para validar.';say('El diseño cambió. Revisá los pasos antes de generar.',true)}
  controls();
 }
 function validate(advance){
  if(request)return;
  if(presetPending){say('Aplicá la configuración inicial elegida antes de continuar.',true);$('apply-preset').focus();return}
  const sections=[...form.querySelectorAll('section[data-editor-tab]')].filter(s=>s.dataset.editorTab===key());
  for(const section of sections)for(const el of section.querySelectorAll('input,select,textarea')){if(el.disabled||el.closest('[hidden]')||el.closest('.corner-hidden'))continue;if(!el.checkValidity()){el.closest('details')?.setAttribute('open','');el.reportValidity();say('Completá el campo marcado para continuar.',true);return}}
  if(!window.sketchup?.wizard_validate){say('Abrí este asistente desde SketchUp para validar el paso.',true);return}
  request={id:++sequence,revision,step:key(),snapshot:fingerprint(),advance};controls();say('Comprobando este paso…');
  if(key()==='revision'){$('wizard-check-status').textContent='Comprobando medidas y cruces de piezas…';$('wizard-issues').replaceChildren()}
  sketchup.wizard_validate(JSON.stringify({id:request.id,step:request.step,parameters:formData()}));
 }
 $('wizard-recheck').onclick=()=>validate(false);
 back.onclick=()=>show(current-1);next.onclick=()=>editing?show(steps.findIndex(s=>s[0]==='revision')):validate(true);
 form.addEventListener('input',dirty);form.addEventListener('change',dirty);
 $('category').addEventListener('change',()=>{if($('module_type').value==='cabinet')$('apply-preset').onclick();presetPending=false;resetSteps();current=0;show(0)});$('category-preset').addEventListener('change',()=>{$('apply-preset').onclick();presetPending=false;current=0;show(0)});$('module_type').addEventListener('change',()=>{resetSteps();current=0;show(0)});
 function flow(){return stages.filter(s=>!($('module_type').value==='plinth'&&['interior','frentes'].includes(s[0]))&&!($('corner_type').value!=='none'&&s[0]==='interior'))}
 function resetSteps(){steps=flow();completed=new Set();approved=null;request=null;revision++}
 $('corner_type').addEventListener('change',()=>{const active=key();steps=flow();current=Math.max(0,steps.findIndex(s=>s[0]===active));controls()});
 const previousLoad=loadForm;loadForm=function(p,edit){loading=true;previousLoad(window.moduleNumber?{...p,name:window.moduleNumber}:p,edit);loading=false;editing=!!edit;intro.textContent=editing?'Podés entrar directamente a cualquier pestaña. Revisar y actualizar comprueba el módulo completo antes de guardar. Elegir una configuración inicial reemplaza las medidas y la distribución en este formulario.':'Completá cada paso para habilitar el siguiente. Podés volver a lo ya completado.';presetPending=false;resetSteps();current=editing?1:0;observed=fingerprint();show(current,false)};
 // También invalidar cambios que se hacen con botones del editor, sin evento input.
 const schedule=MareaPreview.schedule.bind(MareaPreview);MareaPreview.schedule=function(...args){if(!loading&&observed!==null&&observed!==fingerprint())dirty();return schedule(...args)};
 form.addEventListener('submit',e=>{if(key()!=='revision'||approved!==fingerprint()||request){e.preventDefault();e.stopImmediatePropagation();say('Completá los pasos y la revisión final antes de crear.',true)}},true);
 const oldUnlock=unlock;unlock=function(){oldUnlock();controls()};
 window.MareaWizard={
  allowEditor(target){if(loading)return false;if(routing)return true;const mapped=target==='plantillas'?'inicio':target==='piezas'?'materiales':target;const i=steps.findIndex(s=>s[0]===mapped);if(i>=0&&reachable(i)&&!request)show(i);return false},
  receive(result){if(!request||result.id!==request.id)return;const req=request;request=null;if(req.revision!==revision||req.snapshot!==fingerprint()){approved=null;controls();say('Los datos cambiaron. Volvé a continuar para comprobarlos.',true);return}
   if(result.error||!result.ok){approved=null;say(result.error||'Revisá los datos de este paso.',true);if(key()==='revision')$('wizard-check-status').textContent=result.error||'Hay datos por corregir.';controls();return}
   completed.add(req.step);say('Paso comprobado.');
   if(req.step==='revision'){approved=req.snapshot;$('wizard-check-status').textContent=`Diseño comprobado · ${result.parts_count} piezas de placa.`;const list=$('wizard-issues');list.replaceChildren();for(const issue of result.issues||[]){const li=document.createElement('li');li.textContent=issue.message;li.className='manufacturing-'+issue.level;list.append(li)}}
   controls();if(req.advance)show(current+1);
  },
  state(){return {step:key(),completed:[...completed],pending:!!request,approved:approved===fingerprint()}}
 };
 const focusTemplates=MareaTemplates.focus;MareaTemplates.focus=function(){show(0);$('templates-list').closest('.wizard-advanced').open=true;focusTemplates()};
 // Las operaciones del alzado solo están disponibles en Distribución interior.
 const oldChoose=MareaEditor.receive.bind(MareaEditor);MareaEditor.receive=function(data){oldChoose(data);$('editor-context').inert=key()!=='interior'};
 controls();
})();
