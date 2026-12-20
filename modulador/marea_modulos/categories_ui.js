// Categorías y bases independientes. No modifica la distribución al categorizar.
(()=>{
 const $=id=>document.getElementById(id),form=$('form');
 const css=document.createElement('style');css.textContent='[hidden]{display:none!important}#category-section{border:2px solid #a89377}#category-section button{margin-top:12px}';document.head.append(css);
 const defaults={plinth_shared:false,leg_auto:false,wall_brackets:false,wall_bracket_count:2,category:'free',module_type:'cabinet',suspended:false,plinth_cross_count:2,plinth_front_overhang:60,leg_plinth_left:false,leg_plinth_right:false};
 fields.push(...Object.keys(defaults));
 const category=document.createElement('section');category.id='category-section';
 category.innerHTML=`<h2>Tipo de trabajo</h2><div class="grid">
 <label>Categoría<select id="category"><option value="kitchen">Cocina</option><option value="wardrobe">Placard / vestidor</option><option value="free">Libre</option></select></label>
 <label>Qué querés crear<select id="module_type"><option value="cabinet">Mueble / módulo</option><option value="plinth">Zócalo independiente</option></select></label>
 <label id="preset-label">Configuración inicial<select id="category-preset"></select></label></div>
 <button type="button" id="apply-preset" style="margin-top:12px">Aplicar configuración inicial</button>
 <p class="note">Al elegir categoría o configuración se actualizan las medidas, la estructura y el interior. Los materiales y la marca se conservan.</p>
 <label class="check" id="advanced-label"><input type="checkbox" id="category-advanced"> Mostrar también opciones de otras categorías</label><p class="note" id="category-note"></p>`;
 form.prepend(category);
 const plinth=document.createElement('section');plinth.id='plinth-section';
 plinth.innerHTML=`<h2>Zócalo independiente · base compartida</h2><div class="grid">
 <label>Travesaños interiores<input id="plinth_cross_count" type="number" min="0" max="12" step="1" required></label>
 <label>Vuelo frontal del mueble al imantar (mm)<input id="plinth_front_overhang" type="number" min="0" max="300" step="0.1" required></label></div>
 <p class="note">Ancho, alto y profundidad son las medidas exteriores reales del bastidor. Cuatro lados y travesaños repartidos en espacios iguales; sin tapa ni piso. Usa el material de frentes. El vuelo frontal solo guía la colocación de los muebles, no cambia las piezas del zócalo.</p>
 <p class="note">Para apoyar varios muebles, crealos Sin base adicional. Al acercarlos con el imán al zócalo, su base sube hasta la cara superior. Cada módulo conserva su altura: por ejemplo, base de 100 + cuerpo de 720 = 820 mm. Las piezas largas no se dividen automáticamente. No hay unión permanente: mover o cambiar el zócalo no desplaza los muebles.</p>`;
 $('width').closest('section').after(plinth);
 const construction=$('base_mode').closest('section');
 const extras=document.createElement('div');extras.innerHTML=`<label class="check"><input id="plinth_shared" type="checkbox"> Reservar frente para zócalo corrido (conservar patas y apoyos)</label><label class="check"><input id="suspended" type="checkbox"> Módulo suspendido (sin apoyo inferior)</label><label class="check"><input id="leg_plinth_left" type="checkbox"> Zócalo lateral izquierdo para patas</label><label class="check"><input id="leg_plinth_right" type="checkbox"> Zócalo lateral derecho para patas</label><p class="note">Suspendido identifica el tipo de montaje; las escuadras se activan por separado. La altura sobre el piso se define al colocar el módulo.</p>`;construction.append(extras);
 const support=document.createElement('div');support.innerHTML='<label class="check"><input id="leg_auto" type="checkbox"> Patas automáticas: 4 hasta 800 mm / 6 para mayor ancho</label><label class="check"><input id="wall_brackets" type="checkbox"> Escuadras aleteadas para colgar</label><label>Cantidad de escuadras<input id="wall_bracket_count" type="number" min="2" max="8" step="1" required></label><p class="note">Patas plásticas: altura inicial 105 mm, editable. Escuadras esquemáticas en la parte trasera superior, computadas como accesorios.</p>';construction.append(support);
 const presetOptions={kitchen:[['base','Bajo mesada con patas'],['wall','Alacena suspendida'],['wall_double','Alacena · 2 puertas arriba/abajo'],['corner_blind_left','Esquinero ciego izquierdo'],['corner_blind_right','Esquinero ciego derecho'],['corner_l','Esquinero en L'],['corner_diagonal','Esquinero diagonal'],['tower','Columna / despensa']],wardrobe:[['sliding','Placard cerrado · Euro Classic'],['wardrobe','Placard cerrado · puertas batientes']],free:[['free','Módulo libre']]};
 let editing=false,dimensions={};
 function options(){const old=$('category-preset').value;$('category-preset').replaceChildren();for(const [value,label] of presetOptions[$('category').value]||presetOptions.free){const o=document.createElement('option');o.value=value;o.textContent=label;$('category-preset').append(o)}if([...$('category-preset').options].some(o=>o.value===old))$('category-preset').value=old}
 function hide(node,yes){node.hidden=yes;node.querySelectorAll('input,select,button').forEach(el=>{if(yes){if(!el.hasAttribute('data-category-disabled'))el.dataset.categoryDisabled=String(el.disabled);el.disabled=true}else if(el.hasAttribute('data-category-disabled')){el.disabled=el.dataset.categoryDisabled==='true';delete el.dataset.categoryDisabled}})}
 function state(){
   // Restore our disabling before the normal construction rules run.
   document.querySelectorAll('[data-category-disabled]').forEach(el=>{el.disabled=el.dataset.categoryDisabled==='true';delete el.dataset.categoryDisabled});
   constructionState();
   const base=$('module_type').value==='plinth',kitchen=$('category').value==='kitchen',all=$('category-advanced').checked;
   hide(plinth,!base);$('height').min=base?'40':'150';$('height').max=base?'300':'3000';
   const bodySections=[$('front_system').closest('section'),construction,$('columns').closest('section'),loftSection,$('brand').closest('section'),$('drawer_side_gap').closest('section')];
   bodySections.forEach(s=>hide(s,base));
   hide($('back').closest('label'),base);
   hide($('material').closest('label'),base);
   $('front_material').closest('label').firstChild.textContent=base?'Material del zócalo':'Material de frentes';
   if(!base){
     hide(loftSection,$('category').value!=='wardrobe');
     hide($('front_system').closest('section'),kitchen&&!all&&$('front_system').value!=='euro_classic');
     for(const el of document.querySelectorAll('[data-rod],[data-space-field^="rod_"]')){
       const area=el.closest('.marea-space')||el.closest('.col');const mode=area?.querySelector('[data-rod="rod_mode"],[data-space-field="rod_mode"]');
       hide(el.closest('label'),$('category').value!=='wardrobe');
     }
   }
   hide($('preset-label'),base);$('apply-preset').hidden=true;$('advanced-label').hidden=base;
   $('base_mode').disabled=base||$('suspended').checked;
   $('leg_auto').disabled=base||$('base_mode').value!=='legs';
   if($('leg_auto').checked&&$('base_mode').value==='legs')$('leg_count').value=Number($('width').value)<=800?4:6;
   $('leg_count').disabled=base||$('base_mode').value!=='legs'||$('leg_auto').checked;
   $('plinth_shared').disabled=base||$('base_mode').value==='none';
   $('wall_brackets').disabled=base;
   $('wall_bracket_count').disabled=base||!$('wall_brackets').checked;
   for(const id of ['leg_plinth_left','leg_plinth_right'])$(id).disabled=base||$('base_mode').value!=='legs';
   if(!base&&$('base_mode').value==='legs'&&($('leg_plinth_left').checked||$('leg_plinth_right').checked))$('base_setback').disabled=false;
   $('build').textContent=editing?(base?'Actualizar zócalo':'Actualizar módulo'):(base?'Crear zócalo':'Crear módulo');
   $('category-note').textContent=base?'Base independiente: podés editarla, guardarla como plantilla y colocar varios muebles encima.':kitchen?'Cocina: fajas, patas, zócalos, alacenas, puertas y cajones. Las opciones de placard ya utilizadas permanecen visibles.':$('category').value==='wardrobe'?'Placard: baulera, barrales simples o dobles, estantes, cajones y puertas batientes o corredizas.':'Libre: todas las opciones disponibles para combinar estructura, espacios, estantes, cajones, puertas y barrales.';
 }
 const oldLoad=loadForm;loadForm=function(p,edit){editing=edit;dimensions={};oldLoad({...defaults,...p},edit);options();state()};
 const oldRender=renderColumns;renderColumns=function(){oldRender();state()};
 $('category').addEventListener('change',()=>{
   if($('category').value!=='wardrobe'){
    $('loft_mode').value='none';for(const c of columns){c.rod_mode='none';for(const s of c.spaces||[])s.rod_mode='none'}
   }
   options();renderColumns();state();
 });
 $('width').addEventListener('input',state);
 $('category-advanced').addEventListener('change',state);
 $('module_type').addEventListener('change',()=>{
   const now=$('module_type').value,previous=now==='plinth'?'cabinet':'plinth';
   dimensions[previous]=Object.fromEntries(['width','height','depth'].map(k=>[k,$(k).value]));
   const next=dimensions[now]||(now==='plinth'?{width:2400,height:100,depth:500}:{width:800,height:800,depth:500});
   Object.entries(next).forEach(([k,v])=>$(k).value=v);state();window.MareaPreview?.schedule();
 });
 $('suspended').addEventListener('change',()=>{if($('suspended').checked)$('base_mode').value='none';state();window.MareaPreview?.schedule()});
 form.addEventListener('change',state);
 $('apply-preset').onclick=()=>{
   const p=formData(),kind=$('category-preset').value;
   Object.assign(p,{cap_enabled:false,corner_type:'none',part_adjustments:{},handle_style:'none',gola_generate:true,plinth_shared:false,module_type:'cabinet',suspended:false,width:800,height:800,depth:580,back:3,drawer_depth:500,drawer_bottom:3,back_mode:'overlay',top_mode:'panel',top_fit:'between',bottom_mode:'between',left_side:true,right_side:true,base_mode:'none',base_height:105,leg_auto:false,wall_brackets:false,wall_bracket_count:2,base_setback:60,base_side_setback:0,leg_count:4,leg_setback:50,leg_plinth:false,leg_plinth_left:false,leg_plinth_right:false,loft_mode:'none',front_system:'columns',sliding_leaves:2,edge_overrides:{},columns:[{kind:'shelves',shelves:2,doors:2,drawers:3,width:0,rod_mode:'none'}]});
   if(kind==='base')Object.assign(p,{height:820,depth:580,top_mode:'rails_vertical',rail_width:80,base_mode:'legs',leg_plinth:true,leg_auto:true});
   if(kind==='wall')Object.assign(p,{height:700,depth:350,suspended:true,back_mode:'inset',wall_brackets:true,columns:[{kind:'shelves',shelves:1,doors:2,drawers:3,width:0,rod_mode:'none'}]});
   if(kind==='wall_double')Object.assign(p,{height:800,depth:350,suspended:true,back_mode:'overlay',wall_brackets:true,drawer_depth:250,columns:[{kind:'spaces',width:0,spaces:[{height:'*',kind:'shelves',shelves:0,doors:1,door_fit:'overlay',door_swing:'up',pistons:2,rod_mode:'none'},{height:'*',kind:'shelves',shelves:0,doors:1,door_fit:'overlay',door_swing:'up',pistons:2,rod_mode:'none'}]}]});
   if(kind.startsWith('corner_'))Object.assign(p,{corner_type:kind.slice(7),width:kind.includes('blind')?1100:1000,depth:kind.includes('blind')?580:1000,height:820,corner_arm_depth:580,corner_blind_width:600,corner_shelves:1,corner_doors:true,top_mode:'rails_vertical',rail_width:80,base_mode:'legs',leg_plinth:false,leg_auto:false,leg_count:6,handle_style:'none',loft_mode:'none'});
   if(kind==='tower')Object.assign(p,{width:600,height:2100,depth:580,base_mode:'legs',leg_plinth:true,leg_auto:true,columns:[{kind:'shelves',shelves:5,doors:2,drawers:3,width:0,rod_mode:'none'}]});
   if(['wardrobe','sliding'].includes(kind))Object.assign(p,{width:1800,height:2200,depth:650,loft_mode:'divided',loft_clear_height:400,front_system:kind==='sliding'?'euro_classic':'columns',columns:Array.from({length:2},()=>({kind:'shelves',shelves:3,doors:kind==='sliding'?0:2,drawers:3,width:0,rod_mode:'none'}))});
   loadForm(p,editing);window.MareaPreview?.schedule();
 };
})();
