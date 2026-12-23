// Аккаунт карточкасы: қозғалатын фон + тірі аватар. Вебтегі assets/js/ava/ava.js-тің карточка бөлігі, сурет сол күйі шығады.
// Программа (lib/widgets/live/) A.set(...) деп шақырады, жауап port арқылы JSON болып қайтады.
const A = (() => {
  const FILM = ['lion', 'fox', 'panda', 'rabbit', 'chick', 'horse', 'unicorn'];
  const COL = {lion: '#ffd58a', fox: '#ffcfa6', panda: '#b9f0c4', rabbit: '#ffc4d8', chick: '#a8e6ff', horse: '#b9f0c4', unicorn: '#c9c4ff', tiger: '#a9dcff', owl: '#c9c4ff', monkey: '#ffd58a', dog_a: '#a8e6ff'};
  const calm = matchMedia('(prefers-reduced-motion: reduce)').matches, host = document.getElementById('c'), box = host.querySelector('.avx');
  const el = (t, c) => { const e = document.createElement(t); if (c) e.className = c; return e; };
  const send = o => { const s = JSON.stringify(o); if (window.Port) Port.postMessage(s); else parent.postMessage({ava: window.AVID, s}, '*'); };
  let cur = {kind: 'none', id: '', hat: 'none', mood: 'idle', bg: ''}, av = null, on = '', run = false, was = 0, slow = 0, low = false, told = false;
  const bg = el('canvas', 'bg'), img = el('img', 'bg'), t0 = Math.random() * 20 + 10;

  function born(c) {
    const a = {k: [c.kind, c.id, c.hat, c.mood, c.img].join('|'), tick() {}, poke() {}}; box.className = 'avx'; box.replaceChildren(); box.style.removeProperty('--c'); box.style.display = c.kind === 'hide' ? 'none' : '';
    if (c.kind === 'none' || c.kind === 'hide') { box.classList.add('ini'); box.textContent = c.ini || ''; return a; }
    if (c.kind === 'photo') { const i = el('img'); i.src = c.img; box.append(i); box.classList.add('ph'); return a; }
    const clip = el('span', 'avx_c'); box.append(clip); box.style.setProperty('--c', c.kind === 'live' ? Live.A[c.id].bg : COL[c.id]);
    if (c.kind === 'film') { const f = el('img'); f.src = c.film; clip.append(f); return a; }
    const cv = el('canvas'); clip.append(cv);
    if (c.kind === 'look') { cv.className = 'z'; cv.width = cv.height = 306; const o = Look.born(c.id); a.tick = dt => { Look.step(o, dt); Look.paint(cv, o); }; a.poke = () => Look.poke(o); return a; }
    const car = Live.A[c.id].car; cv.width = cv.height = car ? 600 : 438; box.classList.toggle('free', !!car);
    const o = Live.born(c.id, c.hat); o.shadow = false; if (car) o.big = 1.65;
    let next = 0; if (c.mood !== 'idle') { Live.feel(o, c.mood, 3200); next = 7.2; } else Live.feel(o, 'happy', 1200);
    a.tick = dt => { if (c.mood !== 'idle' && o.t > next) { Live.feel(o, c.mood, 3200); next = o.t + 7; } Live.step(o, dt, null); Live.paint(cv, o); };
    a.poke = () => Live.feel(o, 'happy', 1300);
    return a;
  }
  // ескі фон бірден жоғалмайды, жаңасының үстінде баяу өшеді
  function melt() { if (calm || !on || on === 'own' || !bg.width || !bg.isConnected) return; const o = el('canvas', 'bg old'); o.width = bg.width; o.height = bg.height; o.getContext('2d').drawImage(bg, 0, 0); host.prepend(o); o.onanimationend = () => o.remove(); }
  function set(c) {
    cur = c; if (!av || av.k !== [c.kind, c.id, c.hat, c.mood, c.img].join('|')) av = born(c);
    if (on !== c.bg || on === 'own' && img.getAttribute('src') !== c.bgimg) melt();
    on = c.bg; bg.remove(); img.remove(); if (on === 'own') { img.src = c.bgimg; host.prepend(img); } else if (on) host.prepend(bg);
    frame(.03, performance.now() / 1000);
  }
  function frame(dt, t) {
    if (av) av.tick(dt);
    if (on && on !== 'own') { const k = low ? .8 : 1.6, w = Math.round(host.clientWidth * k), h = Math.round(host.clientHeight * k); if (w && h) { if (bg.width !== w || bg.height !== h) { bg.width = w; bg.height = h; } try { Bg.draw(on, t + t0, bg); } catch (e) { on = ''; bg.remove(); } } }
    if (!told && host.clientWidth) { told = true; setTimeout(() => send({ready: 1}), 60); }
  }
  function loop(now) {
    if (!run) return; requestAnimationFrame(loop); const d = now - was; if (d < 30) return; was = now;
    slow = d > 60 && d < 3000 ? slow + 1 : Math.max(0, slow - .3); if (slow > 12) low = true; // телефон үлгермесе, фон кішірейеді
    frame(Math.min(.1, d / 1000), now / 1000);
  }
  const go = v => { if (calm) { frame(.03, 20); setTimeout(() => frame(.03, 20), 300); return; } if (v && !run) { run = true; was = performance.now(); requestAnimationFrame(loop); } else if (!v) run = false; };

  // Бас киім мен көңіл күйі батырмаларының суреті: дәл осы кейіпкердің өзінде
  function tiles(id, hat, hats, moods) {
    const pic = (h, m) => { const c = el('canvas'), o = Live.born(id, h); c.width = c.height = 168; o.shadow = false; o.blink = o.look = 99; o.go = 0; if (m && m !== 'idle') Live.feel(o, m, 0); for (let n = 0; n < 40; n++) Live.step(o, .03, [0, 0]); Live.paint(c, o); return c.toDataURL('image/png').split(',')[1]; };
    send({tiles: id + '|' + hat, hats: hats.map(h => pic(h, '')), moods: moods.map(m => pic(hat, m))});
  }
  // Тізімдерге арналған қозғалмайтын сурет, 400×400
  async function still() {
    const c = el('canvas'), x = c.getContext('2d'); c.width = c.height = 400;
    const q = x.createRadialGradient(140, 100, 0, 140, 100, 380); q.addColorStop(0, '#fff'); q.addColorStop(1, cur.kind === 'live' ? Live.A[cur.id].bg : COL[cur.id]); x.fillStyle = q; x.fillRect(0, 0, 400, 400);
    const t = el('canvas');
    if (cur.kind === 'live') { t.width = t.height = 440; const o = Live.born(cur.id, cur.hat); o.shadow = false; o.blink = o.look = 99; o.go = 0; if (cur.mood !== 'idle') Live.feel(o, cur.mood, 0); for (let n = 0; n < (Live.A[cur.id].car ? 1 : 40); n++) Live.step(o, .03, [0, 0]); Live.paint(t, o); x.drawImage(t, -20, -25); }
    else if (cur.kind === 'look') { t.width = t.height = 360; Look.paint(t, Look.born(cur.id)); x.drawImage(t, 20, 28); }
    else { const i = new Image(); i.src = window.AV.film; await i.decode(); x.drawImage(i, FILM.indexOf(cur.id) * 192, 0, 192, 192, 25, 35, 350, 350); }
    send({still: c.toDataURL('image/png').split(',')[1]});
  }
  // Суреттер (көлік, жануар) ашылып болғанша күтеді
  const boot = c => Promise.all(Object.values(window.AV).map(s => { const i = new Image(); i.src = s; return i.decode().catch(() => 0); })).then(() => { set(c); go(true); });
  return {set, go, tiles, still: () => still().catch(() => send({still: ''})), boot, poke: () => av && av.poke()};
})();
window.A = A;
