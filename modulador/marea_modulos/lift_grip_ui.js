function liftGripControls(box, config) {
  if (config.door_swing !== 'up' || !config.doors) return;
  const label = document.createElement('label');
  label.innerHTML = 'Agarre de elevable<select><option value="auto">Automático en alacena suspendida</option><option value="push">Push-on · reemplaza la manija o gola en esta elevable</option><option value="recess">Piso retirado · libre debajo</option><option value="standard">Usar configuración general</option></select>';
  const select = label.querySelector('select');
  select.value = config.lift_grip || 'auto';
  select.onchange = () => {
    config.lift_grip = select.value;
    window.MareaPreview?.schedule();
  };
  box.append(label);
}
