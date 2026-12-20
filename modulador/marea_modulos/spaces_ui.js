(()=>{
 const oldRender=renderColumns;
 const blank=()=>({height:'*',kind:'shelves',shelves:0,doors:0,drawers:3,drawer_heights:'',rod_mode:'none'});
 renderColumns=function(){
   oldRender();
   document.querySelectorAll('#columns .col').forEach((box,i)=>{
     const column=columns[i];if(column.kind!=='spaces')return;
     if(!Array.isArray(column.spaces)||!column.spaces.length)column.spaces=[blank(),blank()];
     const note=document.createElement('p');note.className='note';note.textContent='De abajo hacia arriba. Alturas libres en mm o * para repartir el sobrante; se descuentan los separadores. Mínimo 150 mm por espacio. Elegí frentes embutidos o superpuestos por espacio. Con Classic se omiten las batientes.';box.append(note);
     column.spaces.forEach((s,j)=>{
       const area=document.createElement('div');area.className='marea-space';area.dataset.space=j;
       const title=document.createElement('strong');title.textContent='Espacio '+(j+1)+(j===0?' · inferior':'');area.append(title);
       function input(label,key,type,def,required=false){
         const wrap=document.createElement('label');wrap.textContent=label;const el=document.createElement('input');el.type=type;el.value=s[key]??def;el.dataset.spaceField=key;
         if(type==='number'){el.min='0';el.step='0.1'}el.required=required;
         el.oninput=()=>{s[key]=type==='number'?(el.value===''?null:Number(el.value)):el.value};wrap.append(el);area.append(wrap);
       }
       function select(label,key,options,def){
         const wrap=document.createElement('label');wrap.textContent=label;const el=document.createElement('select');el.dataset.spaceField=key;
         for(const [value,text] of options){const o=document.createElement('option');o.value=value;o.textContent=text;el.append(o)}el.value=s[key]??def;
         el.onchange=()=>{s[key]=['shelves','doors','drawers','shelf_supports'].includes(key)?Number(el.value):el.value;renderColumns();window.MareaPreview?.schedule()};wrap.append(el);area.append(wrap);
       }
       input('Altura libre (mm o *)','height','text','*',true);
       select('Contenido','kind',[['shelves','Abierto / estantes / puertas / barral'],['drawers','Cajones']],'shelves');
       if(s.kind==='drawers'){
         select('Posición de cajones','drawer_fit',[['external','Al frente del espacio'],['internal','Internos · retirados']],'external');
         if(s.drawer_fit==='internal'){
           input('Retiro adicional del frente (mm)','drawer_setback','number',30,true);
           input('Agarre libre sobre cada frente (mm)','drawer_grip','number',20,true);
         }
         select('Cantidad de cajones','drawers',Array.from({length:12},(_,n)=>[n+1,n+1]),3);
         input('Alturas de frentes, abajo → arriba; vacío = iguales','drawer_heights','text','');
         cutleryControls(area,s,s.drawers??3);
       }else{
         select('Cantidad de estantes','shelves',Array.from({length:16},(_,n)=>[n,n]),0);
         if(s.shelves>0)select('Apoyos verticales por estante','shelf_supports',Array.from({length:5},(_,n)=>[n,n]),0);
         select('Puertas batientes','doors',[[0,'Sin puertas'],[1,'Una puerta'],[2,'Dos puertas']],0);
         area.lastElementChild.querySelector('select').disabled=document.getElementById('front_system').value==='euro_classic';
         if(s.doors>0){select('Montaje del frente','door_fit',[['inset','Embutido'],['overlay','Superpuesto']],'inset');select('Apertura','door_swing',s.doors===1?[['left','Izquierda'],['right','Derecha'],['up','Arriba · pistón común'],['down','Abajo · pistón inverso']]:[['left','Hacia los lados'],['up','Ambas hacia arriba'],['down','Ambas hacia abajo']],'left');if(['up','down'].includes(s.door_swing)){select('Pistones por puerta','pistons',[[1,'Uno'],[2,'Dos']],2);}}
         liftGripControls(area,s);
         select('Barral Euro OVO','rod_mode',[['none','Sin barral'],['single','Simple'],['double','Doble']],'none');
         if(s.rod_mode&&s.rod_mode!=='none'){
           select('Acabado','rod_finish',[['anodized','Anodizado'],['black','Negro']],'anodized');
           input('Eje superior desde base del espacio (mm), 0 = automático','rod_upper','number',0);
           if(s.rod_mode==='double')input('Eje inferior desde base del espacio (mm), 0 = automático','rod_lower','number',0);
           input('Eje desde frente del espacio (mm), 0 = centro','rod_depth','number',0);
           select('Soporte central','rod_central',[['auto','Automático por largo'],['yes','Siempre'],['no','Sin central']],'auto');
           input('Umbral central (mm), criterio editable','rod_threshold','number',1000,true);
         }
       }
       const actions=document.createElement('div');actions.className='space-actions';
       function button(text,disabled,action){const b=document.createElement('button');b.type='button';b.textContent=text;b.disabled=disabled;b.onclick=()=>{action();renderColumns();window.MareaPreview?.schedule()};actions.append(b)}
       button('Bajar',j===0,()=>{[column.spaces[j-1],column.spaces[j]]=[column.spaces[j],column.spaces[j-1]]});
       button('Subir',j===column.spaces.length-1,()=>{[column.spaces[j+1],column.spaces[j]]=[column.spaces[j],column.spaces[j+1]]});
       button('Quitar',column.spaces.length===1,()=>column.spaces.splice(j,1));area.append(actions);box.append(area);
     });
     const add=document.createElement('button');add.type='button';add.textContent='Agregar espacio arriba';add.disabled=column.spaces.length>=8;add.onclick=()=>{column.spaces.push(blank());renderColumns();window.MareaPreview?.schedule()};box.append(add);
   });
 };
 const style=document.createElement('style');style.textContent='.cols>.col:only-child{grid-column:1/-1}.marea-space{margin:12px 0;padding:12px;background:#fffdf9;border:1px solid #d9cabb;border-radius:6px}.space-actions{display:flex;gap:5px;margin-top:12px;flex-wrap:wrap}.space-actions button{padding:7px;font-size:12px}';document.head.append(style);
 document.getElementById('front_system').addEventListener('change',renderColumns);
})();
