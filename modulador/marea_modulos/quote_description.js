'use strict';
function describeJob(rows) {
  const number = value => Number(value).toLocaleString('es-AR', {maximumFractionDigits:2});
  const list = words => words.length < 2 ? words.join('') : words.slice(0,-1).join(', ')+' y '+words.at(-1);
  const quantity = (n,one,many) => n===1 ? one : n+' '+many;
  const fronts = ['Puertas','Puertas corredizas','Frentes de cajones'];
  function distribution(parts) {
    const counts=new Map();
    for(const part of parts){
      let key=part.tag;
      if(key==='Puertas' && part.motion?.axis?.[0]===1) key=part.motion.angle<0?'up':'down';
      counts.set(key,(counts.get(key)||0)+1);
    }
    const labels=[
      ['Estantes','un estante','estantes'],['Puertas','una puerta','puertas'],
      ['up','una puerta de apertura hacia arriba','puertas de apertura hacia arriba'],
      ['down','una puerta de apertura hacia abajo','puertas de apertura hacia abajo'],
      ['Puertas corredizas','una hoja corrediza','hojas corredizas'],
      ['Frentes de cajones','un cajón','cajones'],['Barrales','un barral para colgar','barrales para colgar']
    ];
    return list(labels.filter(([key])=>counts.has(key)).map(([key,one,many])=>{
      let label=quantity(counts.get(key),one,many);
      if(key==='Frentes de cajones' && counts.get(key)>1){
        const drawers=parts.filter(q=>q.tag===key);
        const heights=drawers.map(q=>Number(q.size?.[2]));
        if(heights.every(Number.isFinite) && Math.max(...heights)-Math.min(...heights)>10){
          label+=' con frentes de distinta altura';
        }
      }
      return label;
    }));
  }
  function moduleText(row){
    const p=row.parameters, parts=row.parts;
    const has=tag=>parts.some(q=>q.tag===tag);
    const colors=tags=>[...new Set(parts.filter(q=>q.role==='panel' && tags.includes(q.tag)).map(q=>q.material).filter(Boolean))];
    const corner={blind_left:'Esquinero ciego izquierdo',blind_right:'Esquinero ciego derecho',l:'Esquinero en L',diagonal:'Esquinero diagonal'};
    const generic=p.module_type==='plinth'?'Zócalo independiente':p.module_type==='infill'?'Interior de vano':corner[p.corner_type]||
      (p.category==='wardrobe'?'Placard':p.category==='kitchen'?(p.suspended?'Alacena suspendida':/^rails/.test(p.top_mode)?'Bajo mesada':'Módulo de cocina'):'Mueble a medida');
    const name=String(p.name||'').trim().replace(/^M\d+\s*[·–-]?\s*/i,'')||generic;
    const dims=[row.width,p.height,row.depth].map(v=>number(v/10));
    const sentences=[name+' de '+dims[0]+' cm de ancho × '+dims[1]+' cm de alto × '+dims[2]+' cm de profundidad.'];
    const body=colors(['Estructura']), face=colors(fronts);
    if(body.length)sentences.push('Estructura en '+list(body)+' de '+number(p.thickness)+' mm'+(face.length && face.join()!==body.join()?', con frentes en '+list(face):'')+'.');
    else if(face.length)sentences.push('Frentes en '+list(face)+'.');
    const cols=p.columns||[], sections=new Map(),rest=[];
    for(const part of parts){
      const match=part.name.match(/^C(\d+)\s/);
      if(cols.length>1 && match){
        const index=Number(match[1]);
        if(!sections.has(index))sections.set(index,[]);
        sections.get(index).push(part);
      }else rest.push(part);
    }
    const common=distribution(rest);
    if(common)sentences.push('Incluye '+common+'.');
    for(let i=1;i<=cols.length && cols.length>1;i++){
      const col=cols[i-1];
      let text=distribution(sections.get(i)||[]);
      if(!text && col.kind==='shelves' && !col.doors && !col.shelves && !has('Puertas corredizas') && (!col.rod_mode || col.rod_mode==='none')){
        text='un espacio abierto';
      }
      if(text){
        const side=i===1?'izquierdo':i===cols.length?'derecho':cols.length===3?'central':String(i);
        sentences.push('El sector '+side+' lleva '+text+'.');
      }
    }
    const additions=[];
    if(row.edged && p.edge_thickness)additions.push('cantos de PVC de '+number(p.edge_thickness)+' mm');
    if(has('Bauleras'))additions.push('baulera superior');
    if(parts.some(q=>q.lift_grip==='recess'))additions.push('piso retirado para agarre inferior');
    if(parts.some(q=>q.lift_grip==='push'))additions.push('apertura por presión push-on');
    if(has('Pistones'))additions.push('apertura asistida por pistones');
    if(has('Manijas'))additions.push('manijas'+(p.handle_finish?' en acabado '+p.handle_finish.toLowerCase():''));
    if(has('Gola de melamina'))additions.push(p.handle_style==='melamine_l'?'agarre en L de melamina':'gola de melamina');
    else if(has('Perfiles de agarre'))additions.push(p.handle_style==='melamine_l'?'agarre en L de melamina':'perfil de agarre');
    if(parts.some(q=>q.name.startsWith('Tapa lateral')))additions.push('terminación con tapa lateral');
    if(has('Dobles espesores'))additions.push('doble espesor frontal de ajuste');
    if(parts.some(q=>q.tag==='Herrajes' && /corredera/i.test(q.name)))additions.push('correderas para los cajones');
    if(additions.length)sentences.push('Cuenta con '+list(additions)+'.');
    if(has('Patas')||p.base_mode==='legs')sentences.push('Apoya sobre patas regulables'+(has('Zócalos')?' cubiertas con zócalo':'')+'.');
    else if(has('Zócalos') && p.module_type!=='plinth')sentences.push('Lleva zócalo inferior.');
    const extras=parts.filter(q=>q.tag==='Piezas manuales').map(q=>q.name);
    if(extras.length)sentences.push('También incluye '+list(extras)+'.');
    return sentences.join(' ');
  }
  const groups=new Map();
  for(const row of rows){
    const key=row.group||'';
    if(!groups.has(key))groups.set(key,[]);
    groups.get(key).push(row.other ? row.other.replace(/\.*$/,'.') : moduleText(row));
  }
  return [...groups].map(([title,entries])=>(title?title+'\n':'')+entries.join('\n\n')).join('\n\n');
}
