(() => {
  'use strict';
  const root=document.querySelector('#clientes');
  const profilesKey='marea_fichas_clientes';
  const data=(key,fallback)=>JSON.parse(localStorage.getItem(key)||JSON.stringify(fallback));
  const profiles=()=>data(profilesKey,[]);
  const norm=name=>String(name||'').trim().toLocaleLowerCase('es');
  const escape=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
  const money=n=>new Intl.NumberFormat('es-AR',{style:'currency',currency:'ARS',maximumFractionDigits:2}).format(n);
  const qname=q=>q.titulo||q.data?.titulo||q.cliente||'Presupuesto';
  const photoURL=id=>top.MareaDrive.fotoURL(id);
  let query='', page='list';
  function records(){
    const groups=new Map(),unassigned=[],jobs=data('marea_trabajos',{});
    function group(name){
      const key=norm(name);
      if(!groups.has(key)) groups.set(key,{name:name.trim(),phone:'',notes:'',photos:[],quotes:[],due:null});
      return groups.get(key);
    }
    for(const n of data('marea_clientes',[]))if(norm(n))group(n);
    for(const l of data('marea_pipeline_v1',{leads:[]}).leads||[]){
      if(!norm(l.nombre))continue;
      const c=group(l.nombre);c.phone ||= l.contacto||'';
    }
    for(const p of profiles())Object.assign(group(p.name),p);
    for(const q of data('marea_presupuestos',[])){
      const folder=q.clienteCarpeta||q.data?.clienteCarpeta;
      if(!norm(folder)){unassigned.push(q);continue}
      const c=group(folder),job=jobs[q.id];
      const due=job?(job.total-job.payments.reduce((sum,p)=>sum+p.cash+p.bank,0))/100:null;
      c.quotes.push({q,due});
      if(due!==null)c.due=(c.due||0)+due;
    }
    for(const c of groups.values())c.quotes.sort((a,b)=>String(b.q.fecha).localeCompare(String(a.q.fecha)));
    return {groups,unassigned};
  }
  function store(profile){
    const all=profiles().filter(p=>norm(p.name)!==norm(profile.name));
    all.push(profile);localStorage.setItem(profilesKey,JSON.stringify(all));
    const names=data('marea_clientes',[]);
    if(!names.some(n=>norm(n)===norm(profile.name)))localStorage.setItem('marea_clientes',JSON.stringify([...names,profile.name]));
  }
  const button=(text,action)=>{const b=document.createElement('button');b.type='button';b.textContent=text;b.onclick=action;return b};
  const openQuote=(options)=>{go('presu');prefill('presu',{_mareaCmd:'contactQuote',...options})};
  function frame(title,body){
    root.innerHTML='<main class="desk contacts"><header class="desk-heading"><h1>'+escape(title)+'</h1><div class="ct-actions"></div></header>'+body+'</main>';
    root.scrollTop=0;
    return root.querySelector('.ct-actions');
  }
  function folderButton(label,summary,action){
    const b=button('',action);b.className='ct-folder';
    const title=document.createElement('strong'),sub=document.createElement('small');
    title.textContent=label;sub.textContent=summary;b.append(title,sub);return b;
  }
  function list(){
    page='list';const {groups,unassigned}=records();
    const actions=frame('Clientes','<label class="ct-search">Buscar carpeta<input type="search" placeholder="Cliente, teléfono o mueble"></label><div class="ct-folders"></div><footer></footer>');
    actions.append(button('Importar',()=>importBox()),button('Nuevo cliente',add));
    const search=root.querySelector('input');search.value=query;
    const leads=data(leadsKey,{leads:[]}).leads;
    function rows(){
      query=search.value;const grid=root.querySelector('.ct-folders');grid.replaceChildren();
      for(const c of [...groups.values()].sort((a,b)=>a.name.localeCompare(b.name,'es'))){
        const projects=leads.filter(l=>norm(l.nombre)===norm(c.name));
        if(!norm([c.name,c.phone,...projects.map(l=>l.proyecto),...c.quotes.map(({q})=>qname(q)+' '+q.numero)].join(' ')).includes(norm(query)))continue;
        grid.append(folderButton(c.name,projects.length+' muebles · '+c.quotes.length+' presupuestos',()=>detail(c.name)));
      }
      if(!grid.children.length)grid.textContent='Sin clientes para mostrar.';
    }
    search.oninput=rows;rows();
    if(unassigned.length)root.querySelector('footer').append(button('Presupuestos sin cliente ('+unassigned.length+')',()=>openQuote({})));
  }
  const columns=[
    ['Consultas',['Nuevo']],
    ['En contacto',['Contactado','En seguimiento']],
    ['Presupuestados',['Presupuestado']],
    ['Cerrados',['Ganado','Perdido']]
  ];
  const leadsKey='marea_pipeline_v1';
  function quoteLead(client,q){
    const job=data('marea_trabajos',{})[q.id];
    const estado=job?.accepted||q.estado==='aprobado'?'Ganado':q.estado==='rechazado'?'Perdido':'Presupuestado';
    return {id:crypto.randomUUID(),nombre:client.name,contacto:client.phone,proyecto:qname(q),presupuestoId:q.id,
      estado,creado:q.fecha,ultimoContacto:q.modificado||q.fecha,valor:job?job.total/100:q.total,notas:[]};
  }
  function savePipeline(pipeline){
    localStorage.setItem(leadsKey,JSON.stringify(pipeline));postTo('pipeline',{_mareaCmd:'resync'});
  }
  function newLead(c,project){
    const now=new Date().toISOString();
    return {id:crypto.randomUUID(),nombre:c.name,contacto:c.phone,proyecto:project,estado:'Nuevo',creado:now,ultimoContacto:now,valor:0,notas:[]};
  }
  function recent(){
    page='recent';
    const groups=[...records().groups.values()];
    const dated=groups.filter(c=>c.quotes.length).sort((a,b)=>Date.parse(b.quotes[0].q.fecha)-Date.parse(a.quotes[0].q.fecha)).slice(0,5);
    const profileNames=new Set(profiles().slice(-5).map(p=>norm(p.name)));
    const contacts=groups.filter(c=>!c.quotes.length&&profileNames.has(norm(c.name)));
    frame('Revisar clientes recientes','<p>Último presupuesto de los cinco clientes con presupuesto más reciente y fichas recientes sin presupuesto.</p><div class="ct-review"></div>').append(button('Volver al pipeline',board));
    const panel=root.querySelector('.ct-review'),pipeline=data(leadsKey,{leads:[]}),pending=[];
    for(const c of [...dated,...contacts]){
      const q=c.quotes[0]?.q;
      const lead=q?quoteLead(c,q):newLead(c,c.notes||'Consulta inicial');
      const same=pipeline.leads.filter(l=>norm(l.nombre)===norm(c.name));
      const exists=q?same.some(l=>l.presupuestoId===q.id||(!l.presupuestoId&&norm(l.proyecto)===norm(lead.proyecto))):same.length>0;
      const row=document.createElement('p');
      row.textContent=[c.name,lead.proyecto,q?.numero,lead.estado,exists?'Ya en el pipeline':'Para incorporar'].filter(Boolean).join(' · ');
      panel.append(row);if(!exists)pending.push(lead);
    }
    if(pending.length)panel.append(button('Incorporar '+pending.length+' al pipeline',()=>{
      pipeline.leads.push(...pending);savePipeline(pipeline);recent();
    }));
  }
  function inquiry(client){
    page='inquiry';
    frame('Nuevo mueble · '+client.name,'<form><label>Mueble o proyecto<input name="project" required maxlength="200" placeholder="Por ejemplo, placard del dormitorio"></label><button class="desk-primary">Crear carpeta</button></form>').append(button('Volver a la ficha',()=>detail(client.name)));
    const form=root.querySelector('form');form.elements.project.focus();
    form.onsubmit=e=>{
      e.preventDefault();const project=form.elements.project.value.trim();if(!project)return;
      const pipeline=data(leadsKey,{leads:[]});
      
      const pending=pipeline.leads.find(l=>norm(l.nombre)===norm(client.name)&&l.awaitingProject);
      const lead=pending||newLead(client,project);lead.proyecto=project;delete lead.awaitingProject;if(!pending)pipeline.leads.push(lead);savePipeline(pipeline);detail(client.name,lead.id);
    };
  }
  function move(client,id,state){
    const pipeline=data(leadsKey,{leads:[]});
    let lead=id?pipeline.leads.find(l=>l.id===id):pipeline.leads.find(l=>norm(l.nombre)===norm(client.name));
    if(id&&!lead){board();return}
    const now=new Date().toISOString();
    if(!lead){
      lead={id:crypto.randomUUID(),nombre:client.name,contacto:client.phone,proyecto:'',creado:now,notas:[],valor:0};
      pipeline.leads.push(lead);
    }
    lead.estado=state;lead.ultimoContacto=now;
    localStorage.setItem(leadsKey,JSON.stringify(pipeline));
    postTo('pipeline',{_mareaCmd:'resync'});
    board();
    if(state==='Ganado')offerAnticipo({cliente:lead.nombre,monto:lead.valor||0,proyecto:lead.proyecto||'',origen:'pipeline'});
  }
  function board(){
    page='board';
    const actions=frame('Pipeline de clientes','<div class="ct-board"></div>');
    actions.append(button('Ver clientes',()=>go('clientes')),button('Revisar recientes',recent));
    const grid=root.querySelector('.ct-board'),groups=records().groups;
    const leadsByName=new Map();
    for(const lead of data(leadsKey,{leads:[]}).leads){
      const key=norm(lead.nombre);
      if(!leadsByName.has(key))leadsByName.set(key,[]);
      leadsByName.get(key).push(lead);
    }
    const lanes=columns.map(([label])=>{
      const section=document.createElement('section'),heading=document.createElement('h2');
      heading.textContent=label;section.append(heading);grid.append(section);
      return section;
    });
    for(const c of [...groups.values()].sort((a,b)=>a.name.localeCompare(b.name,'es'))){
      for(const lead of leadsByName.get(norm(c.name))||[]){
        const state=lead?.estado||(c.quotes.length?'Presupuestado':'Nuevo');
        const lane=columns.findIndex(([,states])=>states.includes(state));
        const card=document.createElement('article'),select=document.createElement('select');
        card.append(button(c.name,()=>{go('clientes');detail(c.name,lead.id)}));
        if(lead?.proyecto){const sub=document.createElement('small');sub.textContent=lead.proyecto;card.append(sub)}
        select.setAttribute('aria-label','Etapa de '+c.name);
        for(const [,states] of columns)for(const value of states)select.add(new Option(value,value));
        select.value=lane<0?'Nuevo':state;
        select.onchange=()=>move(c,lead?.id,select.value);
        card.append(select);lanes[Math.max(0,lane)].append(card);
      }
    }
    lanes.forEach(section=>{
      const count=section.children.length-1;section.firstChild.append(' ('+count+')');
      if(!count){const hint=document.createElement('small');hint.textContent='Sin consultas en esta etapa';section.append(hint)}
    });
  }
  function add(){
    page='add';frame('Nuevo cliente','<form><label>Nombre del cliente<input name="name" required maxlength="200" autocomplete="name"></label><label>Teléfono (opcional)<input name="phone" type="tel"></label><button class="desk-primary">Guardar cliente</button></form>').append(button('Volver',list));
    const form=root.querySelector('form');form.elements.name.focus();
    form.onsubmit=e=>{e.preventDefault();const name=form.elements.name.value.trim();if(!name)return;
      const existing=records().groups.get(norm(name));
      if(!existing){
        const client={name,phone:form.elements.phone.value.trim(),notes:'',photos:[]};store(client);
        const pipeline=data(leadsKey,{leads:[]});pipeline.leads.push({...newLead(client,''),awaitingProject:true});savePipeline(pipeline);
      }
      else if(!existing.phone&&form.elements.phone.value.trim())store({name:existing.name,phone:form.elements.phone.value.trim(),notes:existing.notes,photos:existing.photos});
      detail(existing?.name||name)};
  }
  async function upload(file){
    const bitmap=await createImageBitmap(file);
    const canvas=document.createElement('canvas'),ratio=Math.min(1,1280/Math.max(bitmap.width,bitmap.height));
    canvas.width=Math.max(1,Math.round(bitmap.width*ratio));canvas.height=Math.max(1,Math.round(bitmap.height*ratio));
    const ctx=canvas.getContext('2d');ctx.fillStyle='#fff';ctx.fillRect(0,0,canvas.width,canvas.height);ctx.drawImage(bitmap,0,0,canvas.width,canvas.height);bitmap.close();
    let blob;
    for(const quality of [.8,.6,.4]){blob=await new Promise(resolve=>canvas.toBlob(resolve,'image/jpeg',quality));if(blob&&blob.size<=450000)break}
    if(!blob||blob.size>450000)throw Error();
    const r=await top.fetch('/api/control/fotos',{method:'POST',body:blob});if(!r.ok)throw Error();
    return (await r.json()).id;
  }
  const filingKey='marea_archivo_muebles';
  const archive=()=>data(filingKey,{});
  function updateFile(id,patch){
    const all=archive();all[id]={...all[id],...patch};localStorage.setItem(filingKey,JSON.stringify(all));
  }
  function locationSelect(projects,selected,change,label){
    const select=document.createElement('select');select.setAttribute('aria-label',label);
    select.add(new Option('Carpeta general',''));
    for(const lead of projects)select.add(new Option(lead.proyecto||'Consulta inicial',lead.id));
    select.value=selected||'';select.onchange=()=>change(select.value);return select;
  }
  let openedClient='',openedProject='';
  function detail(name,id=''){
    page='detail';const c=records().groups.get(norm(name));if(!c)return list();
    const projects=data(leadsKey,{leads:[]}).leads.filter(l=>norm(l.nombre)===norm(name));
    const project=projects.find(l=>l.id===id);id=project?.id||'';openedClient=c.name;openedProject=id;
    const files=archive(),entry=files[id]||{},title=project?(project.proyecto||'Consulta inicial'):c.name;
    const actions=frame(title,'<div class="ct-path"></div>'+(!project?'<section><h2>Muebles</h2><div class="ct-folders"></div></section>':'')+'<section><h2>Presupuestos</h2><div class="ct-history"></div></section><section><h2>Notas y fotos</h2><form>'+(!project?'<label>Teléfono<input type="tel" name="phone"></label>':'')+'<label>Notas<textarea rows="4" name="notes" placeholder="Medidas, terminaciones o mensajes del cliente"></textarea></label><div class="ct-log"></div><label>Agregar fotos<input type="file" name="photos" multiple accept="image/*"></label><button class="desk-primary">Guardar cambios</button><span role="status"></span></form><div class="ct-gallery"></div></section>');
    const path=root.querySelector('.ct-path');path.append(button('Clientes',list));
    if(project)path.append(button(c.name,()=>detail(c.name)));
    if(!project)actions.append(button('Nuevo mueble',()=>inquiry(c)));
    actions.append(button('Nuevo presupuesto',()=>openQuote({name:c.name,projectId:id,projectTitle:project?.proyecto||''})));
    if(!project){
      const grid=root.querySelector('.ct-folders');
      for(const l of projects)grid.append(folderButton(l.proyecto||'Consulta inicial',l.estado,()=>detail(c.name,l.id)));
      if(!projects.length)grid.textContent='Todavía no hay subcarpetas de muebles.';
    }
    const history=root.querySelector('.ct-history');
    for(const {q,due} of c.quotes){
      const auto=projects.find(l=>l.presupuestoId===q.id)?.id||'';
      const assigned=files['quote:'+q.id]?.folder??q.data?.mareaProjectId??auto;
      const location=projects.some(l=>l.id===assigned)?assigned:'';
      if(id!==location)continue;
      const row=document.createElement('div'),info=document.createElement('div');
      info.append(button(qname(q),()=>openQuote({id:q.id})));
      const sub=document.createElement('small');sub.textContent=[q.numero,top.MareaOptions.label(q,data('marea_trabajos',{})[q.id]),q.estado].filter(Boolean).join(' · ');info.append(sub);
      row.append(info,button(due===null?'Registrar seña':due<0?'A favor '+money(-due):'Saldo '+money(due),()=>top.MareaJobs.open(q.id)));
      if(projects.length)row.append(locationSelect(projects,location,folder=>{updateFile('quote:'+q.id,{folder});detail(name,id)},'Mover presupuesto '+q.numero));
      history.append(row);
    }
    if(!history.children.length)history.textContent='Sin presupuestos en esta carpeta.';
    const form=root.querySelector('form'),fields=form.elements;
    if(!project)fields.phone.value=c.phone;
    fields.notes.value=project?(entry.notes||''):c.notes;
    for(const n of project?.notas||[]){const p=document.createElement('p');p.textContent=n.texto||'';root.querySelector('.ct-log').append(p)}
    if(!project&&c.notes&&projects.length){
      const label=document.createElement('label');label.textContent='Mover estas notas a un mueble';
      label.append(locationSelect(projects,'',folder=>{
        if(!folder)return;const old=archive()[folder]?.notes||'';
        updateFile(folder,{notes:[old,fields.notes.value].filter(Boolean).join('\n\n')});
        store({name:c.name,phone:fields.phone.value,notes:'',photos:c.photos});detail(name,folder);
      },'Mover notas generales'));form.after(label);
    }
    attachments(c,id,projects,files);
    actions.append(button('Importar',()=>{
      if(fields.notes.value!==(project?(entry.notes||''):c.notes)||fields.photos.files.length||(!project&&fields.phone.value!==c.phone)){alert('Guardá los cambios de la ficha antes de importar.');return}
      importBox({},'',c.name,id);
    }));
    for(const photo of c.photos){
      const folder=files['photo:'+photo]?.folder||'';if(folder!==id)continue;
      const box=document.createElement('div'),a=document.createElement('a'),img=document.createElement('img');
      a.href=top.MareaDrive.fotoEnlace(photo);a.target='_blank';a.rel='noopener';img.src=photoURL(photo);img.alt='Foto de '+title;a.append(img);box.append(a);
      if(projects.length)box.append(locationSelect(projects,folder,f=>{updateFile('photo:'+photo,{folder:f});detail(name,id)},'Mover foto de '+title));
      root.querySelector('.ct-gallery').append(box);
    }
    form.onsubmit=async e=>{
      e.preventDefault();const submit=form.querySelector('button'),status=form.querySelector('[role=status]');submit.disabled=true;
      const notes=fields.notes.value.trim(),phone=project?c.phone:fields.phone.value.trim();
      const photos=[...c.photos];let message='Cambios guardados.';
      try{for(const file of fields.photos.files){const photo=await upload(file);photos.push(photo);if(id)updateFile('photo:'+photo,{folder:id})}}
      catch{message='Alguna foto quedó pendiente. Las que se cargaron ya están en la carpeta.'}
      if(project)updateFile(id,{notes});
      store({name:c.name,phone,notes:project?c.notes:notes,photos});
      if(currentView==='clientes'&&page==='detail'&&openedClient===c.name&&openedProject===id){detail(name,id);root.querySelector('[role=status]').textContent=message}
    };
  }
  window.addEventListener('marea-job-updated',()=>{if(currentView==='home')renderHome();if(currentView==='clientes'&&page==='list')list()});
  function attachments(c,id,projects,files){
    const area=document.createElement('section');
    for(const [key,item] of Object.entries(files)){
      if(!key.startsWith('doc:')||norm(item.client)!==norm(c.name)||item.folder!==id)continue;
      if(!area.children.length)area.innerHTML='<h2>Audios y documentos</h2>';
      const link=document.createElement('a');
      link.href=top.MareaDrive.archivoURL(key.slice(4));link.target='_blank';
      link.download=item.name;link.textContent='Descargar '+item.name;
      area.append(link);
      if(projects.length)area.append(locationSelect(projects,id,folder=>{updateFile(key,{folder});detail(c.name,id)},'Mover '+item.name));
    }
    if(area.children.length)root.querySelector('main').append(area);
  }
  async function sendFile(file){
    if(file.type.startsWith('image/')||/\.(jpe?g|webp|png|gif|heic)$/i.test(file.name)){
      return {photo:await upload(file)};
    }
    const res=await top.fetch('/api/control/adjuntos',{method:'POST',headers:{'X-Marea':'archivo'},body:file});
    if(!res.ok)throw Error();
    return {doc:(await res.json()).id,name:file.name};
  }
  function importBox(payload={},key='',initial='',folder=''){
    const dialog=document.createElement('dialog');
    dialog.className='contacts ct-import';
    dialog.setAttribute('aria-label','Importar a Clientes');
    dialog.innerHTML='<form><h2>Guardar en Clientes</h2>'+
      '<label>Cliente<input name="client" list="ct-names" maxlength="200" placeholder="Buscá o escribí un nombre nuevo" autocomplete="off" required></label><datalist id="ct-names"></datalist>'+
      '<div class="ct-match"></div><label>Mueble<select name="folder"></select></label>'+
      '<label hidden>Nombre del mueble<input name="project" maxlength="200" placeholder="Placard del dormitorio"></label>'+
      '<label>Agregar a las notas<textarea name="notes" rows="3" placeholder="Pegá un mensaje, medidas o datos del cliente"></textarea></label>'+
      '<label>Fotos, audios o documentos<input type="file" multiple name="files" accept="image/*,audio/*,.ogg,.opus,.pdf,.txt,.doc,.docx,.xls,.xlsx"></label>'+
      '<small>Hasta 20 archivos de 16 MB cada uno y 64 MB en total.</small><div class="ct-preview"></div>'+
      '<div role="status"></div><div class="ct-actions"><button class="desk-primary">Guardar en carpeta</button></div></form>';
    document.body.append(dialog);
    const form=dialog.querySelector('form'),f=form.elements,sel=f.folder,status=form.querySelector('[role=status]'),preview=form.querySelector('.ct-preview');
    const groups=records().groups,leads=data(leadsKey,{leads:[]}).leads;
    const files=[...(payload.files||[])],urls=new Map(),sent=new Map();
    let busy=false;
    for(const c of [...groups.values()].sort((a,b)=>a.name.localeCompare(b.name,'es')))form.querySelector('datalist').append(new Option(c.phone,c.name));
    f.client.value=initial;f.notes.value=payload.notes||'';
    function choose(){
      const c=groups.get(norm(f.client.value));
      form.querySelector('.ct-match').textContent=c?'Carpeta existente · '+(c.phone||c.name):norm(f.client.value)?'Se creará un cliente nuevo':'';
      sel.replaceChildren(new Option('Carpeta general',''));
      if(c)for(const l of leads.filter(l=>norm(l.nombre)===norm(c.name)))sel.add(new Option(l.proyecto||'Consulta inicial',l.id));
      sel.add(new Option('Crear otro mueble…','new'));sel.onchange();
    }
    sel.onchange=()=>{f.project.parentElement.hidden=sel.value!=='new';f.project.required=sel.value==='new'};
    f.client.oninput=choose;choose();if(folder){sel.value=folder;sel.onchange()}
    function draw(){
      preview.replaceChildren();
      for(const file of files){
        const row=document.createElement('div'),name=document.createElement('span');name.textContent=file.name;
        if(/^image\/(jpeg|png|webp|gif)$/.test(file.type)){
          const img=document.createElement('img');if(!urls.has(file))urls.set(file,URL.createObjectURL(file));img.src=urls.get(file);img.alt='';row.append(img);
        }
        row.append(name,button('Quitar',()=>{files.splice(files.indexOf(file),1);draw()}));preview.append(row);
      }
    }
    draw();f.files.onchange=()=>{files.push(...f.files.files);f.files.value='';draw()};
    status.textContent=payload.warning||'';
    function close(){
      if(key){top.history.replaceState(null,'','/control');mareaInbox('delete',key).catch(()=>{})}
      for(const url of urls.values())URL.revokeObjectURL(url);
      dialog.close();dialog.remove();
    }
    function cancel(){if(!busy&&(!(files.length||f.notes.value)||confirm('¿Descartar esta importación?')))close()}
    dialog.oncancel=e=>{e.preventDefault();cancel()};
    form.querySelector('.ct-actions').append(button('Cancelar',cancel));
    form.onsubmit=async e=>{
      e.preventDefault();if(busy)return;
      const name=f.client.value.trim(),notes=f.notes.value.trim(),project=f.project.value.trim(),choice=sel.value;
      if(!name||(choice==='new'&&!project)){status.textContent='Completá el nombre.';return}
      if(!notes&&!files.length){status.textContent='Agregá una nota o un archivo.';return}
      if(files.length>20||files.some(x=>!x.size||x.size>16000000)||files.reduce((n,x)=>n+x.size,0)>64000000){status.textContent='Revisá la cantidad y el tamaño de los archivos. Quitá los que estén vacíos o superen el límite.';return}
      busy=true;for(const el of form.elements)el.disabled=true;
      try{
        for(const [i,file] of files.entries()){
          status.textContent='Subiendo '+(i+1)+' de '+files.length+'…';
          if(!sent.has(file))sent.set(file,await sendFile(file));
        }
        const existing=records().groups.get(norm(name)),c=existing||{name,phone:'',photos:[],notes:''};
        const pipeline=data(leadsKey,{leads:[]}),own=pipeline.leads.filter(l=>norm(l.nombre)===norm(c.name));
        let id=choice;
        if(choice==='new'){
          let lead=own.find(l=>norm(l.proyecto)===norm(project))||own.find(l=>l.awaitingProject);
          if(!lead){lead=newLead(c,project);pipeline.leads.push(lead)}
          lead.proyecto=project;delete lead.awaitingProject;id=lead.id;
        }else if(id&&!own.some(l=>l.id===id))throw Error();
        else if(!existing)pipeline.leads.push({...newLead(c,''),awaitingProject:true});
        const all=archive(),photos=[...c.photos];
        for(const file of files){
          const item=sent.get(file);
          if(item.photo){photos.push(item.photo);all['photo:'+item.photo]={folder:id}}
          else all['doc:'+item.doc]={folder:id,client:c.name,name:item.name};
        }
        const append=old=>[old,notes].filter(Boolean).join('\n\n');
        if(id&&notes)all[id]={...all[id],notes:append(all[id]?.notes)};
        localStorage.setItem(filingKey,JSON.stringify(all));
        store({name:c.name,phone:c.phone,photos,notes:id?c.notes:append(c.notes)});
        savePipeline(pipeline);
        close();go('clientes');detail(c.name,id);
        root.querySelector('[role=status]').textContent='Contenido agregado. Revisá el estado de guardado en la barra superior.';
        top.MareaCloud.save();
      }catch{status.textContent='No se pudo completar la importación. Revisá la conexión y el formato de los archivos y volvé a intentar.'}
      finally{busy=false;for(const el of form.elements)el.disabled=false}
    };
    dialog.showModal();if(!initial)f.client.focus();
  }
  const incoming=new URL(top.location.href).searchParams.get('share');
  if(incoming)window.addEventListener('DOMContentLoaded',async()=>{
    const payload=await mareaInbox('get',incoming).catch(()=>null);
    importBox(payload||{warning:incoming==='limit'?'Enviá menos archivos por vez.':'No se pudo recuperar el contenido. Volvé a compartirlo o adjuntalo acá.'},incoming);
  });
  window.MareaContacts={list,add,board,detail};
  window.addEventListener('marea-cloud-updated',()=>{if(currentView==='clientes'||currentView==='tablero'){if(page==='board')board();else if(page==='recent')recent();else if(page==='list')list()}});
  top.document.querySelector('#jobs').addEventListener('close',()=>{if(currentView==='clientes'&&page==='detail')detail(openedClient,openedProject)});
})();
