window.MareaFollowUp = (() => {
  const localDate = new Intl.DateTimeFormat('sv-SE', {timeZone:'America/Argentina/San_Luis'});
  const today = () => localDate.format(new Date());
  function date(lead, interval) {
    if (lead.proximaFecha) return lead.proximaFecha;
    const last = new Date(lead.ultimoContacto || lead.creado);
    if (!Number.isFinite(+last)) return today();
    const next = new Date(localDate.format(last) + 'T12:00:00Z');
    next.setUTCDate(next.getUTCDate() + (Number(interval) || 3));
    return next.toISOString().slice(0,10);
  }
  const label = value => new Date(value+'T12:00:00Z').toLocaleDateString('es-AR',{day:'numeric',month:'short',timeZone:'UTC'});
  return {today,date,label};
})();
