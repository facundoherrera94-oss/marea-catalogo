(()=>{
 const $=id=>document.getElementById(id),panel=$('marea-preview');
 const area=document.createElement('div');area.id='manufacturing-panel';
 area.innerHTML='<h3>Revisión antes de fabricar</h3><p class="note">Control geométrico y umbrales de revisión; no certifica resistencia ni reemplaza las especificaciones de herrajes.</p><ul id="manufacturing-issues" role="status"></ul>';
 // Fuera de ambos paneles alternables, visible en todas las pestañas y vistas.
 panel.querySelector('h2').after(area);
 function invalidate(message){$('manufacturing-issues').replaceChildren();const li=document.createElement('li');li.textContent=message;$('manufacturing-issues').append(li)}
 const editor=window.MareaEditor;
 const receive=editor.receive.bind(editor);editor.receive=function(data){receive(data);if(data.error){invalidate(data.error);return}
  const issues=data.manufacturing||[];$('manufacturing-issues').replaceChildren();
  for(const issue of issues.length?issues:[{level:'ok',message:'Sin incidencias en los controles geométricos disponibles.'}]){const li=document.createElement('li');li.className='manufacturing-'+issue.level;li.textContent=(issue.level==='error'?'CORREGIR: ':issue.level==='warning'?'REVISAR: ':'')+issue.message;$('manufacturing-issues').append(li)}
 };
 for(const method of ['pending','invalid']){const old=editor[method].bind(editor);editor[method]=function(...args){old(...args);invalidate(method==='pending'?'Recalculando medidas finales…':String(args[0]||'Revisá los datos del formulario.'))}}
})();
