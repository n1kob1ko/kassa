(() => {
  const $ = (s, r = document) => r.querySelector(s);
  const $$ = (s, r = document) => [...r.querySelectorAll(s)];
  const num = c => (c / 100).toFixed(2).replace('.', ',');
  const eur = c => num(c) + ' €';
  const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;

  /* ---------- Kassa ---------- */
  const ITEMS = {
    kebap: { name: 'Kebap', price: 650, vat: 10 },
    dueruem: { name: 'Dürüm', price: 750, vat: 10 },
    falafel: { name: 'Falafel-Teller', price: 990, vat: 10 },
    pommes: { name: 'Pommes', price: 350, vat: 10 },
    baklava: { name: 'Baklava', price: 320, vat: 10 },
    cola: { name: 'Cola 0,33 l', price: 280, vat: 20, pfand: 25 },
  };
  let cart = [{ id: 'kebap', qty: 1, note: 'ohne Zwiebel, scharf' }, { id: 'cola', qty: 1 }];

  const linesEl = $('#lines'), tilesEl = $('#tiles'), bonMain = $('#bonMain');
  const pfandEl = $('#pfand'), emptyEl = $('#bonEmpty'), clearBtn = $('#bonClear');

  function totals(list = cart) {
    let goods = 0, pf = 0, pfn = 0, g10 = 0, g20 = 0, n = 0;
    for (const l of list) {
      const it = ITEMS[l.id];
      goods += it.price * l.qty; n += l.qty;
      if (it.pfand) { pf += it.pfand * l.qty; pfn += l.qty; }
      if (it.vat === 20) g20 += it.price * l.qty; else g10 += it.price * l.qty;
    }
    const v10 = Math.round(g10 * 10 / 110), v20 = Math.round(g20 * 20 / 120);
    return { sum: goods + pf, pf, pfn, n, v10, v20, vat: v10 + v20 };
  }

  function makeLine(id) {
    const li = document.createElement('li');
    li.className = 'line'; li.dataset.id = id;
    li.innerHTML = `<span class="stepper"><button type="button" data-act="dec" aria-label="${ITEMS[id].name}: eins weniger"><svg class="ic" viewBox="0 0 256 256" fill="currentColor" aria-hidden="true" focusable="false"><path d="M228,128a12,12,0,0,1-12,12H40a12,12,0,0,1,0-24H216A12,12,0,0,1,228,128Z"/></svg></button><output class="num"></output><button type="button" data-act="inc" aria-label="${ITEMS[id].name}: eins mehr"><svg class="ic" viewBox="0 0 256 256" fill="currentColor" aria-hidden="true" focusable="false"><path d="M228,128a12,12,0,0,1-12,12H140v76a12,12,0,0,1-24,0V140H40a12,12,0,0,1,0-24h76V40a12,12,0,0,1,24,0v76h76A12,12,0,0,1,228,128Z"/></svg></button></span><span><span class="line-name">${ITEMS[id].name}</span><span class="line-note" hidden></span></span><span class="line-price num"></span>`;
    $('.line-name', li).style.display = 'block';
    $('.line-note', li).style.display = 'block';
    return li;
  }

  function render(flashId) {
    const t = totals();
    const have = new Map($$('.line', linesEl).map(el => [el.dataset.id, el]));
    for (const l of cart) {
      const el = have.get(l.id) || makeLine(l.id);
      have.delete(l.id);
      $('output', el).textContent = l.qty;
      $('.line-price', el).textContent = num(ITEMS[l.id].price * l.qty);
      const note = $('.line-note', el);
      note.hidden = !l.note; note.textContent = l.note || '';
      linesEl.appendChild(el);
      if (l.id === flashId) { el.classList.add('flash'); void el.offsetWidth; el.classList.remove('flash'); el.scrollIntoView?.({ block: 'nearest', inline: 'nearest' }); }
    }
    have.forEach(el => el.remove());
    pfandEl.hidden = !t.pf;
    $('#pfandText').textContent = `Pfand ${t.pfn} × 0,25`;
    $('#pfandSum').textContent = num(t.pf);
    emptyEl.hidden = cart.length > 0;
    clearBtn.disabled = !cart.length;
    $('#bonCount').textContent = t.n ? `${t.n} Artikel` : '';
    $('#sumVal').textContent = eur(t.sum);
    $('#vat').textContent = t.n ? `inkl. ${eur(t.vat)} MwSt` : 'Summe inkl. MwSt';
    $$('.pay-btn').forEach(b => b.disabled = !cart.length);
    $$('.tile', tilesEl).forEach(tile => {
      const l = cart.find(x => x.id === tile.dataset.id);
      tile.toggleAttribute('data-in', !!l);
      if (l) $('.tile-badge', tile).textContent = l.qty;
      $('.tile-sr', tile).textContent = l ? ` Euro, ${l.qty} im Bon` : ' Euro';
    });
    $('#miniCount').textContent = `${t.n} Artikel`;
    $('#miniSum').textContent = eur(t.sum);
  }

  function add(id, d = 1) {
    const l = cart.find(x => x.id === id);
    if (l) { l.qty += d; if (l.qty <= 0) cart = cart.filter(x => x !== l); }
    else if (d > 0) cart.push({ id, qty: 1 });
    render(d > 0 ? id : undefined);
  }

  tilesEl.addEventListener('click', e => {
    const tile = e.target.closest('.tile');
    if (tile) { if (pay.classList.contains('open')) return; add(tile.dataset.id); hideToast(); }
  });
  linesEl.addEventListener('click', e => {
    const b = e.target.closest('button[data-act]');
    if (b) add(b.closest('.line').dataset.id, b.dataset.act === 'inc' ? 1 : -1);
  });
  $$('.seg button').forEach(b => b.addEventListener('click', () => {
    tilesEl.dataset.view = b.dataset.view;
    $$('.seg button').forEach(x => x.setAttribute('aria-pressed', String(x === b)));
  }));

  /* Hinweis mit Rückgängig */
  const toast = $('#toast'), toastUndo = $('#toastUndo');
  let toastTimer, undoFn;
  function showToast(text, undo) {
    $('#toastText').textContent = text;
    undoFn = undo; toastUndo.hidden = !undo;
    toast.classList.add('show');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(hideToast, undo ? 6000 : 2400);
  }
  function hideToast() { toast.classList.remove('show'); clearTimeout(toastTimer); }
  toastUndo.addEventListener('click', () => { undoFn?.(); hideToast(); });
  clearBtn.addEventListener('click', () => {
    const before = cart; cart = []; render();
    showToast('Bon geleert', () => { cart = before; render(); });
  });

  /* ---------- Papier-Bon ---------- */
  function qr(seed) {
    const n = 25, cells = [];
    let s = seed >>> 0;
    const rnd = () => (s = (s * 1664525 + 1013904223) >>> 0) / 4294967296;
    const finder = (x, y) => [[0, 0], [n - 7, 0], [0, n - 7]].some(([fx, fy]) => x >= fx - 1 && x < fx + 8 && y >= fy - 1 && y < fy + 8);
    let d = '';
    for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) if (!finder(x, y) && rnd() > .5) d += `M${x} ${y}h1v1h-1z`;
    for (const [fx, fy] of [[0, 0], [n - 7, 0], [0, n - 7]]) d += `M${fx} ${fy}h7v7h-7zM${fx + 1} ${fy + 1}v5h5v-5zM${fx + 2} ${fy + 2}h3v3h-3z`;
    return `<svg viewBox="-1 -1 ${n + 2} ${n + 2}" aria-hidden="true"><path fill="#14171A" fill-rule="evenodd" d="${d}"/></svg>`;
  }
  function stamp() {
    const d = new Date(), p = v => String(v).padStart(2, '0');
    return `${p(d.getDate())}.${p(d.getMonth() + 1)}.${d.getFullYear()} ${p(d.getHours())}:${p(d.getMinutes())}`;
  }
  function receipt(list, method, given) {
    const t = totals(list);
    const rows = list.map(l => `<div class="paper-row"><span>${l.qty} × ${ITEMS[l.id].name}${l.note ? `<small>${l.note}</small>` : ''}</span><span>${num(ITEMS[l.id].price * l.qty)}</span></div>`).join('');
    const pf = t.pf ? `<div class="paper-row"><span>Pfand ${t.pfn} × 0,25</span><span>${num(t.pf)}</span></div>` : '';
    const payRows = method === 'card'
      ? `<div class="paper-row"><span>Karte</span><span>${num(t.sum)}</span></div>`
      : `<div class="paper-row"><span>Bar gegeben</span><span>${num(given)}</span></div><div class="paper-row"><span>Rückgeld</span><span>${num(given - t.sum)}</span></div>`;
    const vat = [t.v10 ? `10 % ${num(t.v10)}` : '', t.v20 ? `20 % ${num(t.v20)}` : ''].filter(Boolean).join(' · ');
    return `<p class="paper-shop">Dein Imbiss</p><p class="paper-meta">Bon 1042 · ${stamp()}</p><hr>${rows}${pf}<hr><div class="paper-row paper-sum"><span>Summe</span><span>${eur(t.sum)}</span></div>${payRows}<div class="paper-row" style="color:var(--paper-ink2);font-size:12.5px"><span>enthaltene MwSt</span><span>${vat}</span></div><hr><div class="paper-sig">${qr(t.sum * 31 + list.length)}<p><b>Signiert nach RKSV</b>Muster. So sieht dein Bon aus, mit deinem Namen und deinem Logo.</p></div>`;
  }

  /* ---------- Bezahlen ---------- */
  const pay = $('#pay'), stepsEl = $('#steps'), slot = $('#slot'), payNext = $('#payNext');
  const givenEl = $('#given'), changeEl = $('#change');
  let timers = [], lastPayBtn = null, paid = false;
  const later = (fn, ms) => timers.push(setTimeout(fn, reduce ? Math.min(ms, 160) : ms));
  const step = (i, s) => stepsEl.children[i]?.setAttribute('data-s', s);
  function setSteps(texts) {
    stepsEl.innerHTML = texts.map(t => `<li><span class="dot"><svg class="ic" viewBox="0 0 256 256" fill="currentColor" aria-hidden="true" focusable="false"><path d="M232.49,80.49l-128,128a12,12,0,0,1-17,0l-56-56a12,12,0,1,1,17-17L96,183,215.51,63.51a12,12,0,0,1,17,17Z"/></svg></span><span>${t}</span></li>`).join('');
  }
  function printPaper(method, given, done) {
    $('#payPaper').innerHTML = receipt(cart, method, given);
    slot.classList.add('printing'); slot.classList.remove('printed');
    void slot.offsetWidth;
    slot.classList.remove('printing'); slot.classList.add('printed');
    later(done, 1550);
  }
  function finish() { paid = true; payNext.disabled = false; $('#payX').setAttribute('data-off', ''); payNext.focus({ preventScroll: true }); }

  function openPay(method, btn) {
    if (!cart.length) return;
    const t = totals();
    lastPayBtn = btn; paid = false; hideToast();
    timers.forEach(clearTimeout); timers = [];
    $('#payTitle').textContent = method === 'card' ? 'Kartenzahlung' : 'Barzahlung';
    $('#payAmount').textContent = eur(t.sum);
    $('#payX').removeAttribute('data-off'); payNext.disabled = true;
    $('#payPaper').innerHTML = '';
    slot.classList.add('printing'); slot.classList.remove('printed');
    givenEl.hidden = changeEl.hidden = method === 'card';
    if (method === 'card') {
      setSteps([`${eur(t.sum)} ans Kartengerät gesendet`, 'Kunde hält die Karte hin', 'Zahlung bestätigt', 'Bon gedruckt und signiert']);
      step(0, 'run');
      later(() => { step(0, 'ok'); step(1, 'run'); }, 750);
      later(() => { step(1, 'ok'); step(2, 'run'); }, 2350);
      later(() => { step(2, 'ok'); step(3, 'run'); printPaper('card', 0, () => { step(3, 'ok'); finish(); }); }, 3000);
    } else {
      const notes = [500, 1000, 2000, 5000, 10000, 20000].filter(v => v > t.sum).slice(0, 3);
      givenEl.innerHTML = [`<button type="button" data-g="${t.sum}" aria-pressed="false">Passend</button>`, ...notes.map(v => `<button type="button" data-g="${v}" aria-pressed="false">${v / 100} €</button>`)].join('');
      changeEl.hidden = true;
      setSteps(['Geldlade springt auf', 'Bon gedruckt und signiert']);
    }
    pay.inert = false; bonMain.inert = true; pay.classList.add('open');
    $('#payTitle').focus({ preventScroll: true });
  }
  givenEl.addEventListener('click', e => {
    const b = e.target.closest('button'); if (!b || b.disabled) return;
    const g = +b.dataset.g, t = totals();
    $$('button', givenEl).forEach(x => { x.disabled = true; x.setAttribute('aria-pressed', String(x === b)); });
    $('#changeVal').textContent = eur(g - t.sum); changeEl.hidden = false;
    step(0, 'run');
    later(() => { step(0, 'ok'); step(1, 'run'); printPaper('cash', g, () => { step(1, 'ok'); finish(); }); }, 420);
  });
  function closePay(done) {
    timers.forEach(clearTimeout); timers = [];
    pay.classList.remove('open'); pay.inert = true; bonMain.inert = false;
    if (done) { cart = []; render(); showToast('Fertig. Der nächste Kunde ist dran.'); $('.tile', tilesEl).focus({ preventScroll: true }); }
    else lastPayBtn?.focus({ preventScroll: true });
  }
  $$('.pay-btn').forEach(b => b.addEventListener('click', () => openPay(b.dataset.pay, b)));
  $('#payX').addEventListener('click', () => closePay(false));
  payNext.addEventListener('click', () => closePay(true));
  pay.addEventListener('keydown', e => { if (e.key === 'Escape') closePay(paid); });

  render();

  /* ---------- Schalter für Extras ---------- */
  const optCard = $('#optCard');
  function renderOpts() {
    const on = $$('.sw[aria-checked="true"]', optCard);
    const plus = on.reduce((a, b) => a + (+b.dataset.plus || 0), 0);
    $('#optNote').textContent = on.map(b => b.dataset.note).join(', ') || 'ohne Änderung';
    $('#optPrice').textContent = eur(650 + plus);
  }
  /* Sprache der Bedienung: Schalter wechseln die Sprache, der Bon bleibt Deutsch */
  const LANG = {
    de: { name: 'Kebap', hint: 'Tipp die Schalter an', k: ['ohne Zwiebel', 'ohne Tomaten', 'ohne Sauce', 'scharf', 'extra Käse', 'extra Fleisch'] },
    en: { name: 'Kebab', hint: 'Tap the switches', k: ['no onions', 'no tomatoes', 'no sauce', 'spicy', 'extra cheese', 'extra meat'] },
    tr: { name: 'Kebap', hint: 'Anahtarlara dokun', k: ['soğansız', 'domatessiz', 'sossuz', 'acılı', 'ekstra peynir', 'ekstra et'] },
    zh: { name: '烤肉卷', hint: '点按开关', k: ['不要洋葱', '不要番茄', '不要酱', '辣', '加奶酪', '加肉'] },
    ar: { name: 'كباب', hint: 'اضغط على المفاتيح', k: ['بدون بصل', 'بدون طماطم', 'بدون صلصة', 'حار', 'جبن إضافي', 'لحم إضافي'] },
  };
  const optsEl = $('#opts'), optHead = $('#optHead');
  let langTimer;
  function setLang(code) {
    const L = LANG[code];
    $$('.langs button', optCard).forEach(b => b.setAttribute('aria-pressed', String(b.dataset.lang === code)));
    const apply = () => {
      for (const el of [optsEl, optHead]) { el.lang = code; el.dir = code === 'ar' ? 'rtl' : 'ltr'; }
      $('#optName').textContent = L.name; $('#optHint').textContent = L.hint;
      $$('.sw-label', optsEl).forEach((el, i) => { el.textContent = L.k[i]; });
      optsEl.classList.remove('swap'); optHead.classList.remove('swap');
    };
    clearTimeout(langTimer);
    if (reduce) return apply();
    optsEl.classList.add('swap'); optHead.classList.add('swap');
    langTimer = setTimeout(apply, 150);
  }
  $$('.langs button', optCard).forEach(b => b.addEventListener('click', () => setLang(b.dataset.lang)));

  optCard.addEventListener('click', e => {
    const b = e.target.closest('.sw'); if (!b) return;
    b.setAttribute('aria-checked', String(b.getAttribute('aria-checked') !== 'true'));
    renderOpts();
  });

  /* ---------- Ohne Internet, Ausfall der Signatur ---------- */
  const netSw = $('#netSw'), sigSw = $('#sigSw');
  const ICON = { ok: `<svg class="ic" viewBox="0 0 256 256" fill="currentColor" aria-hidden="true" focusable="false"><path d="M232.49,80.49l-128,128a12,12,0,0,1-17,0l-56-56a12,12,0,1,1,17-17L96,183,215.51,63.51a12,12,0,0,1,17,17Z"/></svg>`, wait: `<svg class="ic" viewBox="0 0 256 256" fill="currentColor" aria-hidden="true" focusable="false"><path d="M128,20A108,108,0,1,0,236,128,108.12,108.12,0,0,0,128,20Zm0,192a84,84,0,1,1,84-84A84.09,84.09,0,0,1,128,212Zm68-84a12,12,0,0,1-12,12H128a12,12,0,0,1-12-12V72a12,12,0,0,1,24,0v44h44A12,12,0,0,1,196,128Z"/></svg>`, sync: `<svg class="ic" viewBox="0 0 256 256" fill="currentColor" aria-hidden="true" focusable="false"><path d="M196.49,151.51a12,12,0,0,1-17,17L168,157v51a12,12,0,0,1-24,0V157l-11.51,11.52a12,12,0,1,1-17-17l32-32a12,12,0,0,1,17,0ZM160,36A92.08,92.08,0,0,0,79,84.37,68,68,0,1,0,72,220h28a12,12,0,0,0,0-24H72a44,44,0,0,1-1.81-87.95A91.7,91.7,0,0,0,68,128a12,12,0,0,0,24,0,68,68,0,1,1,132.6,21.29,12,12,0,1,0,22.8,7.51A92.06,92.06,0,0,0,160,36Z"/></svg>`, done: `<svg class="ic" viewBox="0 0 256 256" fill="currentColor" aria-hidden="true" focusable="false"><path d="M160,36A92.09,92.09,0,0,0,79,84.36,68,68,0,1,0,72,220h88a92,92,0,0,0,0-184Zm0,160H72a44,44,0,0,1-1.82-88A91.86,91.86,0,0,0,68,128a12,12,0,0,0,24,0,68,68,0,1,1,68,68Zm40.49-92.49a12,12,0,0,1,0,17l-48,48a12,12,0,0,1-17,0l-24-24a12,12,0,1,1,17-17L144,143l39.51-39.52A12,12,0,0,1,200.49,103.51Z"/></svg>`, warn: `<svg class="ic" viewBox="0 0 256 256" fill="currentColor" aria-hidden="true" focusable="false"><path d="M240.26,186.1,152.81,34.23h0a28.74,28.74,0,0,0-49.62,0L15.74,186.1a27.45,27.45,0,0,0,0,27.71A28.31,28.31,0,0,0,40.55,228h174.9a28.31,28.31,0,0,0,24.79-14.19A27.45,27.45,0,0,0,240.26,186.1Zm-20.8,15.7a4.46,4.46,0,0,1-4,2.2H40.55a4.46,4.46,0,0,1-4-2.2,3.56,3.56,0,0,1,0-3.73L124,46.2a4.77,4.77,0,0,1,8,0l87.44,151.87A3.56,3.56,0,0,1,219.46,201.8ZM116,136V104a12,12,0,0,1,24,0v32a12,12,0,0,1-24,0Zm28,40a16,16,0,1,1-16-16A16,16,0,0,1,144,176Z"/></svg>`, doc: `<svg class="ic" viewBox="0 0 256 256" fill="currentColor" aria-hidden="true" focusable="false"><path d="M68,100A12,12,0,0,1,80,88h96a12,12,0,0,1,0,24H80A12,12,0,0,1,68,100Zm12,52h96a12,12,0,0,0,0-24H80a12,12,0,0,0,0,24ZM236,56V208a12,12,0,0,1-17.37,10.73L192,205.42l-26.63,13.31a12,12,0,0,1-10.74,0L128,205.42l-26.63,13.31a12,12,0,0,1-10.74,0L64,205.42,37.37,218.73A12,12,0,0,1,20,208V56A20,20,0,0,1,40,36H216A20,20,0,0,1,236,56Zm-24,4H44V188.58l14.63-7.31a12,12,0,0,1,10.74,0L96,194.58l26.63-13.31a12,12,0,0,1,10.74,0L160,194.58l26.63-13.31a12,12,0,0,1,10.74,0L212,188.58Z"/></svg>` };
  const setPill = (id, s, icon, text) => { const el = $(id); el.dataset.s = s; el.innerHTML = icon + text; };
  const st = { net: true, sig: true, outage: false };
  let netTimer, sumTimer;
  function renderNet(changed) {
    netSw.setAttribute('aria-checked', String(st.net));
    sigSw.setAttribute('aria-checked', String(st.sig));
    $('#netState').textContent = st.net ? 'Internet ist an' : 'Internet ist aus';
    $('#sigState').textContent = st.sig ? 'Signatur ist bereit' : 'Signatur ausgefallen';
    setPill('#netCard', st.net ? '' : 'wait', st.net ? ICON.ok : ICON.wait, st.net ? 'geht' : 'wartet auf Netz');
    setPill('#netSig', st.sig ? '' : 'warn', st.sig ? ICON.ok : ICON.warn, st.sig ? 'geht' : 'Ausfall am Bon vermerkt');
    clearTimeout(netTimer);
    if (!st.net) setPill('#netSync', 'wait', ICON.wait, '3 Bons warten');
    else if (changed === 'net') {
      setPill('#netSync', 'sync', ICON.sync, 'Abgleich läuft');
      netTimer = setTimeout(() => setPill('#netSync', '', ICON.done, 'alles gesichert'), reduce ? 200 : 1500);
    }
    let hint;
    if (!st.sig) { st.outage = true; clearTimeout(sumTimer); setPill('#netSum', 'wait', ICON.wait, 'wartet auf die Signatur'); }
    if (changed === 'sig' && st.sig && st.outage) {
      st.outage = false;
      setPill('#netSum', 'sync', ICON.doc, 'wird erstellt');
      clearTimeout(sumTimer);
      sumTimer = setTimeout(() => setPill('#netSum', '', ICON.ok, 'erstellt, mit Beginn und Ende'), reduce ? 200 : 1100);
      hint = 'Signatur ist zurück. Kassa erstellt den Sammelbeleg selbst.';
    }
    if (!hint) hint = !st.net && !st.sig ? 'Bar bonieren und drucken geht trotzdem. Schalte wieder ein.'
      : !st.net ? 'Bar, Signatur und Drucker laufen weiter. Schalte wieder ein.'
      : !st.sig ? 'Kassa boniert weiter und vermerkt den Ausfall. Schalte wieder ein.'
      : 'Kassa gleicht jetzt von selbst ab.';
    $('#netHint').textContent = hint;
  }
  netSw.addEventListener('click', () => { st.net = !st.net; renderNet('net'); });
  sigSw.addEventListener('click', () => { st.sig = !st.sig; renderNet('sig'); });

  /* ---------- Muster-Bon beim Finanzamt ---------- */
  const finBon = $('#finBon');
  $('#finPaper').innerHTML = receipt([{ id: 'dueruem', qty: 2 }, { id: 'pommes', qty: 1 }, { id: 'cola', qty: 2 }], 'card', 0);
  if ('IntersectionObserver' in window && !reduce) {
    finBon.classList.add('printing');
    new IntersectionObserver((es, io) => es.forEach(en => {
      if (en.isIntersecting) { finBon.classList.remove('printing'); finBon.classList.add('printed'); io.disconnect(); }
    }), { threshold: .35 }).observe(finBon);
  }

  /* ---------- Kopieren ---------- */
  $$('.copy').forEach(b => b.addEventListener('click', () => {
    const text = b.dataset.copy;
    const ok = () => showToast(b.dataset.done);
    const fail = () => showToast('Kopieren geht hier nicht. Bitte markieren und kopieren.');
    if (navigator.clipboard?.writeText) navigator.clipboard.writeText(text).then(ok, fail); else fail();
  }));

  /* ---------- Angebote: Reiter ---------- */
  const tabs = $$('.offer-tab');
  const panels = tabs.map(t => document.getElementById(t.getAttribute('aria-controls')));
  function pick(id, { focus = false, animate = true } = {}) {
    tabs.forEach((t, i) => {
      const on = t.dataset.offer === id;
      t.setAttribute('aria-selected', String(on));
      t.tabIndex = on ? 0 : -1;
      panels[i].hidden = !on;
      if (on && animate && !reduce) { panels[i].classList.remove('enter'); void panels[i].offsetWidth; panels[i].classList.add('enter'); }
      if (on && focus) t.focus();
    });
  }
  if (tabs.length) {
    document.documentElement.classList.add('js');
    tabs.forEach((t, i) => {
      t.addEventListener('click', () => pick(t.dataset.offer));
      t.addEventListener('keydown', e => {
        const k = { ArrowRight: 1, ArrowLeft: -1, Home: 'first', End: 'last' }[e.key];
        if (k === undefined) return;
        e.preventDefault();
        const rtl = getComputedStyle(t).direction === 'rtl';
        const n = k === 'first' ? 0 : k === 'last' ? tabs.length - 1 : (i + (rtl ? -k : k) + tabs.length) % tabs.length;
        pick(tabs[n].dataset.offer, { focus: true });
      });
    });
    // Ein Link wie …#restaurant öffnet das Angebot und springt zum Abschnitt.
    const fromHash = () => {
      const id = location.hash.slice(1);
      if (!tabs.some(t => t.dataset.offer === id)) return false;
      pick(id, { animate: false });
      $('#angebote').scrollIntoView({ block: 'start' });
      return true;
    };
    if (!fromHash()) pick('imbiss', { animate: false });
    addEventListener('hashchange', fromHash);
  }

  /* ---------- Navigation: aktiver Abschnitt ---------- */
  const ind = $('.rail-ind'), chips = $('.chips');
  function setActive(id) {
    $$('[data-nav]').forEach(a => a.setAttribute('aria-current', String(a.dataset.nav === id)));
    const r = $(`.rail-nav [data-nav="${id}"]`);
    if (ind) { ind.style.opacity = r ? 1 : 0; if (r) ind.style.transform = `translateY(${r.offsetTop}px)`; }
    const c = $(`.chips [data-nav="${id}"]`);
    if (c && chips.scrollWidth > chips.clientWidth) chips.scrollTo({ left: c.offsetLeft - (chips.clientWidth - c.offsetWidth) / 2, behavior: reduce ? 'auto' : 'smooth' });
  }
  if ('IntersectionObserver' in window) {
    const seen = new Map();
    const io = new IntersectionObserver(es => {
      es.forEach(en => seen.set(en.target.dataset.sec, en.isIntersecting));
      const first = $$('[data-sec]').find(s => seen.get(s.dataset.sec));
      if (first) setActive(first.dataset.sec);
    }, { rootMargin: '-38% 0px -58% 0px' });
    $$('[data-sec]').forEach(s => io.observe(s));

    /* Mini-Bon am Handy: sichtbar, solange die Tasten im Bild sind und der Bon nicht */
    const mini = $('#mini'); let tilesIn = false, bonIn = false;
    const upd = () => { const show = tilesIn && !bonIn && cart.length > 0; mini.classList.toggle('show', show); mini.inert = !show; };
    new IntersectionObserver(es => { tilesIn = es[0].isIntersecting; upd(); }, { threshold: .15 }).observe(tilesEl);
    new IntersectionObserver(es => { bonIn = es[0].isIntersecting; upd(); }, { threshold: .12 }).observe($('#bon'));
    tilesEl.addEventListener('click', () => setTimeout(upd, 0));
  }
  setActive('kassa');
})();
