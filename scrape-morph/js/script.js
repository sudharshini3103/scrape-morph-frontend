/* Scrap Morph - interactivity (marketplace filters + login validation) */
(function () {
  const $ = (s, r = document) => r.querySelector(s);
  const $$ = (s, r = document) => [...r.querySelectorAll(s)];

  /* ---------- MARKETPLACE: search, filter, sort ---------- */
  const grid = $('#grid');
  if (grid) {
    const cards = $$('.product', grid);
    const count = $('#count');
    const empty = document.createElement('p');
    empty.className = 'empty';
    empty.textContent = 'No listings match your filters. Try clearing some.';
    empty.hidden = true;
    grid.after(empty);

    const bucket = kg => (kg < 100 ? 'small' : kg <= 1000 ? 'mid' : 'large');

    function apply() {
      const q = $('#q').value.trim().toLowerCase();
      const metals = $$('input[name=metal]:checked').map(i => i.value);
      const qtys = $$('input[name=qty]:checked').map(i => i.value);
      const city = $('#city').value;
      const sort = $('#sort').value;

      let shown = 0;
      cards.forEach(c => {
        const d = c.dataset;
        const ok =
          (!q || (d.title + ' ' + d.metal + ' ' + d.city).toLowerCase().includes(q)) &&
          (!metals.length || metals.includes(d.metal)) &&
          (!qtys.length || qtys.includes(bucket(+d.qty))) &&
          (city === 'all' || d.city === city);
        c.hidden = !ok;
        if (ok) shown++;
      });

      const by = {
        new: (a, b) => a.dataset.order - b.dataset.order,
        low: (a, b) => a.dataset.price - b.dataset.price,
        high: (a, b) => b.dataset.price - a.dataset.price
      }[sort];
      cards.slice().sort(by).forEach(c => grid.appendChild(c));

      count.textContent = `Showing ${shown} listing${shown === 1 ? '' : 's'}`;
      empty.hidden = shown > 0;
    }

    $$('.filters input, .filters select, #sort').forEach(el => el.addEventListener('change', apply));
    $('#q').addEventListener('input', apply);
    $('.searchbar').addEventListener('submit', e => { e.preventDefault(); apply(); });
    $('#clear').addEventListener('click', () => {
      $$('.filters input[type=checkbox]').forEach(i => (i.checked = false));
      $('#city').value = 'all';
      $('#q').value = '';
      apply();
    });
    apply();
  }

  /* ---------- LOGIN / REGISTER: validation ---------- */
  const form = $('.auth form');
  if (form) {
    // show / hide password button
    const pw = $('#pw');
    const wrap = document.createElement('div');
    wrap.className = 'pw-wrap';
    pw.before(wrap);
    wrap.appendChild(pw);
    const eye = document.createElement('button');
    eye.type = 'button';
    eye.className = 'pw-toggle';
    eye.textContent = 'Show';
    eye.addEventListener('click', () => {
      const hidden = pw.type === 'password';
      pw.type = hidden ? 'text' : 'password';
      eye.textContent = hidden ? 'Hide' : 'Show';
    });
    wrap.appendChild(eye);

    const notice = document.createElement('p');
    notice.className = 'notice';
    notice.hidden = true;
    form.before(notice);

    const clear = () => {
      $$('.field.invalid', form).forEach(f => f.classList.remove('invalid'));
      $$('.err', form).forEach(e => e.remove());
      notice.hidden = true;
    };
    const fail = (id, msg) => {
      const f = $('#' + id).closest('.field');
      f.classList.add('invalid');
      const m = document.createElement('small');
      m.className = 'err';
      m.textContent = msg;
      f.appendChild(m);
      return false;
    };

    // clear everything when the user switches tabs
    $$('.auth input[type=radio]').forEach(r => r.addEventListener('change', clear));

    form.addEventListener('submit', e => {
      e.preventDefault();
      clear();
      const reg = $('#m-reg').checked;
      const seller = $('#r-seller').checked;
      const v = id => $('#' + id).value.trim();
      let ok = true;

      if (reg && v('name').length < 3) ok = fail('name', 'Enter your full name.');
      if (reg && seller && v('biz').length < 2) ok = fail('biz', 'Enter your business name.');
      if (reg && seller && v('gst') && !/^\d{2}[A-Z]{5}\d{4}[A-Z][1-9A-Z]Z[0-9A-Z]$/i.test(v('gst')))
        ok = fail('gst', 'Enter a valid 15-character GST number.');
      if (!/^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(v('email'))) ok = fail('email', 'Enter a valid email address.');
      if (reg && !/^[6-9]\d{9}$/.test(v('phone').replace(/^\+91/, '').replace(/[\s-]/g, '')))
        ok = fail('phone', 'Enter a valid 10-digit mobile number.');
      if (!pw.value) ok = fail('pw', 'Enter your password.');
      else if (reg && !(pw.value.length >= 8 && /\d/.test(pw.value) && /[A-Za-z]/.test(pw.value)))
        ok = fail('pw', 'Use 8+ characters with letters and numbers.');

      if (!ok) { const first = $('.field.invalid input', form); if (first) first.focus(); return; }

      const role = seller ? 'seller' : 'buyer';
      notice.textContent = reg
        ? `Account created for ${v('email')} as a ${role}. (Demo: no server connected yet.)`
        : `Logged in as ${role}. (Demo: no server connected yet.)`;
      notice.hidden = false;
      form.reset();
    });
  }
})();
