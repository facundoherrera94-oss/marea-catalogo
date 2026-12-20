(()=>{
 const form=document.getElementById('form'),sections=[...form.querySelectorAll(':scope > section')],build=document.getElementById('build');let step=0,unlocked=0,serial=0,pending=null,approved=null;
 const nav=document.createElement('nav');nav.className='counter-steps';form.before(nav);const message=document.createElement('p');message.setAttribute('role','status');form.before(message);
 const footer=document.createElement('div');footer.className='counter-actions';const back=document.createElement('button'),next=document.createElement('button');back.type=next.type='button';back.textContent='← Atrás';next.textContent='Continuar →';footer.append(back,next);form.after(footer);
 const style=document.createElement('style');style.textContent='[hidden]{display:none!important}.counter-steps{display:flex;gap:6px;flex-wrap:wrap}.counter-steps button{background:#e4d9c8;color:#49382e;font-size:13px}.counter-steps button[aria-current=step]{background:#286e63;color:white}.counter-actions{display:flex;justify-content:space-between;position:sticky;bottom:0;background:#f5f1e9;padding:12px 0;border-top:1px solid #ded4c5}';document.head.append(style);
 const labels=['Mesada','Alzadas y zócalos','Bacha','Revisión'];
 function snapshot(){return JSON.stringify(read())}
 function render(){sections.forEach((s,i)=>s.hidden=i!==step);nav.replaceChildren();labels.forEach((label,i)=>{const b=document.createElement('button');b.type='button';b.textContent=(i+1)+'. '+label;b.disabled=i>unlocked;b.setAttribute('aria-current',i===step?'step':'false');b.onclick=()=>go(i);nav.append(b)});back.disabled=step===0;next.hidden=step===3;next.textContent=step===2?'Revisar mesada →':'Continuar →';build.disabled=step!==3||pending!==null||approved!==snapshot()}
 function go(i){if(i<0||i>unlocked)return;step=i;render();message.textContent='Paso '+(step+1)+' de 4 · '+labels[step];if(step===3)preview()}
 next.onclick=()=>{for(const el of sections[step].querySelectorAll('input,select'))if(!el.disabled&&!el.checkValidity()){el.reportValidity();message.textContent='Completá el campo marcado para continuar.';return}unlocked=Math.max(unlocked,step+1);go(step+1)};back.onclick=()=>go(step-1);
 const originalLoad=loadCountertop;loadCountertop=function(p){step=0;unlocked=0;approved=null;pending=null;originalLoad(p);go(0)};
 preview=function(){if(step!==3)return;if(!form.reportValidity())return;approved=null;pending=++serial;render();if(window.sketchup)sketchup.preview_countertop(JSON.stringify({request_id:pending,options:read()}));else{pending=null;message.textContent='Abrí este asistente desde SketchUp.';render()}};
 const originalShow=showCountertop;showCountertop=function(data,error,id){if(id!=null&&id!==pending)return;if(id==null&&!error)return;pending=null;originalShow(data,error);approved=data?snapshot():null;message.textContent=error||'Mesada comprobada. Revisá la planta antes de crear.';render()};
 document.getElementById('preview').onclick=()=>preview();
 form.addEventListener('input',()=>{unlocked=step;pending=null;serial++;approved=null;render()});form.addEventListener('change',()=>{unlocked=step;pending=null;serial++;approved=null;render()});
 form.addEventListener('submit',e=>{if(step!==3||pending!==null||approved!==snapshot()){e.preventDefault();e.stopImmediatePropagation();message.textContent='Completá los pasos y actualizá la vista previa antes de crear.'}},true);
 render();
})();
