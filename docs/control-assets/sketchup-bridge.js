(function(){
'use strict';
const Core=window.MareaSketchUp, Prices=window.MareaCatalogLink;
const trigger=document.getElementById('mareaSketchupImport');
if(!trigger)return;
const picker=document.createElement('input');picker.type='file';picker.accept='.json,application/json';picker.hidden=true;trigger.after(picker);
const modal=document.createElement('dialog');modal.className='central-modal sketchup-modal';document.body.append(modal);
const fmt=new Intl.NumberFormat('es-AR',{maximumFractionDigits:4});
function el(tag,text){const n=document.createElement(tag);if(text!==undefined)n.textContent=text;return n;}
function empty(){
  const s=getStateData();
  return !currentPresupuestoId&&!currentNumero&&!items.length&&!muebles.length&&
    ![s.titulo,s.cliente,s.descripcion,s.obs,s.aclaracionExtra].some(v=>String(v??'').trim());
}
function open(payload) {
  modal.replaceChildren();
  const header=el('header'), title=el('h2','Revisá el trabajo de SketchUp'), close=el('button','Cerrar');
  title.id='mareaSketchupTitle';modal.setAttribute('aria-labelledby',title.id);close.type='button';close.onclick=()=>modal.close();header.append(title,close);
  const intro=el('p','Confirmá los artículos y las cantidades de compra. Los m² del despiece no equivalen a placas; ingresá cuántas presupuestar. Los cantos no incluyen merma.');
  const label=el('label');label.append(el('strong','Descripción para el cliente'));const description=el('textarea');description.value=payload.description;description.maxLength=20000;description.rows=3;label.append(description);
  modal.append(header,intro,label);
  if(payload.warnings.length){const details=el('details'),list=el('ul');details.append(el('summary','Observaciones de SketchUp ('+payload.warnings.length+')'));for(const msg of payload.warnings)list.append(el('li',msg));details.append(list);modal.append(details);}
  const list=el('div');list.className='sketchup-list';modal.append(list);
  const choices=payload.lines.map((r,i)=>{
    const row=el('section');row.className='sketchup-row';
    const kind={board:'Placa',edge:'Canto para',hardware:'Herraje'}[r.kind];
    const name=el('strong',kind+' · '+r.label+(r.thicknessMm?' · '+fmt.format(r.thicknessMm)+' mm':''));
    const ref=el('small',r.kind==='board'?r.pieces+' piezas · '+fmt.format(r.areaM2)+' m² netos':fmt.format(r.quantity)+' '+r.unit+(r.note?' · '+r.note:''));
    const articleLabel=el('label','Artículo del catálogo');
    const select=el('select');select.setAttribute('aria-label','Artículo para '+r.label+' ('+(i+1)+')');
    const none=el('option','Elegí un artículo…');none.value='';select.append(none);
    const products=catalogo.filter(p=>Core.compatible(r,p)&&Prices.usable(p)).slice().sort((a,b)=>a.nombre.localeCompare(b.nombre,'es'));
    for(const p of products){const option=el('option',p.nombre+' · '+fmt.format(p.precio)+' ARS / '+(p.unidad||'unidad'));option.value=p.cod;select.append(option);}
    select.value=Core.propose(r,products,Prices.usable);
    articleLabel.append(select);
    const qtyLabel=el('label',r.kind==='board'?'Placas a presupuestar':'Cantidad de compra');
    const qty=el('input');qty.type='number';qty.min='0';qty.max='100000';qty.step=r.kind==='board'||['unidad','par'].includes(Core.unit(r.unit))?'1':'any';qty.setAttribute('aria-label','Cantidad para '+r.label+' ('+(i+1)+')');qty.value=String(r.quantity??'');qtyLabel.append(qty);
    row.append(name,ref,articleLabel,qtyLabel);if(!products.length)row.append(el('small','No hay artículos compatibles con precio en pesos. Revisá el catálogo y volvé a importar.'));
    list.append(row);return {select,qty};
  });
  const status=el('p');status.setAttribute('role','status');status.className='sketchup-status';
  const foot=el('footer'),apply=el('button','Cargar borrador');apply.type='button';foot.append(apply);modal.append(status,foot);
  apply.onclick=()=>{
    try{
      if(!empty())throw Error('Este presupuesto ya tiene datos. Abrí uno nuevo antes de importar.');
      if(!description.value.trim())throw Error('Completá la descripción.');
      const lines=Core.resolve(payload.lines,choices.map(x=>({code:x.select.value,qty:x.qty.value})),catalogo,{usable:Prices.usable,snapshot:Prices.snapshot,suave:window.centralSuave});
      const draftItems=lines.map((line,i)=>({...line,id:Date.now()+i,mueble:''}));
      top.MareaCloud.markEditing();
      // Only existing draft autosave is invoked by applyState/updateTotal. No historical quote is touched.
      applyState({...getStateData(),titulo:payload.title,descripcion:description.value.trim(),muebles:[],items:draftItems,numero:null,presupuestoId:null});
      modal.close();toast('Borrador cargado. Agregá cliente, mano de obra y extras antes de guardar.');
    }catch(e){status.textContent=e.message;}
  };
  modal.showModal();
}
trigger.onclick=()=>{if(!empty()){toast('Guardá lo que estás editando y abrí un presupuesto nuevo para importar.');return;}picker.click()};
picker.onchange=async()=>{const f=picker.files?.[0];if(!f)return;try{
  if(f.size>1000000)throw Error('El archivo supera 1 MB. Exportá el trabajo en partes.');
  if(!empty())throw Error('Abrí un presupuesto nuevo para importar.');
  open(Core.validate(JSON.parse(await f.text())));
}catch(e){toast(e instanceof SyntaxError?'No se pudo leer el archivo de SketchUp.':e.message);}finally{picker.value='';}};
})();
