window.MareaDeliveries=(()=>{
  let month='',selected='',lastToday='';
  const iso=date=>date.toISOString().slice(0,10);
  function status(job,today){
    const days=(Date.parse(job.due)-Date.parse(today))/86400000;
    if(job.deliveredOn)return {tone:'done',label:'Entregado'};
    if(days<0)return {tone:'late',label:days===-1?'1 día de atraso':-days+' días de atraso'};
    if(days===0)return {tone:'late',label:'Vence hoy'};
    if(days<=10)return {tone:'soon',label:days===1?'Falta 1 día':'Faltan '+days+' días'};
    return {tone:'later',label:'Programado'};
  }
  function element(tag,text,cls){
    const el=document.createElement(tag);
    if(text!==undefined)el.textContent=text;
    if(cls)el.className=cls;
    return el;
  }
  function button(text,click,cls){
    const b=element('button',text,cls);b.type='button';b.onclick=click;return b;
  }
  function mount(root,jobs,today){
    if(!month||month===lastToday.slice(0,7)&&lastToday!==today&&!selected)month=today.slice(0,7);
    lastToday=today;
    const sorted=jobs.slice().sort((a,b)=>a.due.localeCompare(b.due)||a.name.localeCompare(b.name,'es'));
    function draw(){
      root.replaceChildren();
      const date=new Date(month+'-01T12:00:00Z');
      const monthLabel=date.toLocaleDateString('es-AR',{month:'long',year:'numeric',timeZone:'UTC'});
      const calendar=element('section',undefined,'delivery-panel'),alerts=element('section',undefined,'delivery-panel');
      const head=element('div',undefined,'delivery-head'),nav=element('div',undefined,'delivery-nav');
      const title=element('h2',monthLabel);head.append(title,nav);calendar.append(head);
      function move(offset){const next=new Date(month+'-01T12:00:00Z');next.setUTCMonth(next.getUTCMonth()+offset);month=iso(next).slice(0,7);selected='';draw()}
      for(const [label,action] of [['Anterior',()=>move(-1)],['Hoy',()=>{month=today.slice(0,7);selected=today;draw()}],['Siguiente',()=>move(1)]]){
        nav.append(button(label,action));
      }
      const grid=element('div',undefined,'delivery-grid');calendar.append(grid);
      for(const day of ['Lu','Ma','Mi','Ju','Vi','Sá','Do'])grid.append(element('span',day,'delivery-weekday'));
      for(let i=0;i<(date.getUTCDay()+6)%7;i++)grid.append(element('span'));
      for(let day=1;iso(date).startsWith(month);day++,date.setUTCDate(day)){
        const key=iso(date),entries=sorted.filter(j=>j.due===key),first=entries.find(j=>!j.deliveredOn)||entries[0];
        const cell=button(day,()=>{selected=selected===key?'':key;draw()},'delivery-day');
        if(first){cell.dataset.tone=status(first,today).tone;cell.append(element('small',String(entries.length),'delivery-count'))}
        if(key===today)cell.setAttribute('aria-current','date');
        cell.setAttribute('aria-pressed',String(selected===key));
        cell.setAttribute('aria-label',day+' de '+monthLabel+(entries.length?' · '+entries.length+' entrega(s) · '+status(first,today).label:' · Sin entregas'));
        grid.append(cell);
      }
      const legend=element('div',undefined,'delivery-legend');
      for(const [tone,label] of [['late','Hoy o atrasada'],['soon','En 1 a 10 días'],['later','Programada'],['done','Entregada']]){
        const item=element('span',label);item.dataset.tone=tone;legend.append(item);
      }
      calendar.append(legend);
      const urgent=sorted.filter(j=>['late','soon'].includes(status(j,today).tone));
      function rows(section,entries){
        for(const job of entries){
          const state=status(job,today),b=button('',()=>top.MareaJobs.open(job.id),'delivery-row');
          b.dataset.tone=state.tone;
          b.append(element('strong',job.name),element('span',window.MareaFollowUp.label(job.due)+' · '+state.label));
          section.append(b);
        }
      }
      if(selected){
        const list=element('div',undefined,'delivery-selection');
        list.append(element('h3','Entregas del '+window.MareaFollowUp.label(selected)));
        const entries=sorted.filter(j=>j.due===selected);
        if(entries.length)rows(list,entries);else list.append(element('p','Sin entregas para este día.'));
        calendar.append(list);
      }
      alerts.append(element('h2','Alertas de entrega'));
      if(urgent.length)rows(alerts,urgent);
      else alerts.append(element('p','Al día. No hay entregas vencidas ni previstas en los próximos 10 días.'));
      root.append(calendar,alerts);
    }
    draw();
  }
  function refreshDay(){
    if(lastToday&&document.visibilityState==='visible'&&typeof currentView!=='undefined'&&currentView==='home'&&window.MareaFollowUp.today()!==lastToday)renderHome();
  }
  setInterval(refreshDay,60000);
  document.addEventListener('visibilitychange',refreshDay);
  return {mount,status};
})();
