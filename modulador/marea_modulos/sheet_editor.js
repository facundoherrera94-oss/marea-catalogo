(()=>{
 const state=window.sheetState;
 state.labels ||= {};
 state.dims ||= {};
 const controls=document.getElementById('sheet-tools');
 const mode=document.getElementById('label-mode'),hide=document.getElementById('hide-label');
 const ns='http://www.w3.org/2000/svg';
 let selected=null,drag=null;
 function svgEl(tag,attrs){
   const node=document.createElementNS(ns,tag);
   for(const [key,value] of Object.entries(attrs))node.setAttribute(key,value);
   return node;
 }
 const entries=[];
 function draw(e){
   const {g,svg,ref,name}=e, saved=state.labels[e.key]||{};
   const x=saved.x??e.x,y=saved.y??e.y;
   g.style.display=saved.hidden?'none':'';
   const text=g.querySelector('text'),rect=g.querySelector('rect'),line=g.querySelector('line');
   text.textContent=state.mode==='both'?ref+' · '+name:state.mode==='name'?name:ref;
   const width=Math.min(1090,Math.max(36,text.getComputedTextLength()+12));
   const cx=Math.max(width/2+4,Math.min(1116-width/2,x));
   rect.setAttribute('width',width);rect.setAttribute('x',cx-width/2);rect.setAttribute('y',y-9);
   text.setAttribute('x',cx);text.setAttribute('y',y+4);
   const anchorX=Number(line.getAttribute('x1'));
   line.setAttribute('x2',Math.max(cx-width/2,Math.min(cx+width/2,anchorX)));line.setAttribute('y2',y);
 }
 function point(svg,event){
   return new DOMPoint(event.clientX,event.clientY).matrixTransform(svg.getScreenCTM().inverse());
 }
 function select(e){
   if(selected)selected.g.querySelector('rect').setAttribute('stroke','#ae9078');
   selected=e;hide.disabled=!e;
   if(e)e.g.querySelector('rect').setAttribute('stroke','#176898');
 }
 document.querySelectorAll('body > svg').forEach((svg,index)=>{
   const targets=new Map();
   svg.querySelectorAll('[data-target]').forEach(p=>targets.set(p.dataset.target,p));
   if(!targets.size)return;
   const local=new Map();
   function attach(g,ref){
     const target=targets.get(ref);if(!target)return;
     const text=g.querySelector('text');
     const e={svg,g,ref,key:index+'/'+ref,name:target.dataset.name,x:+text.getAttribute('x'),y:+text.getAttribute('y')-4};
     local.set(ref,e);entries.push(e);draw(e);
     if(!controls)return;
     g.style.cursor='grab';g.style.touchAction='none';g.style.userSelect='none';
     g.onpointerdown=ev=>{
       ev.preventDefault();select(e);const pos=point(svg,ev);
       drag={e,dx:+text.getAttribute('x')-pos.x,dy:+text.getAttribute('y')-4-pos.y};
       g.setPointerCapture(ev.pointerId);
     };
     g.onpointermove=ev=>{
       if(drag?.e!==e)return;
       const pos=point(svg,ev),data=state.labels[e.key] ||= {};
       data.x=Math.max(10,Math.min(1110,pos.x+drag.dx));data.y=Math.max(12,Math.min(778,pos.y+drag.dy));draw(e);
     };
     g.onpointerup=g.onpointercancel=()=>{drag=null};
   }
   function create(ref,x,y){
     const g=svgEl('g',{'data-piece':ref});
     g.append(svgEl('line',{x1:x,y1:y,stroke:'#775137'}),svgEl('circle',{cx:x,cy:y,r:2,fill:'#775137'}),svgEl('rect',{rx:4,height:18,fill:'white',stroke:'#ae9078'}),svgEl('text',{x:x+35,y:y-9,'text-anchor':'middle','font-size':12,'font-family':'Arial'}));
     svg.append(g);attach(g,ref);
   }
   svg.querySelectorAll('g[data-piece]').forEach(g=>attach(g,g.dataset.piece));
   for(const ref of targets.keys()){
     const saved=state.labels[index+'/'+ref];
     if(!local.has(ref)&&Number.isFinite(saved?.ax))create(ref,saved.ax,saved.ay);
   }
   if(controls)svg.addEventListener('click',ev=>{
     const p=ev.target.closest('[data-target]');if(!p)return;
     const ref=p.dataset.target,key=index+'/'+ref,data=state.labels[key] ||= {};
     if(!local.has(ref)){const pos=point(svg,ev);data.ax=pos.x;data.ay=pos.y;create(ref,pos.x,pos.y)}
     data.hidden=false;const e=local.get(ref);draw(e);select(e);
   });
 });
 function dimensions(){document.querySelectorAll('[data-dim]').forEach(g=>g.style.display=state.dims[g.dataset.dim]===false?'none':'')}
 dimensions();
 if(!controls)return;
 mode.value=state.mode||'code';mode.onchange=()=>{state.mode=mode.value;entries.forEach(draw)};
 hide.onclick=()=>{if(selected){(state.labels[selected.key] ||= {}).hidden=true;draw(selected);select(null)}};
 controls.querySelectorAll('[data-kind]').forEach(c=>{c.checked=state.dims[c.dataset.kind]!==false;c.onchange=()=>{state.dims[c.dataset.kind]=c.checked;dimensions()}});
})();
