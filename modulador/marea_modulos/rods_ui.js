// Campos por columna: se conservan junto con el resto de los parámetros.
const baseRenderColumns=renderColumns;
renderColumns=function(){
  baseRenderColumns();
  document.querySelectorAll('#columns .col').forEach((box,i)=>{
    const c=columns[i];
    if(c.kind==='spaces')return;
    function select(label,key,options,def){
      const wrap=document.createElement('label');wrap.textContent=label;
      const el=document.createElement('select');el.dataset.rod=key;
      options.forEach(([value,text])=>{const o=document.createElement('option');o.value=value;o.textContent=text;el.append(o)});
      el.value=c[key]??def;
      el.onchange=()=>{c[key]=el.value;renderColumns()};wrap.append(el);box.append(wrap);
    }
    function number(label,key,def,max,required=false){
      const wrap=document.createElement('label');wrap.textContent=label;
      const el=document.createElement('input');el.type='number';el.min='0';el.max=max;el.step='0.1';el.dataset.rod=key;
      el.value=c[key]??def;el.required=required;
      el.oninput=()=>{c[key]=el.value===''?null:Number(el.value)};wrap.append(el);box.append(wrap);
    }
    select('Barral Euro OVO','rod_mode',[['none','Sin barral'],['single','Simple'],['double','Doble']],'none');
    if(!c.rod_mode||c.rod_mode==='none')return;
    select('Acabado barral','rod_finish',[['anodized','Anodizado'],['black','Negro']],'anodized');
    number('Altura eje superior desde el suelo (mm), 0 = automática','rod_upper',0,3000);
    if(c.rod_mode==='double')number('Altura eje inferior desde el suelo (mm), 0 = automática','rod_lower',0,3000);
    number('Eje desde frente exterior (mm), 0 = centro interior','rod_depth',0,1200);
    select('Soporte central','rod_central',[['auto','Automático por largo'],['yes','Siempre'],['no','Sin soporte central']],'auto');
    if(!c.rod_central||c.rod_central==='auto')number('Agregar central si largo supera (mm)','rod_threshold',1000,3000,true);
    const note=document.createElement('p');note.className='note';
    note.textContent='OVO 14 × 31 mm. Corte = ancho libre − 4 mm. Alturas al eje: superior automático 100 mm bajo techo o baulera; inferior a mitad del espacio. El umbral de 1000 mm es editable, no una capacidad certificada. Soportes esquemáticos: comprobar su montaje y caída real. Quitá o reubicá estantes si cruzan el barral.';
    box.append(note);
  });
};
const rodsInfo=document.createElement('p');rodsInfo.id='rods_summary';rodsInfo.className='note';rodsInfo.setAttribute('role','status');
document.getElementById('refresh_edges').after(rodsInfo);
const baseLoadEdgeParts=loadEdgeParts;
loadEdgeParts=function(parts,classic,rods){baseLoadEdgeParts(parts,classic);rodsInfo.textContent=(rods||[]).join(' · ')};
document.getElementById('form').addEventListener('change',()=>{rodsInfo.textContent='Para ver los largos de barrales, pulsá Cargar / actualizar lista de piezas.'});
