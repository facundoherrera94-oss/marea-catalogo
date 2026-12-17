(() => {
'use strict';
const db=window.MareaCloud.storage, key='marea_trabajos';
const read=(k,f)=>JSON.parse(db.getItem(k)||JSON.stringify(f));
const quotes=()=>read('marea_presupuestos',[]);
const jobs=()=>read(key,{});
const esc=v=>String(v??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const today=()=>new Intl.DateTimeFormat('sv-SE',{timeZone:'America/Argentina/San_Luis'}).format(new Date());
const iso=d=>d.toISOString().slice(0,10);
function due(date,days){if(!date||!Number.isInteger(days)||days<0||days>3650)return '';const d=new Date(date+'T12:00:00Z');if(!Number.isFinite(+d))return '';d.setUTCDate(d.getUTCDate()+days);return iso(d)}
const short=d=>d.split('-').reverse().join('/');
const money=c=>new Intl.NumberFormat('es-AR',{style:'currency',currency:'ARS'}).format(c/100);
const name=q=>[q.clienteCarpeta||q.data?.clienteCarpeta,q.titulo||q.data?.titulo||q.cliente,q.numero].filter(Boolean).join(' · ');
const paid=j=>j.payments.reduce((sum,p)=>sum+p.cash+p.bank,0);
const modal=document.createElement('dialog');modal.id='jobs';modal.setAttribute('aria-label','Calendario de trabajos');document.body.append(modal);
const el=id=>modal.querySelector('#'+id);
let month=today().slice(0,7),day='',view='';
function frame(title,content){modal.innerHTML='<div class="job-row"><h2>'+esc(title)+'</h2><button id="dismiss">Cerrar</button></div>'+content;el('dismiss').onclick=()=>modal.close();modal.scrollTop=0}
function moveMonth(offset){const d=new Date(month+'-01T12:00:00Z');d.setUTCMonth(d.getUTCMonth()+offset);month=iso(d).slice(0,7);day='';calendar()}
function calendar(){
 view='month';
 const all=Object.values(jobs()),events=[];
 for(const j of all){events.push({date:j.accepted,label:'Seña',j},{date:j.due,label:j.deliveredOn?'Entrega completada':'Entrega acordada',j})}
 events.sort((a,b)=>a.date.localeCompare(b.date));
 const start=new Date(month+'-01T12:00:00Z'),end=new Date(start);end.setUTCMonth(end.getUTCMonth()+1);end.setUTCDate(0);
 let grid=['Lun','Mar','Mié','Jue','Vie','Sáb','Dom'].map(x=>'<b>'+x+'</b>').join('')+'<span></span>'.repeat((start.getUTCDay()+6)%7);
 for(let i=1;i<=end.getUTCDate();i++){const date=month+'-'+String(i).padStart(2,'0'),n=events.filter(e=>e.date===date).length;grid+='<button class="day '+(n?'has-event':'')+'" data-date="'+date+'" aria-pressed="'+(day===date)+'">'+i+(n?'<small>'+n+' cita'+(n>1?'s':'')+'</small>':'')+'</button>'}
 const list=events.filter(e=>day?e.date===day:e.date.startsWith(month));
 frame('Calendario de trabajos','<div class="job-actions"><button class="primary" id="addJob">Registrar seña</button><div><button id="prev" aria-label="Mes anterior">‹</button> <b>'+esc(start.toLocaleDateString('es-AR',{month:'long',year:'numeric',timeZone:'UTC'}))+'</b> <button id="next" aria-label="Mes siguiente">›</button></div></div><div class="month-grid">'+grid+'</div><div class="job-row"><h3>'+(day?short(day):'Agenda del mes')+'</h3>'+(day?'<button id="allDays">Ver todo el mes</button>':'')+'</div>'+list.map(e=>'<button class="job-card" data-job="'+esc(e.j.id)+'"><b>'+short(e.date)+' · '+e.label+'</b><br>'+esc(e.j.name)+' · '+balanceText(e.j.total-paid(e.j))+'</button>').join('')+(list.length?'':'<p>Sin señas ni entregas en estas fechas.</p>'));
 el('prev').onclick=()=>moveMonth(-1);el('next').onclick=()=>moveMonth(1);el('addJob').onclick=()=>create();if(day)el('allDays').onclick=()=>{day='';calendar()};
 modal.querySelectorAll('[data-date]').forEach(b=>b.onclick=()=>{day=day===b.dataset.date?'':b.dataset.date;calendar()});
 modal.querySelectorAll('[data-job]').forEach(b=>b.onclick=()=>detail(b.dataset.job));
}
const paymentFields='<div class="job-fields"><label>Transferencia ($)<input type="number" min="0" step=".01" id="bank" inputmode="decimal" placeholder="0"></label><label>Efectivo ($)<input type="number" min="0" step=".01" id="cash" inputmode="decimal" placeholder="0"></label></div>';
const cents=id=>Math.round(Number(el(id).value)*100);
function create(id){
 view='create';const all=jobs(),available=quotes().filter(q=>!all[q.id]&&(q.data?.alternativas?window.MareaOptions.choices(q.data).some(o=>o.cents>0):q.total>0));
 frame('Registrar seña','<button id="back">Volver al calendario</button><form><label>Presupuesto<select id="quote" required><option value="">Elegí un presupuesto</option>'+available.map(q=>'<option value="'+esc(q.id)+'">'+esc(name(q))+'</option>').join('')+'</select></label><label id="optionField" hidden>Opción que aprobó el cliente<select id="option"></select></label><div class="job-fields"><label>Fecha de aceptación y seña<input id="date" type="date" required value="'+today()+'"></label><label>Plazo en días corridos<input type="number" min="0" max="3650" step="1" id="days" required></label></div><p id="suggest"></p>'+paymentFields+'<p class="balance" id="summary" aria-live="polite"></p><p class="error" id="error" role="alert"></p><button class="primary">Confirmar seña y agendar</button></form>');
 el('back').onclick=calendar; const selected=()=>available.find(q=>q.id===el('quote').value);
 function picked(q){return window.MareaOptions.choices(q?.data).find(c=>c.name===el('option').value)}
 function price(q){return q?.data?.alternativas?picked(q)?.cents:Math.round(q.total*100)}
 function summary(){const q=selected(),limit=due(el('date').value,el('days').valueAsNumber);
   const total=q&&price(q);
   el('summary').textContent=total?'Total '+money(total)+' · Saldo '+money(total-cents('bank')-cents('cash'))+' · Entrega máxima '+(limit?short(limit):'pendiente'):q?'Elegí la opción aprobada.':'Elegí un presupuesto.';
 }
 function suggest(){const q=selected(),pct=Number(q?.data?.anticipo),total=q&&price(q);
   el('bank').value=total&&pct>0&&pct<=100?(Math.round(total*pct/100)/100).toFixed(2):'';
   el('cash').value='';el('suggest').textContent=total?'Seña sugerida del '+pct+'%. Cargá lo que efectivamente recibiste.':'';summary();
 }
 function select(){const q=selected(),options=window.MareaOptions.choices(q?.data),field=el('optionField'),input=el('option');
   field.style.display=q?.data?.alternativas?'grid':'none';field.hidden=!q?.data?.alternativas;input.required=!!q?.data?.alternativas;
   input.innerHTML='<option value="">Elegí una opción</option>'+options.map(c=>'<option value="'+esc(c.name)+'">'+esc(c.name)+' · '+money(c.cents)+'</option>').join('');
   el('days').value=q?.data?.plazo??'';suggest();
 }
 el('option').onchange=suggest;
 if(id)el('quote').value=id;select();el('quote').onchange=select;modal.querySelector('form').oninput=summary;
 modal.querySelector('form').onsubmit=e=>{e.preventDefault();const q=selected();if(!q)return;const bank=cents('bank'),cash=cents('cash'),total=price(q),accepted=el('date').value,days=el('days').valueAsNumber,limit=due(accepted,days);
 if(!total||total<=0||!limit||bank+cash<=0||bank+cash>total){el('error').textContent='Revisá el plazo y los importes. La seña debe ser positiva y no superar el total.';return}
 const data=jobs();if(data[q.id])return detail(q.id);
 const records=quotes(),current=records.find(r=>r.id===q.id);if(!current||JSON.stringify(current.data)!==JSON.stringify(q.data)||current.total!==q.total){el('error').textContent='El presupuesto cambió. Volvé al calendario y abrilo nuevamente.';return}
 const option=picked(q)?.name||'';
 if(option){current.total=total/100;current.acceptedOption=option}
 data[q.id]={id:q.id,option,name:[name(q),option].filter(Boolean).join(' · '),accepted,days,due:limit,total,payments:[{date:accepted,bank,cash}]};current.estado='aprobado';current.modificado=new Date().toISOString();db.setItem(key,JSON.stringify(data));db.setItem('marea_presupuestos',JSON.stringify(records));if(option){document.getElementById('app').contentWindow.dispatchEvent(new CustomEvent('marea-option-approved',{detail:q.id}))}month=limit.slice(0,7);day='';detail(q.id)};
}
const balanceText=value=>value<0?'A favor del cliente '+money(-value):'Saldo a la entrega '+money(value);
function edit(id){
  view='edit';
  const original=jobs()[id];
  if(!original)return calendar();
  const deposit=original.payments[0];
  const otherPayments=paid(original)-deposit.bank-deposit.cash;
  frame('Modificar trabajo','<button id="back">Volver a la ficha</button><h3>'+esc(original.name)+'</h3><form>'+
    '<label>Fecha de entrega acordada<input type="date" id="delivery" required></label>'+
    '<fieldset><legend>Seña recibida</legend>'+paymentFields+'</fieldset>'+
    '<div class="job-fields"><label>Cambio en el trabajo<select id="operation"><option value="none">Sin cambio de precio</option><option value="add">Agregar al total</option><option value="remove">Descontar del total</option><option value="balance">Indicar el nuevo saldo</option></select></label>'+
    '<label id="amountLabel">Importe ($)<input type="number" id="amount" min="0" step=".01" inputmode="decimal"></label></div>'+
    '<label>Motivo (opcional)<input id="reason" maxlength="240" placeholder="Ej. Se agregó un estante"></label>'+
    '<p id="summary" class="balance" aria-live="polite"></p><p class="error" role="alert" id="error"></p><button class="primary">Guardar cambios</button></form>');
  el('back').onclick=()=>detail(id);
  el('delivery').min=original.accepted;
  el('delivery').value=original.due;
  el('bank').value=(deposit.bank/100).toFixed(2);
  el('cash').value=(deposit.cash/100).toFixed(2);
  function values(){
    const bank=cents('bank'),cash=cents('cash'),amount=cents('amount'),received=bank+cash+otherPayments;
    let total=original.total;
    switch(el('operation').value){
      case 'add': total+=amount; break;
      case 'remove': total-=amount; break;
      case 'balance': total=received+amount; break;
    }
    return {total,bank,cash,received,date:el('delivery').value};
  }
  function preview(){
    const active=el('operation').value!=='none';
    el('amountLabel').style.display=active?'grid':'none';
    el('amount').disabled=!active;
    el('amount').required=active;
    const v=values();
    el('summary').textContent='Total del trabajo '+money(v.total)+' · Cobrado '+money(v.received)+' · '+balanceText(v.total-v.received);
  }
  const form=modal.querySelector('form');
  form.oninput=preview;
  el('operation').onchange=()=>{el('amount').value='';preview()};
  preview();
  form.onsubmit=e=>{
    e.preventDefault();
    const data=jobs(),current=data[id],v=values();
    if(JSON.stringify(current)!==JSON.stringify(original)){
      el('error').textContent='La ficha cambió mientras la editabas. Volvé a abrirla para ver los últimos datos.';return;
    }
    if(!v.date||v.date<original.accepted||![v.total,v.bank,v.cash,v.received].every(n=>Number.isSafeInteger(n)&&n>=0)){
      el('error').textContent='Revisá la fecha y los importes. El total del trabajo debe ser cero o mayor.';return;
    }
    if(v.total===original.total&&v.date===original.due&&v.bank===deposit.bank&&v.cash===deposit.cash)return detail(id);
    const change={date:today(),reason:el('reason').value.trim(),fromDue:original.due,toDue:v.date,fromTotal:original.total,toTotal:v.total,fromBank:deposit.bank,toBank:v.bank,fromCash:deposit.cash,toCash:v.cash};
    current.originalTotal??=original.total;
    current.total=v.total;current.due=v.date;
    Object.assign(current.payments[0],{bank:v.bank,cash:v.cash});
    (current.changes??=[]).push(change);
    db.setItem(key,JSON.stringify(data));
    month=v.date.slice(0,7);day='';
    detail(id);
    document.getElementById('app').contentWindow.dispatchEvent(new Event('marea-job-updated'));
  };
}
function changeHistory(job){
  if(!job.changes?.length)return '';
  const lines=job.changes.slice().reverse().map(c=>{
    const fields=[];
    if(c.fromDue!==c.toDue)fields.push('Entrega '+short(c.fromDue)+' → '+short(c.toDue));
    if(c.fromBank!==c.toBank)fields.push('Seña por transferencia '+money(c.fromBank)+' → '+money(c.toBank));
    if(c.fromCash!==c.toCash)fields.push('Seña en efectivo '+money(c.fromCash)+' → '+money(c.toCash));
    if(c.fromTotal!==c.toTotal)fields.push('Total '+money(c.fromTotal)+' → '+money(c.toTotal));
    return '<li><b>'+short(c.date)+'</b> · '+fields.join(' · ')+(c.reason?' — '+esc(c.reason):'')+'</li>';
  });
  return '<details><summary>Cambios del trabajo ('+lines.length+')</summary><ul>'+lines.join('')+'</ul></details>';
}

function detail(id){
 view='detail';const j=jobs()[id];if(!j)return calendar();const balance=j.total-paid(j);
 frame('Ficha del trabajo','<button id="back">Volver al calendario</button><h3>'+esc(j.name)+'</h3><p>Seña '+short(j.accepted)+' · '+j.days+' días de plazo inicial · <b>Entrega acordada '+short(j.due)+'</b></p><p class="balance">Total '+money(j.total)+' · Cobrado '+money(paid(j))+'<br><b>'+balanceText(balance)+'</b></p><button type="button" id="editJob">Modificar trabajo</button> <button type="button" id="deliveryState">'+(j.deliveredOn?'Volver a pendiente':'Marcar como entregado')+'</button>'+(j.deliveredOn?'<p>Entregado el '+short(j.deliveredOn)+'</p>':'')+changeHistory(j)+'<h3>Cobros</h3>'+j.payments.map(p=>'<p>'+short(p.date)+' · '+[p.bank?'Transferencia '+money(p.bank):'',p.cash?'Efectivo '+money(p.cash):''].filter(Boolean).join(' + ')+'</p>').join('')+(balance>0?'<details><summary>Registrar otro cobro</summary><form><label>Fecha del cobro<input type="date" required id="date" min="'+j.accepted+'" value="'+today()+'"></label>'+paymentFields+'<p id="error" class="error" role="alert"></p><button class="primary">Guardar cobro</button></form></details>':balance===0?'<p><b>Pago completo</b></p>':''));
 const link=document.createElement("button");link.textContent="Rentabilidad";link.className="primary";link.onclick=()=>profit(id);el("editJob").before(link," ");
 el('deliveryState').onclick=()=>{
   const data=jobs(),current=data[id];if(!current)return calendar();
   if(j.deliveredOn)delete current.deliveredOn;else current.deliveredOn=today();
   db.setItem(key,JSON.stringify(data));detail(id);
 };
 el('back').onclick=calendar;el('editJob').onclick=()=>edit(id);if(balance>0)modal.querySelector('form').onsubmit=e=>{e.preventDefault();const data=jobs(),current=data[id],bank=cents('bank'),cash=cents('cash');if(!current||bank+cash<=0||bank+cash>current.total-paid(current)){el('error').textContent='Ingresá un cobro positivo que no supere el saldo.';return}current.payments.push({date:el('date').value,bank,cash});db.setItem(key,JSON.stringify(data));detail(id)};
}
function open(id){if(id&&jobs()[id])detail(id);else if(id)create(id);else calendar();if(!modal.open)modal.showModal()}
modal.addEventListener('close',()=>document.getElementById('app').contentWindow.dispatchEvent(new Event('marea-job-updated')));
window.MareaJobs={open};document.getElementById('jobsButton').onclick=()=>open();window.addEventListener('marea-data-ready',()=>{if(modal.open&&view==='month')calendar()});
const profitKey='marea_rentabilidad', ledger=()=>read(profitKey,{});
const expenses=()=>read('marea_movimientos',[]).filter(x=>x.tipo==='EGRESO'&&x.monto>0&&x.id);
const sum=a=>a.reduce((s,x)=>s+x,0);
const totalCost=r=>sum(Object.values(r.parts||{}))+(r.extra||0);
const profitButton=document.createElement('button');
profitButton.textContent='Rentabilidad';
profitButton.onclick=()=>{if(!document.getElementById('jobsButton').disabled){overview();modal.showModal()}};
document.getElementById('jobsButton').after(profitButton);
function overview(){
 view='profit';
 const all=jobs(),book=ledger(),ids=Object.keys(all).sort((a,b)=>all[b].accepted.localeCompare(all[a].accepted));
 frame('Rentabilidad','<p>Trabajos aceptados · Importes en pesos</p><input id="findJob" placeholder="Cliente, mueble o número" aria-label="Buscar trabajo"><div class="profits" id="cards"></div>');
 function paint(){
 const out=el('cards');out.replaceChildren();
 for(const id of ids){
 const j=all[id],r=book[id]||{},cost=totalCost(r);
 if(!j.name.toLowerCase().includes(el('findJob').value.trim().toLowerCase()))continue;
 const card=document.createElement('button');
 card.innerHTML='<strong>'+esc(j.name)+'</strong><span>Venta '+money(j.total)+' · Costos '+money(cost)+'</span><b>'+(r.done?'Resultado final '+money(j.total-cost):cost?'Provisorio '+money(j.total-cost):'Costos pendientes')+'</b>';
 card.onclick=()=>profit(id);out.append(card)
 }
 if(!out.children.length)out.textContent=ids.length?'Sin coincidencias':'Los trabajos aparecerán al registrar la seña.';
 }
 el('findJob').oninput=paint;paint()
}
function estimate(id,j){
 const q=quotes().find(x=>String(x.id)===String(id)),data=q?.data;
 const host=el('estimate');
 if(!data?.items?.length||data.alternativas&&(!j.option||!data.items.some(i=>i.mueble===j.option))){
 host.textContent='Sin desglose disponible para esta opción. Podés ingresar el costo previsto manualmente.';return
 }
 const items=data.items.filter(i=>!data.alternativas||!i.mueble||i.mueble===j.option);
 const rows=items.map(i=>{
 const value=Number(i.precio)*Number(i.qty);
 const labor=/mano de obra|jornal/i.test(i.nombre)||String(i.cod)==='100053';
 const excluded=/redondeo|descuento|ganancia|margen|utilidad/i.test(i.nombre)||value<=0;
 return {i,value,labor,excluded}
 });
 if(rows.some(x=>!Number.isFinite(x.value)))return;
 host.innerHTML='<summary>Estimar desde el presupuesto</summary><p>'+esc(j.option||q.numero||'Presupuesto')+' · Revisá los valores de venta y reemplazalos por costos. La mano de obra requiere un costo propio. Los ajustes comerciales se excluyen.</p><div class="estimateRows"></div><p id="projection" aria-live="polite"></p><button type="button" id="useEstimate">Usar estimación</button>';
 const inputs=[];
 for(const {i,value,labor,excluded} of rows){
 const label=document.createElement('label');
 label.textContent=i.nombre+' · '+i.qty+' × '+money(Math.round(i.precio*100))+(excluded?' · excluido':'');
 if(!excluded){
 const input=document.createElement('input');input.type='number';input.min='0';input.step='0.01';input.placeholder='Costo total del renglón';
 if(!labor)input.value=Math.round(value*100)/100;
 input.required=true;inputs.push(input);label.append(input)
 }
 host.querySelector('.estimateRows').append(label)
 }
 function preview(){
 const valid=inputs.length&&inputs.every(i=>i.validity.valid);
 const total=sum(inputs.map(i=>Math.round(i.valueAsNumber*100)));
 el('projection').textContent=valid?'Costo previsto '+money(total)+' · Ganancia estimada '+money(j.total-total):inputs.length?'Completá los costos faltantes. Usá 0 para excluir un renglón.':'Sin conceptos de costo.';
 el('useEstimate').disabled=!valid;
 return total
 }
 host.oninput=preview;preview();
 el('useEstimate').onclick=()=>{
 el('plan').value=preview()/100;host.open=false;el('plan').focus();el('plan').dispatchEvent(new Event('input'));
 el('warn').textContent='Revisá el total y tocá Guardar costos para confirmarlo.'
 }
}
function profit(id){
 view='profit';
 const j=jobs()[id],book=ledger(),r=book[id]||{},parts=r.parts||{};
 if(!j)return overview();
 const cost=totalCost(r),net=j.total-cost,list=expenses().reverse();
 const tile=(label,value)=>'<div>'+label+'<strong>'+value+'</strong></div>';
 const line=x=>[short(x.fecha),x.categoria,x.proveedor,x.descripcion].filter(Boolean).join(' · ');
 const amount=x=>Math.round(x.monto*100);
 const free=x=>amount(x)-sum(Object.entries(book).filter(([k])=>k!==String(id)).map(([,v])=>v.parts?.[x.id]||0));
 const result=r.done||cost?money(net)+(j.total?' · '+(net*100/j.total).toFixed(1).replace('.',',')+' %':''):'Sin costos cargados';
 frame('Rentabilidad',`
 <div class="job-row"><button id="allJobs">Todos los trabajos</button><button id="sheet">Ver ficha</button></div>
 <h3>${esc(j.name)}</h3>
 <div class="profitGrid">${tile('Venta acordada',money(j.total))}${tile('Cobrado',money(paid(j)))}${tile('Saldo',money(j.total-paid(j)))}${tile('Costos cargados',money(cost))}${tile('Ganancia estimada',r.plan!=null?money(j.total-r.plan):'Sin estimación')}${tile(r.done?'Resultado final':'Resultado provisorio',result)}</div>
 <p>Resultado sobre la venta acordada. Incluí materiales, mano de obra, instalación y gastos generales antes de cerrar.</p>
 <h3>Egresos vinculados · ${money(sum(Object.values(parts)))}</h3>
 <div id="linked" class="profits"></div>
 <details id="assign"><summary>Vincular un egreso de Movimientos</summary>
 <input id="searchCost" placeholder="Proveedor, detalle, fecha o importe" aria-label="Buscar egreso"><div class="profits" id="choices"></div></details>
 <details id="estimate"></details><form id="costs"><div class="job-fields">
 <label>Costo total previsto ($)<input id="plan" type="number" min="0" step="0.01" value="${r.plan==null?'':r.plan/100}"></label>
 <label>Otros costos reales ($)<input id="extra" type="number" min="0" step="0.01" value="${(r.extra||0)/100}"></label></div>
 <div id="variance" aria-live="polite"></div><label>Detalle de otros costos<input id="note" value="${esc(r.note)}" placeholder="Solo lo que no figura en los egresos"></label>
 <label style="display:flex"><input style="width:auto" id="done" type="checkbox" ${r.done?'checked':''}> Confirmo que incluí todos los costos</label>
 <p class="error" role="alert" id="warn"></p><button class="primary">Guardar costos</button></form>`);
 el('allJobs').onclick=overview;el('sheet').onclick=()=>detail(id);
 estimate(id,j);
 function compare(){
 const gap=cents('plan')-sum(Object.values(parts))-cents('extra');
 const box=el('variance');
 box.textContent=el('plan').value===''?'':(gap<0?'Exceso sobre el costo previsto ':gap===0?'Costo previsto alcanzado':'Disponible del costo previsto ')+(gap?money(Math.abs(gap)):'');
 box.style.color=gap<0?'#a22c20':'#204d43'
 }
 el('plan').oninput=el('extra').oninput=compare;compare();
 function save(next,change=false){
 if(JSON.stringify(book)!==JSON.stringify(ledger())||JSON.stringify(j)!==JSON.stringify(jobs()[id])||JSON.stringify(list)!==JSON.stringify(expenses().reverse())){alert('Los datos cambiaron. Volvé a abrir el trabajo.');return}
 const form=el('costs');if(!form.reportValidity())return;
 if(cents('extra')&&!el('note').value.trim()){el('warn').textContent='Detallá los otros costos.';el('note').focus();return}
 book[id]={parts:next,plan:el('plan').value===''?null:cents('plan'),extra:cents('extra'),note:el('note').value.trim(),done:!change&&el('done').checked};
 db.setItem(profitKey,JSON.stringify(book));profit(id)
 }
 el('costs').onsubmit=e=>{e.preventDefault();save(parts)};
 function row(x,k,value){
 const box=document.createElement('div'),max=x?free(x):0;
 box.innerHTML='<strong>'+esc(x?line(x):'Egreso no disponible')+'</strong><span>'+(x?'Total '+money(amount(x))+' · Disponible para este trabajo '+money(max):money(value))+'</span>';
 if(x){
 const form=document.createElement('form');form.className='job-row';
 form.innerHTML='<input aria-label="Importe a asignar" style="flex:1;min-width:110px" required type="number" step="0.01" min="0.01" max="'+max/100+'" value="'+(value||max)/100+'"><button>'+(value?'Actualizar':'Vincular')+'</button>';
 form.onsubmit=e=>{e.preventDefault();save({...parts,[k]:Math.round(form.elements[0].valueAsNumber*100)},true)};box.append(form)
 }
 if(value){const b=document.createElement('button');b.textContent='Desvincular';b.onclick=()=>{const next={...parts};delete next[k];save(next,true)};box.append(b)}
 return box
 }
 for(const [k,v] of Object.entries(parts))el('linked').append(row(list.find(x=>String(x.id)===k),k,v));
 function filter(){
 const out=el('choices'),q=el('searchCost').value.toLowerCase();out.replaceChildren();
 for(const x of list)if(!parts[x.id]&&free(x)>0&&(line(x)+' '+x.monto).toLowerCase().includes(q))out.append(row(x,x.id,0));
 if(!out.children.length)out.textContent='Sin egresos disponibles para esta búsqueda.'
 }
 el('searchCost').oninput=filter;el('assign').ontoggle=()=>{if(el('assign').open)filter()}
}
})();
