// Editor por secciones y alzado interactivo. No escribe geometría en SketchUp.
(()=>{
 const $=id=>document.getElementById(id),clone=x=>JSON.parse(JSON.stringify(x));
 const form=$('form'),panel=$('marea-preview');let tab='medidas',selected={column:0,space:null},data=null,ready=false,shelf=null,history=[];
 const tabs=[['medidas','Medidas'],['estructura','Estructura'],['interior','Interior'],['frentes','Frentes y herrajes'],['materiales','Materiales y cantos'],['piezas','Piezas'],['plantillas','Plantillas']];
 const nav=document.createElement('nav');nav.id='editor-tabs';nav.setAttribute('aria-label','Configuración del módulo');document.querySelector('header').after(nav);
 const mapping={medidas:['width','category'],estructura:['base_mode','plinth_cross_count'],interior:['columns','loft_mode'],frentes:['front_system','brand','handle_style','drawer_side_gap'],materiales:['material','refresh_edges'],piezas:['parts-refresh'],plantillas:['templates-list']};
 for(const [key,ids] of Object.entries(mapping))for(const id of ids)$(id).closest('section').dataset.editorTab=key;
 $('width').closest('section').after($('category-section'));
 $('columns').closest('section').after($('loft_mode').closest('section'));
 for(const section of document.querySelectorAll('[data-editor-tab]')){
   const notes=[...section.querySelectorAll(':scope > p.note')];
   if(notes.length){const help=document.createElement('details');help.className='editor-help';const summary=document.createElement('summary');summary.textContent='Ayuda y criterios de construcción';help.append(summary,...notes);section.append(help)}
 }
 for(const [key,label] of tabs){const b=document.createElement('button');b.type='button';b.textContent=label;b.dataset.tab=key;b.onclick=()=>activate(key);nav.append(b)}
 function activate(key){if(window.MareaWizard&&!MareaWizard.allowEditor(key))return;tab=key;document.querySelectorAll('[data-editor-tab]').forEach(s=>s.classList.toggle('editor-inactive',s.dataset.editorTab!==key));nav.querySelectorAll('button').forEach(b=>b.setAttribute('aria-pressed',String(b.dataset.tab===key)));document.querySelector('main').scrollTop=0;if(key==='plantillas')$('templates-details').open=true;}
 // Keep native validation useful even when the invalid field is in another section.
 form.addEventListener('invalid',e=>{const s=e.target.closest('[data-editor-tab]');if(s)activate(s.dataset.editorTab);const d=e.target.closest('details');if(d)d.open=true;const c=e.target.closest('.col');if(c){selected.column=[...$('columns').children].indexOf(c);showColumn()}},true);
 const oldFocus=window.MareaTemplates.focus;window.MareaTemplates.focus=()=>{activate('plantillas');oldFocus()};
 const picker=document.createElement('div');picker.id='column-picker';$('columns').before(picker);
 function showColumn(){selected.column=Math.max(0,Math.min(selected.column,columns.length-1));picker.replaceChildren();document.querySelectorAll('#columns>.col').forEach((c,i)=>{c.classList.toggle('editor-inactive',i!==selected.column);const b=document.createElement('button');b.type='button';b.textContent='Columna '+(i+1);b.setAttribute('aria-pressed',String(i===selected.column));b.onclick=()=>{selected={column:i,space:null};shelf=null;showColumn();draw();context()};picker.append(b)})}
 const previousRender=renderColumns;renderColumns=function(){previousRender();showColumn()};
 const oldLoad=loadForm;loadForm=function(...args){history=[];$('editor-undo').disabled=true;shelf=null;selected={column:0,space:null};oldLoad(...args);showColumn();activate(tab)};
 const wrap=document.createElement('div');wrap.id='visual-editor';wrap.innerHTML=`<div class="visual-title"><strong>Distribución interactiva</strong><label class="check"><input id="editor-dimensions" type="checkbox" checked> Cotas</label></div><p id="editor-status" class="note" role="status"></p><svg id="editor-elevation" viewBox="0 0 600 430" role="img" aria-label="Vista frontal editable del módulo"></svg><p id="editor-selection" role="status">Seleccioná un espacio para editarlo.</p><details id="editor-measures"><summary>Medidas interiores del espacio</summary><table><thead><tr><th>Detalle</th><th>Ancho</th><th>Alto</th></tr></thead><tbody></tbody></table></details><div id="editor-context"></div><button type="button" id="editor-undo" disabled>Deshacer edición visual</button><p class="note">Tocá un espacio para agregar cajones o estantes. Tocá un estante para moverlo. Subir / Bajar intercambia espacios completos. Medidas en mm; luces entre estantes y medidas finales de frentes. Los límites del casco son nominales.</p>`;
 panel.querySelector('h2').after(wrap);
 const viewTabs=document.createElement('div');viewTabs.id='editor-view-tabs';
 const three=document.createElement('div');three.id='editor-three';
 for(const child of [...panel.children])if(child!==wrap&&child.tagName!=='H2')three.append(child);
 panel.append(three);panel.querySelector('h2').after(viewTabs);
 for(const [label,front]of [['Frente editable',true],['Vista 3D',false]]){const b=document.createElement('button');b.type='button';b.textContent=label;b.setAttribute('aria-pressed',String(front));b.onclick=()=>{wrap.hidden=!front;three.hidden=front;viewTabs.querySelectorAll('button').forEach(x=>x.setAttribute('aria-pressed',String(x===b)));if(!front)$('preview-fit').click()};viewTabs.append(b)}
 three.hidden=true;
 form.addEventListener('input',()=>{history=[];$('editor-undo').disabled=true});
 form.addEventListener('change',()=>{history=[];$('editor-undo').disabled=true});
 $('editor-dimensions').onchange=()=>{draw();context()};
 const svg=$('editor-elevation'),ns='http://www.w3.org/2000/svg';
 function node(tag,attrs,text){const n=document.createElementNS(ns,tag);for(const [k,v]of Object.entries(attrs))n.setAttribute(k,v);if(text!==undefined)n.textContent=text;svg.append(n);return n}
 const fmt=v=>Number(v.toFixed(1)).toLocaleString('es-AR');
 function region(){return data?.regions?.find(r=>r.column===selected.column&&r.space===selected.space)||data?.regions?.find(r=>r.column===selected.column)}
 function choose(r,part=null){if(!ready)return;selected={column:r.column,space:r.space};shelf=part?.name||null;activate('interior');showColumn();draw();context()}
 function draw(){
  svg.replaceChildren();if(!data)return;
  if(data.corner_plan){drawCorner();return}
  const scale=Math.min(470/data.width,310/data.height),ox=(600-data.width*scale)/2,oy=365,X=x=>ox+x*scale,Y=z=>oy-z*scale;
  node('rect',{x:X(0),y:Y(data.height),width:data.width*scale,height:data.height*scale,fill:'#f1ede5',stroke:'#a29583'});
  for(const r of data.regions||[]){const active=r.column===selected.column&&(r.space===selected.space||selected.space===null);const rect=node('rect',{x:X(r.x),y:Y(r.z+r.height),width:r.width*scale,height:r.height*scale,fill:active?'#dcece8':'#fffdf9',stroke:active?'#23766a':'#a9b9b3','stroke-width':active?2:1,tabindex:ready?0:-1,role:'button','aria-label':`Columna ${r.column+1}${r.space!==null?', espacio '+(r.space+1):''}, ${fmt(r.width)} por ${fmt(r.height)} milímetros`,class:'editable-region'});rect.onclick=()=>choose(r);rect.onkeydown=e=>{if(['Enter',' '].includes(e.key)){e.preventDefault();choose(r)}};}
  for(const part of data.parts){if(part.role!=='panel'||['Fondos','Fondos de cajones','Puertas','Puertas corredizas'].includes(part.tag))continue;
   const [x,,z]=part.pos,[w,,h]=part.size;if(h>data.height*.8&&w>data.width*.8)continue;
   const isShelf=/\bEstante \d+$/.test(part.name),front=part.tag==='Frentes de cajones';
   if(!isShelf&&!front&&!['Estructura','Estantes','Fajas','Bauleras','Separadores de espacios','Apoyos de estantes'].includes(part.tag))continue;
   const el=node('rect',{x:X(x),y:Y(z+h),width:w*scale,height:Math.max(h*scale,isShelf?5:1),fill:isShelf?(shelf===part.name?'#ec8b3c':'#947c61'):front?'#d9c5a9':'#c0b5a4',stroke:'#766955','stroke-width':.8,'pointer-events':isShelf?'auto':'none'});
   if(isShelf){el.setAttribute('class','editable-shelf');el.setAttribute('tabindex',ready?'0':'-1');el.setAttribute('role','button');el.setAttribute('aria-label',part.name);const pick=()=>{const r=data.regions?.find(r=>x+w/2>=r.x&&x+w/2<=r.x+r.width&&z>=r.z&&z<r.z+r.height);if(r)choose(r,part)};el.onclick=pick;el.onkeydown=e=>{if(['Enter',' '].includes(e.key)){e.preventDefault();pick()}};}
  }
  // Zone labels remain readable regardless of the size of the actual module.
  for(const r of data.regions||[]){if($('editor-dimensions').checked||r.height*scale<28||r.width*scale<55)continue;node('text',{x:X(r.x+r.width/2),y:Y(r.z+r.height/2),class:'zone-label','text-anchor':'middle','pointer-events':'none'},`C${r.column+1}${r.space!==null?' · E'+(r.space+1):''}`)}
  if($('editor-dimensions').checked){
   const cols=new Map((data.regions||[]).map(r=>[r.column,r]));
   for(const r of cols.values()){
    const left=X(r.x),right=X(r.x+r.width),y=374;
    node('path',{d:`M${left},${y-3} v6 M${left},${y} H${right} M${right},${y-3} v6`,class:'dimension'});
    if(right-left>36)node('text',{x:(left+right)/2,y:y+13,'text-anchor':'middle',class:'internal-label'},fmt(r.width));
   }
   for(const m of data.dimensions||[]){
    if(m.height*scale<22||m.width*scale<65)continue;
    const x=X(m.x+m.width*.78),top=Y(m.z+m.height),bottom=Y(m.z);
    node('path',{d:`M${x-4},${top} h8 M${x},${top} V${bottom} M${x-4},${bottom} h8`,class:'internal-dimension','pointer-events':'none'});
    const text=m.kind==='drawer'?'Frente '+fmt(m.width)+' × '+fmt(m.height):'Libre '+fmt(m.height);
    node('text',{x:X(m.x+m.width/2),y:(top+bottom)/2+4,'text-anchor':'middle',class:'internal-label','pointer-events':'none'},text);
   }

   node('path',{d:`M${X(0)},${Y(data.height)-8} v-19 M${X(data.width)},${Y(data.height)-8} v-19 M${X(0)},${Y(data.height)-18} H${X(data.width)}`,class:'dimension'});
   node('text',{x:300,y:Y(data.height)-25,'text-anchor':'middle',class:'dimension-label'},'Ancho '+fmt(data.width));
   node('path',{d:`M${X(0)-8},${Y(0)} h-18 M${X(0)-8},${Y(data.height)} h-18 M${X(0)-18},${Y(0)} V${Y(data.height)}`,class:'dimension'});
   node('text',{transform:`translate(${X(0)-28} ${(Y(0)+Y(data.height))/2}) rotate(-90)`,'text-anchor':'middle',class:'dimension-label'},'Alto '+fmt(data.height));
   node('text',{x:300,y:405,'text-anchor':'middle',class:'dimension-label'},'Profundidad '+fmt(data.depth)+' mm');
  }
 }
 function drawCorner(){
  const cp=data.corner_plan,w=cp.width,d=cp.depth,scale=Math.min(480/w,320/d),ox=(600-w*scale)/2,oy=40;
  const points=part=>{const a=part.rotation_z||0,c=Math.cos(a),s=Math.sin(a);return (part.footprint||[[0,0],[part.size[0],0],[part.size[0],part.size[1]],[0,part.size[1]]]).map(([x,y])=>[ox+(part.pos[0]+x*c-y*s)*scale,oy+(d-part.pos[1]-x*s-y*c)*scale])};
  for(const part of data.parts){if(part.role!=='panel'||['Fondos de cajones','Cajas de cajones','Estantes','Fajas','Zócalos'].includes(part.tag))continue;const pts=points(part);node('polygon',{points:pts.map(p=>p.join(',')).join(' '),fill:part.tag==='Puertas'?'#b98e58':part.name.includes('Piso')?'#e5dbca':'#c2b59e',stroke:'#66513c','stroke-width':1})}
  node('text',{x:300,y:20,'text-anchor':'middle',class:'dimension-label'},'PLANTA · '+w+' × '+d+' mm');
  node('text',{x:300,y:400,'text-anchor':'middle',class:'dimension-label'},'Frentes hacia abajo / izquierda · esquina al fondo derecho');
 }
 function save(){history.push({columns:clone(columns),adjustments:window.MareaAdjustments.get()});if(history.length>20)history.shift();$('editor-undo').disabled=false;}
 function changed(){renderColumns();window.MareaPreview.schedule();}
 $('editor-undo').onclick=()=>{const prev=history.pop();if(!prev)return;columns=prev.columns;window.MareaAdjustments.set(prev.adjustments);$('column_count').value=columns.length;shelf=null;changed();$('editor-undo').disabled=!history.length};
 function button(root,text,fn,disabled=false){const b=document.createElement('button');b.type='button';b.textContent=text;b.disabled=disabled||!ready;b.onclick=fn;root.append(b);return b}
 function input(root,label,value,type='number'){const l=document.createElement('label');l.textContent=label;const i=document.createElement('input');i.type=type;i.value=value;if(type==='number')i.step='0.1';i.disabled=!ready;l.append(i);root.append(l);return i}
 function context(){
  const root=$('editor-context');root.replaceChildren();const r=region();
  const table=$('editor-measures').querySelector('tbody');table.replaceChildren();$('editor-measures').hidden=!r||!$('editor-dimensions').checked;
  for(const m of data?.dimensions||[]){if(!r||m.column!==r.column||m.space!==r.space)continue;const tr=document.createElement('tr');for(const value of [m.kind==='drawer'?m.label:m.label,fmt(m.width),fmt(m.height)]){const td=document.createElement('td');td.textContent=value;tr.append(td)}table.append(tr)}
  if(!r){$('editor-selection').textContent=data?'Este módulo no tiene espacios interiores editables.':'Esperando vista previa…';return}
  selected.space=r.space;const c=columns[r.column];if(!c)return;const s=r.space===null?c:c.spaces?.[r.space];if(!s)return;
  $('editor-selection').textContent=`C${r.column+1}${r.space!==null?' · Espacio '+(r.space+1):''} — Libre: ${fmt(r.width)} ancho × ${fmt(r.height)} alto × ${fmt(r.depth)} profundidad mm`;
  if(shelf){
   const part=data.parts.find(p=>p.name===shelf);if(!part){shelf=null;return context()}
   const pos=input(root,'Estante: altura de la cara inferior desde la base del módulo (mm)',part.pos[2]);
   function move(to){
    if(!Number.isFinite(to)||to<r.z||to+part.size[2]>r.z+r.height){$('editor-selection').textContent='El estante debe quedar dentro de su espacio.';return}
    const candidate={...part,pos:[part.pos[0],part.pos[1],to]};
    const clash=data.parts.some(p=>p!==part&&p.role==='panel'&&candidate.pos.every((v,i)=>v<p.pos[i]+p.size[i]-.01&&v+candidate.size[i]>p.pos[i]+.01));
    if(clash){$('editor-selection').textContent='Esa altura cruza otra pieza. Elegí otra medida.';return}
    save();const a=window.MareaAdjustments.get();a[part.name]={...(a[part.name]||{}),dz:to-(part.base_pos||part.pos)[2]};window.MareaAdjustments.set(a);changed();
   }
   button(root,'Bajar 10 mm',()=>move(part.pos[2]-10));button(root,'Subir 10 mm',()=>move(part.pos[2]+10));button(root,'Aplicar altura',()=>move(pos.value.trim()===''?NaN:Number(pos.value)));
   button(root,'Editar contenido del espacio',()=>{shelf=null;draw();context()});return;
  }
  const label=document.createElement('label');label.textContent='Contenido del espacio';const kind=document.createElement('select');for(const [v,t]of [['shelves','Estantes / abierto'],['drawers','Cajones'],...(r.space===null?[['mixed','Cajones abajo + estantes arriba']]:[])]){const o=document.createElement('option');o.value=v;o.textContent=t;kind.append(o)}kind.value=s.kind;kind.disabled=!ready;label.append(kind);root.append(label);
  const count=input(root,s.kind==='drawers'?'Cantidad de cajones':'Cantidad de estantes',s.kind==='drawers'?(s.drawers||3):(s.shelves||0));count.required=true;count.step=1;count.min=s.kind==='drawers'?1:0;count.max=s.kind==='drawers'?12:15;
  kind.onchange=()=>{const drawers=kind.value==='drawers';count.closest('label').firstChild.textContent=drawers?'Cantidad de cajones':'Cantidad de estantes';count.value=drawers?(s.drawers||3):(s.shelves||0);count.min=drawers?1:0;count.max=drawers?12:15};
  const drawerPosition=document.createElement('label');
  drawerPosition.textContent='Posición de cajones';
  const fit=document.createElement('select');
  fit.add(new Option('Externos','external'));fit.add(new Option('Internos','internal'));
  fit.value=s.drawer_fit||'external';fit.disabled=!ready;
  drawerPosition.append(fit);root.append(drawerPosition);
  const mixedCount=input(root,'Cantidad de cajones',s.drawers||3);
  mixedCount.step=1;mixedCount.min=1;mixedCount.max=12;mixedCount.required=true;
  function showDrawerOptions(){
    drawerPosition.hidden=kind.value==='shelves';
    mixedCount.closest('label').hidden=kind.value!=='mixed';
    mixedCount.disabled=!ready||kind.value!=='mixed';
  }
  kind.addEventListener('change',showDrawerOptions);showDrawerOptions();
  const height=r.space!==null?input(root,'Altura libre (mm o *)',s.height||'*','text'):null;
  button(root,'Aplicar contenido',()=>{if(!count.reportValidity())return;const n=Number(count.value);if(!Number.isInteger(n))return;if(height&&height.value.trim()!=='*'&&(!Number.isFinite(Number(height.value))||Number(height.value)<150)){$('editor-selection').textContent='Altura: usá * o un número de al menos 150 mm.';return}if(kind.value==='mixed'&&!mixedCount.reportValidity())return;save();s.kind=kind.value;if(kind.value!=='shelves')s.drawer_fit=fit.value;if(kind.value==='mixed')s.drawers=Number(mixedCount.value);if(kind.value==='drawers')s.drawers=n;else s.shelves=n;s.drawers=s.drawers||3;s.doors=s.doors||0;if(height)s.height=height.value.trim();changed()});
  if(r.space!==null){
   const j=r.space;
   for(const [text,delta]of [['Bajar espacio',-1],['Subir espacio',1]])button(root,text,()=>{save();[c.spaces[j],c.spaces[j+delta]]=[c.spaces[j+delta],c.spaces[j]];selected.space=j+delta;changed()},j+delta<0||j+delta>=c.spaces.length);
  }else{
   button(root,'Dividir en dos espacios',()=>{save();const first=clone(c);delete first.spaces;delete first.width;first.height='*';c.kind='spaces';c.spaces=[first,{height:'*',kind:'shelves',shelves:0,doors:0,drawers:3,rod_mode:'none'}];selected.space=0;changed()},s.kind==='mixed'||r.height<318);
  }
  button(root,'Más opciones de este interior',()=>{activate('interior');showColumn();const box=document.querySelectorAll('#columns>.col')[r.column];const target=r.space===null?box:box.querySelector(`[data-space="${r.space}"]`);target?.scrollIntoView({block:'start',behavior:'smooth'})});
 }
 const columnLegend=document.createElement('div');
 columnLegend.className='note';$('preview-dims').after(columnLegend);
 function showWidths(result){
  const cols=new Map((result.regions||[]).map(r=>[r.column,r.width]));
  columnLegend.textContent=cols.size?'Anchos libres · '+Array.from(cols,([i,w])=>'C'+(i+1)+' '+fmt(w)+' mm').join(' · '):'';
 }
 window.MareaEditor={activate,invalid(message){$('editor-status').textContent=message},pending(){columnLegend.textContent='';$('editor-status').textContent='Recalculando…';ready=false;svg.classList.add('pending');context()},receive(result){showWidths(result);if(result.error){$('editor-status').textContent='No se pudo actualizar: '+result.error+' Podés corregir las opciones o deshacer.';ready=false;svg.classList.add('pending');context();return}$('editor-status').textContent='';data=result;ready=true;svg.classList.remove('pending');draw();context()}};
 activate(tab);showColumn();
})();
