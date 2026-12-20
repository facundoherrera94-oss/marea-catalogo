(() => {
  function choices(data) {
    if(!data?.alternativas)return [];
    const groups=new Map();
    let common=0;
    for(const item of data.items||[]){
      const amount=item.precio*item.qty;
      if(item.mueble)groups.set(item.mueble,(groups.get(item.mueble)||0)+amount);
      else common+=amount;
    }
    return Array.from(groups,([name,subtotal])=>({name,cents:Math.round((subtotal+common)*100)}));
  }
  const amount=cents=>new Intl.NumberFormat('es-AR',{style:'currency',currency:'ARS',minimumFractionDigits:0,maximumFractionDigits:2}).format(cents/100);
  function label(q,job){
    if(!q.data?.alternativas)return amount(Math.round(q.total*100));
    if(job?.option)return job.option+' · '+amount(job.originalTotal??job.total);
    return choices(q.data).map(c=>c.name+' · '+amount(c.cents)).join(' / ')||'Opciones pendientes';
  }
  window.MareaOptions={choices,amount,label};
})();
