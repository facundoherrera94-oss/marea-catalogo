(function(root,factory){if(typeof module==='object'&&module.exports)module.exports=factory();else root.MareaSketchUp=factory()})(globalThis,function(){
'use strict';
const FORMAT='marea.sketchup.quote.v1';
const clean=(s,max,empty=false)=>typeof s==='string'&&s.length<=max&&(empty||s.trim().length>0);
const number=(n,min=0,max=100000)=>typeof n==='number'&&Number.isFinite(n)&&n>min&&n<=max;
const norm=s=>String(s??'').normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase().trim().replace(/\s+/g,' ');
const unit=s=>{const u=norm(s);return /^(m|ml|metro[s]?|metro[s]? lineal(?:es)?)$/.test(u)?'m':/^(par|pares)$/.test(u)?'par':/^(unidad(?:es)?|ud|un|u|pieza[s]?)$/.test(u)?'unidad':/^(placa[s]?|tablero[s]?)$/.test(u)?'placa':u};
function validate(x){
  if(!x||x.format!==FORMAT||!clean(x.title,200)||!clean(x.description,20000)||!Array.isArray(x.lines)||!x.lines.length||x.lines.length>500||!Array.isArray(x.warnings)||x.warnings.length>100||x.warnings.some(w=>!clean(w,500,true)))throw Error('Elegí un archivo .marea.json generado por «Exportar a Marea Control» en SketchUp.');
  const lines=x.lines.map(r=>{
    if(!r||!clean(r.label,400))throw Error('Hay un renglón sin material o con un nombre inválido.');
    if(r.kind==='board'&&number(r.thicknessMm,0,150)&&number(r.pieces)&&Number.isInteger(r.pieces)&&number(r.areaM2,0,100000))return {kind:'board',label:r.label,thicknessMm:r.thicknessMm,pieces:r.pieces,areaM2:r.areaM2};
    if(r.kind==='edge'&&number(r.thicknessMm,0,10)&&number(r.quantity)&&r.unit==='m')return {kind:'edge',label:r.label,thicknessMm:r.thicknessMm,quantity:r.quantity,unit:'m'};
    if(r.kind==='hardware'&&number(r.quantity)&&clean(r.unit,40)&&clean(r.note,500,true))return {kind:'hardware',label:r.label,quantity:r.quantity,unit:r.unit,note:r.note};
    throw Error('Hay un renglón con medida, cantidad o unidad inválida.');
  });return {title:x.title.trim(),description:x.description.trim(),lines,warnings:x.warnings.slice()};
}
function compatible(r,p){
  if(!p||!['HRJ','MAT','M'].includes(p.tipo||'MAT')||p.ajuste||p.centralArchivado)return false;
  const u=unit(p.unidad||'unidad'),name=norm(p.nombre);
  if(r.kind==='board')return u==='placa'||(u==='unidad'&&/\b(placa|tablero|melamina|mdf|fibro|fibroplus|fondo|aglomerado)\b/.test(name)&&p.tipo!=='HRJ');
  if(r.kind==='edge')return u==='m'&&/\b(canto|tapacanto)\b/.test(name);
  if(r.kind!=='hardware')return false;
  if(unit(r.unit)==='par'&&u==='unidad')return /\bpar\b|\bpares\b/.test(name+' '+norm(p.presentacion));
  return unit(r.unit)===u;
}
function propose(r,list,usable){
  if(r.kind!=='hardware'||r.note)return '';
  const found=list.filter(p=>compatible(r,p)&&usable(p)&&norm(p.nombre)===norm(r.label));
  return found.length===1?found[0].cod:'';
}
function resolve(lines,choices,catalog,{usable,snapshot,suave}){
  if(lines.length!==choices.length)throw Error('Revisá todos los renglones antes de continuar.');
  const out=new Map();
  for(let i=0;i<lines.length;i++){
    const r=lines[i],choice=choices[i],match=catalog.filter(p=>p.cod===choice.code),p=match.length===1?match[0]:null,qty=Number(choice.qty);
    if(!p||!compatible(r,p)||!usable(p))throw Error('Elegí un artículo compatible con precio vigente para: '+r.label+'.');
    if(!number(qty,0,100000)||(r.kind==='board'&&!Number.isInteger(qty))||(r.kind==='hardware'&&['par','unidad'].includes(unit(r.unit))&&!Number.isInteger(qty)))throw Error('Revisá la cantidad de compra de: '+r.label+'.');
    const prev=out.get(p.cod);
    if(prev){prev.qty=Math.round((prev.qty+qty)*10000)/10000;if(!number(prev.qty))throw Error('La cantidad agrupada supera el límite.');}
    else out.set(p.cod,{...snapshot(p),suaveSnapshot:suave(p),qty});
  }
  return [...out.values()];
}
return {validate,compatible,propose,resolve,unit,FORMAT};
});
