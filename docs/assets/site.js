// Landing page: scale the phone to fit, drive the prototype, reveal on scroll.
(() => {
  const phone = document.getElementById('phone');
  const frame = phone && phone.querySelector('iframe');

  // Shrink the 390×820 phone on small screens without changing its layout inside.
  // The box takes the scaled size so the page never scrolls sideways.
  const box = document.getElementById('phone-box');
  function fit() {
    if (!phone || !box) return;
    const s = Math.min(1, (document.documentElement.clientWidth - 40) / 390);
    phone.style.transform = s < 1 ? `scale(${s})` : '';
    box.style.width = `${390 * s}px`;
    box.style.height = `${820 * s}px`;
  }
  fit();
  window.addEventListener('resize', fit);

  // "Try" chips and "Show me" buttons open a screen in the prototype.
  document.querySelectorAll('[data-go]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const to = btn.dataset.go;
      if (!btn.classList.contains('try')) document.getElementById('try').scrollIntoView({ behavior: 'smooth', block: 'center' });
      frame && frame.contentWindow.postMessage({ type: 'momentum:go', to }, location.origin === 'null' ? '*' : location.origin);
    });
  });

  const tryLink = document.getElementById('try-link');
  tryLink && tryLink.addEventListener('click', (e) => {
    e.preventDefault();
    document.getElementById('try').scrollIntoView({ behavior: 'smooth', block: 'center' });
  });

  // Gentle reveal as sections come into view.
  const els = document.querySelectorAll('.reveal');
  if ('IntersectionObserver' in window) {
    const io = new IntersectionObserver((entries) => {
      entries.forEach((en) => { if (en.isIntersecting) { en.target.classList.add('in'); io.unobserve(en.target); } });
    }, { rootMargin: '0px 0px -8% 0px' });
    els.forEach((el) => io.observe(el));
  } else els.forEach((el) => el.classList.add('in'));
})();
