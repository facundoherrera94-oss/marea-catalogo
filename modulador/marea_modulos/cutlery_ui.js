function cutleryControls(container, owner, count) {
  const section = document.createElement('details');
  section.style.cssText = 'grid-column:1/-1;margin:10px 0;padding:10px;border:1px solid #d9cabb;border-radius:6px';
  section.innerHTML = '<summary style="cursor:pointer">Cubiertero interno por cajón</summary><p class="note">Se cuentan desde abajo. Alto exterior en mm. Con 0 se adapta hasta 70 mm. Quedan 10 mm libres sobre el contrafrente y la trasera.</p>';
  section.open = Object.keys(owner.cutlery || {}).length > 0;
  for (let i = 1; i <= Math.min(count, 12); i++) {
    const row = document.createElement('div');
    row.innerHTML = '<label class="check"><input type="checkbox"> Cajón ' + i + (i === 1 ? ' · inferior' : '') + '</label><label>Alto del cubiertero (mm)<input type="number" min="0" step="0.1" required></label>';
    const [enabled, height] = row.querySelectorAll('input');
    enabled.checked = !!owner.cutlery?.[i];
    height.value = owner.cutlery?.[i]?.height ?? 0;
    function show() {
      height.disabled = !enabled.checked;
      height.parentElement.hidden = !enabled.checked;
    }
    function save() {
      owner.cutlery ||= {};
      if (enabled.checked) owner.cutlery[i] = {height: Number(height.value)};
      else delete owner.cutlery[i];
      show();
      window.MareaPreview?.schedule();
    }
    enabled.oninput = save;
    height.oninput = save;
    show();
    section.append(row);
  }
  container.append(section);
}
