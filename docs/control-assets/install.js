(() => {
  const element = id => document.getElementById(id);
  const dialog = element('shortcutHelp');
  const install = element('installApp');
  const launcher = element('shortcut');
  const apple = /iPhone|iPad|iPod/.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
  const android = /Android/.test(navigator.userAgent);
  const embedded = window.top !== window.self || /; wv\)|FBAN|Instagram/i.test(navigator.userAgent);
  let installed = matchMedia('(display-mode: standalone)').matches || navigator.standalone === true;
  let promptEvent;
  let dismissed = false;

  function render() {
    launcher.textContent = installed ? 'Aplicación instalada' : 'Instalar aplicación';
    install.hidden = installed || !promptEvent;
    element('installState').textContent = installed ? 'Marea Control ya está instalada.' :
      promptEvent ? 'El navegador está listo para instalar Marea Control.' :
      dismissed ? 'Se canceló la instalación.' : 'Seguí estos pasos en tu dispositivo.';
    element('installSteps').textContent = installed ? 'Podés abrir Marea Control desde su ícono.' :
      promptEvent ? 'Tocá Instalar Marea Control y confirmá en el navegador.' :
      apple ? 'Abrí este enlace en Safari. Tocá Compartir y Agregar a inicio. Si aparece Abrir como app web, activalo.' :
      android ? (embedded ? 'Copiá el enlace y pegalo en Chrome. ' : 'Abrí esta página directamente en Chrome. ') +
        'En el menú ⋮ elegí Agregar a la pantalla principal y después Instalar. Si solo aparece Crear acceso directo, revisá los detalles de instalación.' :
      'Abrí esta página en Chrome o Edge y buscá el ícono de instalación en la barra de direcciones o la opción para instalar en el menú del navegador.';
  }

  let worker;
  if ('serviceWorker' in navigator) {
    worker = navigator.serviceWorker.register('/marea-catalogo/sw.js', {scope: '/marea-catalogo/'}).then(() => true, () => false);
  }

  async function check() {
    const out = element('installChecks');
    try {
      const link = document.querySelector('link[rel="manifest"]');
      const response = await fetch(link.href, {credentials: 'include', cache: 'no-store'});
      if (!response.ok || (await response.json()).id !== '/marea-catalogo/') throw Error();
      out.textContent = await worker ? 'Configuración e incorporación de archivos disponibles. Si solo ves Crear acceso directo, copiá el enlace y abrilo en una pestaña normal de Chrome.' :
        'La configuración cargó. El navegador no pudo activar la recepción de archivos. Abrí el enlace en una pestaña normal y recargá.';
    } catch {
      out.textContent = 'No se pudo leer la configuración de instalación. Abrí el enlace en el navegador, iniciá sesión y recargá la página.';
    }
  }

  window.addEventListener('beforeinstallprompt', event => {
    event.preventDefault();
    promptEvent = event;
    dismissed = false;
    render();
  });
  window.addEventListener('appinstalled', () => {
    installed = true;
    promptEvent = null;
    render();
  });
  install.onclick = async () => {
    const event = promptEvent;
    if (!event) return;
    promptEvent = null;
    install.hidden = true;
    try {
      await event.prompt();
      dismissed = (await event.userChoice).outcome === 'dismissed';
    } catch {
      dismissed = false;
    }
    render();
  };
  launcher.onclick = () => {
    render();
    dialog.showModal();
    check();
  };
  element('copyInstallLink').onclick = async () => {
    const url = new URL('/marea-catalogo/', location.origin).href;
    try {
      await navigator.clipboard.writeText(url);
      element('copyInstallLink').textContent = 'Enlace copiado';
    } catch {
      window.prompt('Copiá este enlace', url);
    }
  };
  render();
})();
