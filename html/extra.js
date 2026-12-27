/* Security, living, auctions, the agency, the admin screen, games and sounds. Uses the helpers of app.js. */
'use strict';

// ---------------------------------------------------------------- the home menu: two more pages
Object.assign(SIGNS, {
  alarm: 'M6 17V11a6 6 0 0 1 12 0v6M4 17h16M12 2v2M4 6l1.500 1.500M20 6l-1.500 1.500M10 20h4', sensor: 'M12 12h.01M8.500 15.500a5 5 0 0 1 0-7M15.500 8.500a5 5 0 0 1 0 7M5.500 18.500a9 9 0 0 1 0-13M18.500 5.500a9 9 0 0 1 0 13', steel: 'M6 3h12v18H6zM9 7h6M9 11h6M14.500 15h.01', camera: 'M3 7l13-3 2 6-13 3zM8 13v4h-4M18 10l3 1',
  store: 'M4 5h16v14H4zM4 12h16M12 5v14M8.500 8.500h.01M15.500 8.500h.01M8.500 15.500h.01M15.500 15.500h.01', hide: 'M5 4h14v16H5zM9 4v16M13 8h3M13 12h3', music: 'M9 18V6l10-2v12M9 18a2.500 2.500 0 1 1-2.500-2.500A2.500 2.500 0 0 1 9 18zM19 16a2.500 2.500 0 1 1-2.500-2.500A2.500 2.500 0 0 1 19 16z', party: 'M4 20l5-13 8 8zM14 4v3M19 6l-2 2M20 11h-3', eye: 'M2 12s4-7 10-7 10 7 10 7-4 7-10 7S2 12 2 12zM12 9a3 3 0 1 0 0 6 3 3 0 0 0 0-6z',
});
SUB.life = () => tr('life.sub');

const moment = (at) => `${date(at)} ${time(at)}`;

PAGES.safe = (d) => {
  const g = d.live.guard || {};
  const armed = g.alarm && d.live.armed;
  return `${cutaway(d, (map) => `${spot(map.door, d.broken ? tr('door.is_broken_short') : d.locked ? tr('main.locked') : tr('main.unlocked'), { on: true, picked: true, color: d.broken ? '#ff6b66' : d.locked ? '#35c48d' : '#e5bd5a' })}`)}
    <aside class="roll"><div class="panel_"><h3>${tr('guard.title')}</h3>${d.starter ? `<p>${tr('guard.starter')}</p>` : ['alarm', 'sensor', 'steel', 'camera', 'hide', 'store'].map((k) => `<div class="option"><span class="with">${sign_(k)}<span>${tr(`guard.${k}`)}<small>${tr(`guard.${k}_text`)}</small></span></span>${g[k] ? (k === 'alarm' ? toggle(armed, 'data-flip="guardArm"', tr('guard.alarm')) : `<b class="good">${tr('guard.on')}</b>`) : `<button type="button" class="btn dim" data-call="guardBuy" data-args='["${k}"]'>${money(d.limits.guard[k])}</button>`}</div>`).join('')}
      ${d.starter ? '' : `<div class="option"><span>${tr('guard.insurance')}<small>${tr('guard.insurance_text', money(d.limits.insurance.week), money(d.limits.insurance.pays))}</small></span>${toggle(d.live.insured, 'data-flip="insure"', tr('guard.insurance'))}</div>`}</div>
      <div class="panel_"><div class="head"><h3>${tr('tab.keys')}</h3><span class="muted">${tr('key.count', d.keys.length, d.limits.keys)}</span></div>${d.keys.map((k) => `<div class="keyrow"><div class="head"><b>${safe(k.name)}</b><button type="button" class="btn red" data-twice="keyTake" data-args='${safe(JSON.stringify([k.id]))}'>${tr('key.take')}</button></div>${k.share ? `<p class="small">${tr('key.pays', k.share)}</p>` : ''}<div class="rights">${['storage', 'furnish', 'garage'].map((r) => `<button type="button" class="switch${k[r] ? ' on' : ''}" data-call="keySet" data-args='${safe(JSON.stringify([k.id, r, !k[r]]))}'>${tr(`key.${r}`)}<i></i></button>`).join('')}</div></div>`).join('') || `<p class="muted" style="margin:1vh 0">${tr('key.none')}</p>`}<div class="pair"><button type="button" class="btn" data-call="keyGive">${tr('key.give')}</button><button type="button" class="btn dim" data-twice="locks" ${d.keys.length ? '' : 'disabled'}>${tr('guard.locks_for', money(d.limits.locks))}</button></div><p class="muted small">${tr('key.help')}</p></div>
      <div class="panel_"><h3>${tr('guard.events')}</h3>${(d.live.events || []).map((e) => `<div class="option"><span>${tr(`event.${e.kind}`)}${e.text ? `<small>${safe(e.text)}</small>` : ''}</span><span class="muted n">${moment(e.at)}</span></div>`).join('') || `<p>${tr('guard.no_events')}</p>`}</div></aside>
    <footer>${d.broken ? tile('lock', tr('door.is_broken_short'), tr('door.repair', d.limits.repair), 'data-call="repair"', 'bad_') : tile('lock', d.locked ? tr('main.locked') : tr('main.unlocked'), d.locked ? tr('main.press_open') : tr('main.press_lock'), 'data-call="lock"', d.locked ? 'good_' : 'warn_')}${g.camera ? tile('eye', tr('guard.watch'), d.inside ? tr('guard.watch_out') : tr('guard.watch_text'), d.inside ? 'disabled' : 'data-run="watch"') : ''}</footer>`;
};

// Music: every speaker that stands in the home can play
function player(d) {
  const speakers = d.items.filter((i) => i.placed && !i.yard && view.byModel[i.model]?.use === 'music');
  if (!speakers.length) {
    const offers = view.store.filter((i) => i.use === 'music').sort((a, b) => a.price - b.price).slice(0, 3);
    return `<div class="panel_"><h3>${tr('track.title')}</h3><p>${tr('track.none')}</p>${offers.map((i) => `<div class="option"><span>${safe(i.label)}</span>${d.inside && d.furnish ? `<button type="button" class="btn dim" data-place="${i.model}">${tr('place.buy', money(i.price + express(i.price, d)))}</button>` : `<b class="n">${money(i.price)}</b>`}</div>`).join('')}</div>`;
  }
  const now = d.music; const item = now?.id || speakers[0].id; const off = d.inside ? '' : 'disabled';
  const songs = d.live.songs || [];
  return `<div class="panel_ music"><h3>${tr('track.title')}</h3>${d.inside ? '' : `<p>${tr('items.go_in')}</p>`}
    ${now ? `<div class="playing">${sign_('music')}<span>${now.track ? tr(`track.${now.track}`) : safe(now.title || now.url)}</span></div><div class="ends"><span>${tr('track.volume')}</span><b class="n" id="loud-now">${now.volume}</b></div><input type="range" id="loud" min="1" max="100" value="${now.volume}" style="--v:${now.volume}%" data-item="${item}" ${off}><button type="button" class="btn red wide" data-track="0" data-item="${item}" ${off}>${tr('track.stop')}</button>` : ''}
    ${d.links && !d.links.length ? `<p class="muted small">${tr('track.no_script')}</p>` : ''}${d.links?.length ? `<div class="link"><input type="text" id="song" maxlength="300" placeholder="${tr('track.link')}" ${off}><button type="button" class="btn" data-song data-item="${item}" ${off}>${tr('track.play')}</button></div><p class="muted small">${tr('track.sites', d.links.map(safe).join(', '))}</p>${songs.length ? `<div class="songs">${songs.map((s, i) => `<button type="button" class="${now?.url === s.url ? 'on' : ''}" data-again="${i}" data-item="${item}" ${off}>${safe(s.title || s.url)}</button>`).join('')}</div>` : ''}` : ''}
    <div class="tracks">${[1, 2, 3, 4].map((n) => `<button type="button" class="btn ${now?.track === n ? '' : 'dim'}" data-track="${n}" data-item="${item}" ${off}>${tr(`track.${n}`)}</button>`).join('')}</div></div>`;
}
async function playLink(url, item) {
  const { data } = view;
  if (!url) return;
  const result = await run('musicLink', { item, url, volume: data.music?.volume });
  if (!result?.ok || view?.data !== data) return;
  data.music = result.music; data.live.songs = result.songs; drawHome(true);
}

PAGES.life = (d) => {
  const s = d.live.scores || {};
  const board = (kind) => `<div class="panel_"><h3>${tr(`game.${kind}`)}</h3>${(s[kind] || []).map((r, i) => `<div class="option"><span>${i + 1}. ${safe(r.name)}</span><b class="n">${number(r.points)}</b></div>`).join('') || `<p>${tr('game.nobody')}</p>`}</div>`;
  const mine = d.role === 'key';
  return `<div class="papers"><div class="col"><div class="panel_"><h3>${tr('life.party')}</h3><p>${d.party ? tr('life.party_till', time(d.party)) : tr('life.party_text', d.limits.party)}</p><button type="button" class="btn wide${d.party ? ' red' : ''}" data-call="party" data-args="[${!d.party}]">${d.party ? tr('life.party_end') : tr('life.party_start')}</button></div>
      <div class="panel_"><div class="option"><span>${tr('life.climate')}<small>${tr('life.climate_text', money(d.limits.climate))}</small></span>${toggle(d.live.climate, 'data-flip="climate"', tr('life.climate'))}</div>
      ${d.fixed ? '' : `<div class="option"><span>${tr('life.blinds')}<small>${tr('life.blinds_text')}</small></span>${toggle(d.live.blinds, 'data-flip="blinds"', tr('life.blinds'))}</div>`}
      <p style="margin-top:1.6vh">${tr('life.chime')}</p><div class="chips" style="margin-top:1vh">${[1, 2, 3, 4].map((n) => `<button type="button" class="chip${(d.live.chime || 1) === n ? ' on' : ''}" data-chime="${n}">${tr(`chime.${n}`)}</button>`).join('')}</div></div>
      ${mine ? `<div class="panel_"><h3>${tr('key.share')}</h3><p>${tr('key.share_text')}</p><div class="chips" style="margin-top:1vh">${[0, 25, 50].map((n) => `<button type="button" class="chip${d.share === n ? ' on' : ''}" data-call="keyShare" data-args='${safe(JSON.stringify([d.me, n]))}'>${n ? tr('light.percent', n) : tr('key.share_none')}</button>`).join('')}</div></div>` : ''}</div>
    <div class="panel_ fill"><h3>${tr('life.letters')}</h3><div class="scroll">${(d.live.letters || []).map((l, i) => `<article class="note"><p>${safe(l.text)}</p><div class="head"><span class="muted">${moment(l.at)}</span><button type="button" class="btn dim" data-letter="${i + 1}">${tr('life.letter_throw')}</button></div></article>`).reverse().join('') || `<p class="empty">${tr('life.no_letters')}</p>`}</div></div>
    <div class="col">${player(d)}${board('dart')}${board('arcade')}</div></div>`;
};

// ---------------------------------------------------------------- a home on the market, with its picture, instalments and auctions
const photos = {};
function withPhoto(home, image) {
  if (!home.photo) return;
  const show_ = (data) => { if (data && image.isConnected) { image.src = `data:image/webp;base64,${data}`; image.classList.add('street'); } };
  if (photos[home.id]) show_(photos[home.id]); else run('photoOf', { id: home.id }).then((data) => { if (typeof data === 'string' && data) { photos[home.id] = data; show_(data); } });
}
const plainListing = listing;
function richListing(home) {
  if (home.auction) {
    view = { name: 'listing', home };
    const least = home.auction.any ? Math.ceil(home.auction.bid * 1.05) : home.auction.bid;
    show(`<section class="panel listing"><div class="top"><div><h2>${safe(home.label)}</h2><span class="muted">${tr('auction.title')}, ${safe(home.zone)}</span></div>${cross()}</div><div class="plan"><img src="${plan(home.interior)}" alt=""></div>
      ${facts([[tr('home.size'), `${home.area} m², ${layout(home.layout)}`], [tr('home.garage'), home.garages ? tr('home.cars', home.garages) : tr('home.no_garage')], [tr('auction.ends'), moment(home.auction.ends)]])}
      <div class="price"><span>${home.auction.any ? tr('auction.highest') : tr('auction.start')}</span><b>${money(home.auction.bid)}</b></div>
      <div class="field"><label for="bid">${tr('auction.your_bid')}</label><input type="number" class="n" id="bid" min="${least}" value="${least}"></div>
      <button type="button" class="btn wide" data-bid>${tr('auction.place')}</button>${home.visit ? `<button type="button" class="btn dim wide" data-run="visit">${tr('home.visit')}</button>` : ''}<p class="muted" style="margin-top:1.4vh">${tr('auction.text')}</p></section>`);
  } else {
    plainListing(home); view.data = home;
    if (home.loan) box.querySelector('.listing .pair').insertAdjacentHTML('beforebegin', `<button type="button" class="btn dim wide" data-twice="loan" style="margin-top:1vh">${tr('loan.offer', money(home.loan.now), money(home.loan.week), home.loan.weeks)}</button>`);
  }
  withPhoto(home, box.querySelector('.plan img'));
}
const plainDeed = PAGES.bills;
PAGES.bills = (d) => {
  let html = plainDeed(d);
  if (d.loan > 0) html = html.replace('<div class="papers"><div class="col">', `<div class="papers"><div class="col"><div class="panel_"><h3>${tr('loan.title')}</h3><dl class="facts">${line_(tr('loan.left'), money(d.loan))}${line_(tr('loan.weekly'), money(Math.min(d.loan, d.loanWeek)))}</dl></div>`);
  if (d.role === 'owner' && !d.starter && !d.tenant) html = html.replace(/<\/div><\/div>$/, `<div class="panel_"><h3>${tr('gift.title')}</h3><p>${tr('gift.text')}</p><div class="pair" style="margin-top:1.2vh"><button type="button" class="btn dim" data-twice="gift">${tr('gift.give')}</button><button type="button" class="btn red" data-twice="cityBuy">${tr('gift.city', money(d.worth * d.limits.recover))}</button></div></div></div></div>`);
  return html;
};

// ---------------------------------------------------------------- the agency
const plainAgent = drawAgent;
function richAgent() {
  plainAgent();
  const a = view.agency;
  if (!a) return;
  box.querySelector('.tools-row').insertAdjacentHTML('beforebegin', `<div class="agency"><div class="panel_"><span class="muted">${tr('agency.week')}</span><b class="huge n">${money(a.earned)}</b><span class="muted">${tr('agency.sales', a.sales)}</span></div>
    <div class="panel_"><h3>${tr('agency.team')}</h3>${a.team.slice(0, 4).map((t) => `<div class="option"><span>${safe(t.name || '-')}<small>${tr('agency.sales', t.sales)}</small></span><b class="n">${money(t.earned)}</b></div>`).join('') || `<p>${tr('agency.nobody')}</p>`}</div>
    <div class="panel_"><h3>${tr('agency.work')}</h3>${[['drafts', a.work.drafts], ['open', a.work.open], ['plain', a.work.plain], ['auctions', a.work.auctions]].map(([k, v]) => `<div class="option"><span>${tr(`agency.${k}`)}</span><b class="n">${v}</b></div>`).join('')}</div></div>`);
}
drawAgent = richAgent; // eslint-disable-line no-func-assign

// ---------------------------------------------------------------- the admin screen
function admin(data) {
  view = { name: 'admin', homes: data.homes, search: view?.name === 'admin' ? view.search : '', open: view?.name === 'admin' ? view.open : null, log: view?.name === 'admin' ? view.log : [] };
  drawAdmin();
}
function drawAdmin() {
  const words = view.search.toLocaleLowerCase(tr('language'));
  const list = view.homes.filter((h) => !words || [h.label, h.owner, h.tenant, h.id].some((v) => String(v ?? '').toLocaleLowerCase(tr('language')).includes(words)));
  const pick = view.homes.find((h) => h.id === view.open);
  show(`<section class="whole"><header><div><h1>${tr('admin.title')}</h1><span>${tr('agent.sub', view.homes.length)}</span></div><input type="text" id="find" placeholder="${tr('store.search')}" value="${safe(view.search)}">${cross()}</header>
    <div class="shop"><div class="scroll"><div class="rows">${list.slice(0, 150).map((h) => `<button type="button" class="row${h.id === view.open ? ' on' : ''}" data-look="${h.id}"><span class="muted n" style="width:4.500vh">${h.id}</span><div class="grow"><b>${safe(h.label)}</b><span class="muted">${h.status === 'draft' ? tr('agent.draft_one') : h.auction ? tr('auction.title') : h.owner || h.tenant ? [h.owner, h.tenant && `${tr('admin.tenant')}: ${h.tenant}`].filter(Boolean).map(safe).join(', ') : tr('agent.open_one')}</span></div>${h.missed ? `<span class="bad">${h.sealed ? tr('admin.sealed') : tr('admin.missed', h.missed)}</span>` : ''}<span class="sum">${money(h.price)}</span></button>`).join('') || `<p class="empty">${tr('agent.empty')}</p>`}</div></div></div>
    <aside>${pick ? `<div class="panel_"><h3>${safe(pick.label)}</h3><dl class="facts">${line_(tr('admin.items'), number(pick.items))}${line_(tr('main.inside'), number(pick.people))}</dl><div class="pair" style="margin-top:1.200vh"><button type="button" class="btn" data-admin="go">${tr('admin.go')}</button><button type="button" class="btn dim" data-admin="debt" data-sure>${tr('admin.debt')}</button></div>${pick.starter ? '' : `<button type="button" class="btn red wide" data-admin="free" data-sure>${tr('admin.free')}</button>`}</div>
      <div class="panel_ fill"><h3>${tr('admin.log')}</h3><div class="scroll">${view.log.map((l) => `<div class="option"><span>${tr(`log.${l.action}`)}<small>${safe(l.name)}${l.detail && l.action !== 'commission' ? `, ${safe(l.detail)}` : ''}</small></span><span class="muted n">${l.amount ? `${money(l.amount)}<br>` : ''}${moment(l.at)}</span></div>`).join('') || `<p class="empty">${tr('bill.none')}</p>`}</div></div>` : `<div class="panel_"><p>${tr('admin.pick')}</p></div>`}</aside></section>`);
}

// ---------------------------------------------------------------- what the new buttons do
document.addEventListener('click', async (event) => {
  const el = event.target.closest('button');
  if (!el || el.disabled || !view) return;
  const d = el.dataset;
  if (d.flip) { const key = { guardArm: 'armed', insure: 'insured', climate: 'climate', blinds: 'blinds' }[d.flip]; const { live } = view.data; live[key] = !live[key]; run(d.flip, { id: view.data.id, args: [live[key]] }); drawHome(true); return; }
  if (d.chime) { view.data.live.chime = Number(d.chime); sound({ name: 'bell', kind: Number(d.chime), volume: 0.6 }); run('chime', { id: view.data.id, args: [Number(d.chime)] }); drawHome(true); return; }
  if (d.track !== undefined) { const { data } = view; const track = Number(d.track); data.music = track ? { id: Number(d.item), track, volume: data.music?.volume || 50 } : null; run('music', { item: Number(d.item), track }); drawHome(true); return; }
  if ('song' in d) { el.disabled = true; await playLink($('song').value.trim(), Number(d.item)); el.disabled = false; return; }
  if (d.again) { playLink(view.data.live.songs[Number(d.again)].url, Number(d.item)); return; }
  if (d.letter) { view.data.live.letters.splice(Number(d.letter) - 1, 1); run('letterDrop', { id: view.data.id, args: [Number(d.letter)] }); drawHome(true); return; }
  if (d.run === 'watch') { const { id } = view.data; shut(); run('watch', { id }); return; }
  if ('bid' in d) { el.disabled = true; const result = await run('bid', { id: view.home.id, amount: Number($('bid').value) }); if (result.ok) leave(); else el.disabled = false; return; }
  if (d.look) { view.open = Number(d.look); view.log = []; drawAdmin(); const log = await run('adminLog', { id: view.open }); if (view?.name === 'admin') { view.log = Array.isArray(log) ? log : []; drawAdmin(); } return; }
  if (d.admin) { const act = async () => { const result = await run('adminDo', { id: view.open, what: d.admin }); if (result.homes && view?.name === 'admin') { view.homes = result.homes; const log = await run('adminLog', { id: view.open }); if (view?.name === 'admin') { view.log = Array.isArray(log) ? log : []; drawAdmin(); } } }; if ('sure' in d) twice(el, act); else act(); return; }
  if (d.choice !== undefined) { shut(); post('chosen', { value: Number(d.choice) }); }
});
let loudness;
document.addEventListener('input', (event) => {
  if (event.target.id !== 'loud' || !view?.data?.music) return;
  const { value, dataset } = event.target; view.data.music.volume = Number(value); event.target.style.setProperty('--v', `${value}%`); $('loud-now').textContent = value;
  clearTimeout(loudness); loudness = setTimeout(() => run('musicVolume', { item: Number(dataset.item), volume: Number(value) }), 180);
});
document.addEventListener('keydown', (event) => { if (event.target.id === 'song' && event.key === 'Enter') { event.preventDefault(); playLink(event.target.value.trim(), Number(event.target.closest('.link').querySelector('button').dataset.item)); } });
document.addEventListener('input', (event) => {
  if (event.target.id !== 'find' || view?.name !== 'admin') return;
  view.search = event.target.value; drawAdmin(); const field = $('find'); field.focus(); field.setSelectionRange(field.value.length, field.value.length);
});

// ---------------------------------------------------------------- a short list to choose from
function choose({ title, rows }) {
  view = { name: 'choose' };
  show(`<section class="panel choose"><div class="top"><h2>${safe(title)}</h2><button type="button" class="x" data-none aria-label="${tr('ui.close')}">×</button></div>${rows.map((r) => `<button type="button" class="row" data-choice="${r.value}"><b class="grow">${safe(r.label)}</b><span class="muted">${safe(r.text)}</span></button>`).join('')}</section>`);
  box.querySelector('[data-none]').onclick = () => { shut(); post('chosen', {}); };
}

// ---------------------------------------------------------------- games
let playing;
function game({ kind, scores }) {
  view = { name: 'game' };
  show(`<section class="panel game ${kind}"><div class="top"><div><h2>${tr(`game.${kind}`)}</h2><span class="muted" id="game-help">${tr(`game.${kind}_help`)}</span></div><button type="button" class="x" data-stop aria-label="${tr('ui.close')}">×</button></div><div class="table"><canvas id="field" width="${kind === 'dart' ? 620 : 900}" height="${kind === 'dart' ? 620 : 420}"></canvas><div><b id="round"></b><ol id="board"></ol></div></div></section>`);
  board(scores);
  box.querySelector('[data-stop]').onclick = stopGame;
  playing = kind === 'dart' ? darts($('field')) : runner($('field'));
}
function board(scores) { const el = $('board'); if (el) el.innerHTML = (Array.isArray(scores) ? scores : []).map((s) => `<li><span>${safe(s.name)}</span><b>${number(s.points)}</b></li>`).join('') || `<li class="muted">${tr('game.nobody')}</li>`; }
function stopGame() { playing?.stop(); playing = null; shut(); post('played'); }
const report = (points) => post('score', { points }).then((r) => { if (r?.scores) board(r.scores); });
addEventListener('keydown', (e) => {
  if (e.key === 'Escape' && view?.name === 'game') { e.stopImmediatePropagation(); stopGame(); } else if (e.key === 'Escape' && view?.name === 'choose') { e.stopImmediatePropagation(); shut(); post('chosen', {}); } else if (playing && (e.code === 'Space' || e.code === 'ArrowUp')) { e.preventDefault(); if (!e.repeat) playing.press(); }
}, true);
addEventListener('keyup', (e) => { if (playing && (e.code === 'Space' || e.code === 'ArrowUp')) playing.release?.(); });

const RING = [20, 1, 18, 4, 13, 6, 10, 15, 2, 17, 3, 19, 7, 16, 8, 11, 14, 9, 12, 5];
function dartPoints(dx, dy) {
  const far = Math.hypot(dx, dy);
  if (far < 0.037) return 50; if (far < 0.094) return 25; if (far > 1) return 0;
  const value = RING[Math.floor(((Math.atan2(dx, -dy) / Math.PI * 180 + 360 + 9) % 360) / 18)];
  return far > 0.953 ? value * 2 : far > 0.582 && far < 0.629 ? value * 3 : value;
}
// The hand never stands still. Click to throw, three darts make a round
function darts(canvas) {
  const c = canvas.getContext('2d'); const size = canvas.width; const R = size * 0.41; const mid = size / 2;
  let aim = { x: 0, y: 0 }; let hits = []; let frame; let wait = 0; const start = performance.now();
  const hand = () => { const t = (performance.now() - start) / 1000; const shake = 0.13; return { x: aim.x + shake * (Math.sin(t * 2.3) * 0.7 + Math.sin(t * 5.1 + 1) * 0.35), y: aim.y + shake * (Math.cos(t * 1.9 + 0.6) * 0.7 + Math.sin(t * 4.3) * 0.35) }; };
  const slice = (i, r0, r1, color) => { const a = (i * 18 - 99) * Math.PI / 180; c.beginPath(); c.arc(mid, mid, R * r1, a, a + Math.PI / 10); c.arc(mid, mid, R * r0, a + Math.PI / 10, a, true); c.closePath(); c.fillStyle = color; c.fill(); };
  function draw() {
    if (!canvas.isConnected) return;
    c.clearRect(0, 0, size, size); c.fillStyle = '#15161a'; c.beginPath(); c.arc(mid, mid, size * 0.495, 0, 7); c.fill();
    for (let i = 0; i < 20; i++) { const dark = i % 2 === 0; slice(i, 0.094, 1, dark ? '#24252b' : '#e6d8b8'); slice(i, 0.582, 0.629, dark ? '#b8433a' : '#2f8f66'); slice(i, 0.953, 1, dark ? '#b8433a' : '#2f8f66'); }
    c.strokeStyle = 'rgba(200,205,215,.5)'; c.lineWidth = 1.2; [1, 0.953, 0.629, 0.582, 0.094].forEach((r) => { c.beginPath(); c.arc(mid, mid, R * r, 0, 7); c.stroke(); });
    c.fillStyle = '#2f8f66'; c.beginPath(); c.arc(mid, mid, R * 0.094, 0, 7); c.fill(); c.fillStyle = '#b8433a'; c.beginPath(); c.arc(mid, mid, R * 0.037, 0, 7); c.fill();
    c.fillStyle = '#fff'; c.font = `600 ${size * 0.036}px Figtree, sans-serif`; c.textAlign = 'center'; c.textBaseline = 'middle';
    RING.forEach((v, i) => { const a = (i * 18 - 90) * Math.PI / 180; c.fillText(v, mid + Math.cos(a) * R * 1.1, mid + Math.sin(a) * R * 1.1); });
    hits.forEach((h) => { const x = mid + h.x * R; const y = mid + h.y * R; c.strokeStyle = '#3fb6ff'; c.lineWidth = 5; c.beginPath(); c.moveTo(x, y); c.lineTo(x + 20, y + 26); c.stroke(); c.fillStyle = '#fff'; c.beginPath(); c.arc(x, y, 4, 0, 7); c.fill(); });
    if (hits.length < 3) { const h = hand(); const x = mid + h.x * R; const y = mid + h.y * R; c.strokeStyle = '#fff'; c.lineWidth = 2.5; c.beginPath(); c.arc(x, y, 13, 0, 7); c.moveTo(x - 20, y); c.lineTo(x - 6, y); c.moveTo(x + 6, y); c.lineTo(x + 20, y); c.moveTo(x, y - 20); c.lineTo(x, y - 6); c.moveTo(x, y + 6); c.lineTo(x, y + 20); c.stroke(); }
    const text = hits.length ? `${hits.map((h) => h.points).join(' + ')} = ${hits.reduce((q, h) => q + h.points, 0)}` : ''; if ($('round').textContent !== text) $('round').textContent = text;
    frame = requestAnimationFrame(draw);
  }
  const press = () => {
    if (performance.now() < wait) return;
    if (hits.length >= 3) { hits = []; return; }
    const h = hand(); hits.push({ ...h, points: dartPoints(h.x, h.y) }); tick(300, 0.06); wait = performance.now() + 350;
    if (hits.length === 3) { report(hits.reduce((s, q) => s + q.points, 0)); wait = performance.now() + 1100; }
  };
  canvas.onmousemove = (e) => { const b = canvas.getBoundingClientRect(); aim = { x: ((e.clientX - b.left) / b.width * size - mid) / R, y: ((e.clientY - b.top) / b.height * size - mid) / R }; };
  canvas.onmousedown = press; draw();
  return { press, stop: () => cancelAnimationFrame(frame) };
}
// Boulevard: a skater jumps over what lies on the pavement
function runner(canvas) {
  const c = canvas.getContext('2d'); const W = canvas.width; const H = canvas.height; const ground = H * 0.82;
  let me; let things; let speed; let far; let over; let last; let frame; let next; let held;
  const reset = () => { me = { y: 0, v: 0 }; things = []; speed = 330; far = 0; over = false; next = 1.2; held = false; };
  reset(); over = null; last = performance.now();
  const palm = (x, h, color) => { c.strokeStyle = color; c.lineWidth = 6; c.beginPath(); c.moveTo(x, ground); c.quadraticCurveTo(x + 6, ground - h * 0.6, x + 2, ground - h); c.stroke(); c.lineWidth = 4; for (let i = 0; i < 9; i++) { const a = Math.PI * i / 8; c.beginPath(); c.moveTo(x + 2, ground - h); c.quadraticCurveTo(x + 2 - Math.cos(a) * 24, ground - h - Math.sin(a) * 26 - 8, x + 2 - Math.cos(a) * 44, ground - h + 12 - Math.sin(a) * 16); c.stroke(); } };
  function step(now) {
    if (!canvas.isConnected) return;
    const dt = Math.min(0.033, (now - last) / 1000); last = now;
    if (over === false) {
      far += speed * dt; speed += 7.5 * dt; me.v += (held && me.v < 0 ? 1500 : 2700) * dt; me.y = Math.min(0, me.y + me.v * dt); if (me.y === 0) me.v = 0;
      next -= dt; if (next <= 0) { const k = Math.floor(Math.random() * 3); things.push({ x: W + 40, k, w: [34, 26, 62][k], h: [34, 58, 26][k] }); next = 0.75 + Math.random() * 1.1 * (420 / speed); }
      things.forEach((t) => { t.x -= speed * dt; }); things = things.filter((t) => t.x > -90);
      if (things.some((t) => t.x < 132 && t.x + t.w > 100 && -me.y < t.h - 6)) { over = true; tick(120, 0.25); report(Math.min(5000, Math.floor(far / 10))); }
    }
    const sky = c.createLinearGradient(0, 0, 0, ground); sky.addColorStop(0, '#2d2350'); sky.addColorStop(0.55, '#c4566e'); sky.addColorStop(1, '#ffb673'); c.fillStyle = sky; c.fillRect(0, 0, W, ground);
    c.fillStyle = '#ffe1a6'; c.beginPath(); c.arc(W * 0.7, ground - 90, 58, 0, 7); c.fill();
    c.fillStyle = '#5b3a63'; for (let i = 0; i < 16; i++) { const w = 74; const x = ((i * w - far * 0.12) % (16 * w) + 16 * w) % (16 * w) - w; const h = 50 + (i * 53 % 95); c.fillRect(x, ground - h, w - 8, h); }
    for (let i = 0; i < 6; i++) palm(((i * 210 - far * 0.45) % 1260 + 1260) % 1260 - 80, 150 + (i * 37 % 60), '#33203f');
    c.fillStyle = '#25262d'; c.fillRect(0, ground, W, H - ground); c.fillStyle = '#4b4d57'; c.fillRect(0, ground, W, 7); for (let i = 0; i < 12; i++) c.fillRect(((i * 90 - far) % 1080 + 1080) % 1080 - 60, ground + 36, 44, 5);
    things.forEach((t) => { if (t.k === 0) { c.fillStyle = '#d98a3a'; c.fillRect(t.x, ground - t.h, t.w, t.h); c.strokeStyle = '#8a5220'; c.lineWidth = 3; c.strokeRect(t.x + 2, ground - t.h + 2, t.w - 4, t.h - 4); } else if (t.k === 1) { c.fillStyle = '#c0453b'; c.beginPath(); c.roundRect(t.x, ground - t.h, t.w, t.h, 7); c.fill(); c.fillRect(t.x - 5, ground - t.h * 0.62, t.w + 10, 9); } else { c.fillStyle = '#ffd35c'; c.fillRect(t.x, ground - t.h, t.w, 12); c.fillStyle = '#17181a'; for (let i = 0; i < 3; i++) c.fillRect(t.x + 6 + i * 20, ground - t.h, 9, 12); c.fillStyle = '#e8e8ec'; c.fillRect(t.x + 5, ground - 14, 5, 14); c.fillRect(t.x + t.w - 10, ground - 14, 5, 14); } });
    const y = ground + me.y; const lean = me.y < 0 ? -0.18 : Math.sin(far / 40) * 0.03; c.save(); c.translate(116, y - 10); c.rotate(lean);
    c.fillStyle = '#17181a'; c.beginPath(); c.arc(-15, 6, 5, 0, 7); c.arc(15, 6, 5, 0, 7); c.fill(); c.fillStyle = '#3fb6ff'; c.beginPath(); c.roundRect(-25, -3, 50, 6, 3); c.fill();
    c.strokeStyle = '#27304a'; c.lineWidth = 8; c.lineCap = 'round'; c.beginPath(); c.moveTo(-10, -5); c.lineTo(-4, -20); c.lineTo(2, -30); c.moveTo(11, -5); c.lineTo(8, -19); c.lineTo(2, -30); c.stroke(); c.strokeStyle = '#f2f2f4'; c.lineWidth = 12; c.beginPath(); c.moveTo(2, -34); c.lineTo(0, -50); c.stroke(); c.strokeStyle = '#8a5a3c'; c.lineWidth = 5; c.beginPath(); c.moveTo(0, -48); c.lineTo(-16, -38); c.moveTo(0, -48); c.lineTo(17, -42); c.stroke(); c.fillStyle = '#8a5a3c'; c.beginPath(); c.arc(1, -63, 8, 0, 7); c.fill(); c.fillStyle = '#c0453b'; c.beginPath(); c.arc(1, -65, 8.500, Math.PI, 0); c.fill(); c.fillRect(1, -67, 14, 3); c.restore();
    c.fillStyle = '#fff'; c.font = '700 26px Figtree, sans-serif'; c.textAlign = 'right'; c.fillText(number(far / 10), W - 24, 42);
    if (over !== false) { c.fillStyle = 'rgba(16,17,20,.62)'; c.fillRect(0, 0, W, H); c.fillStyle = '#fff'; c.textAlign = 'center'; c.font = '700 34px Figtree, sans-serif'; c.fillText(over ? tr('game.over', number(far / 10)) : tr('game.arcade'), W / 2, H / 2 - 8); c.font = '600 19px Figtree, sans-serif'; c.fillText(tr('game.start'), W / 2, H / 2 + 28); }
    frame = requestAnimationFrame(step);
  }
  const press = () => { if (over !== false) { reset(); return; } if (me.y === 0) { me.v = -820; held = true; tick(520, 0.05); } };
  canvas.onmousedown = press; canvas.onmouseup = () => { held = false; }; frame = requestAnimationFrame(step);
  return { press, release: () => { held = false; }, stop: () => cancelAnimationFrame(frame) };
}

// ---------------------------------------------------------------- sounds, all made here
let air;
const audio = () => { air = air || new AudioContext(); if (air.state === 'suspended') air.resume(); return air; };
function note(out, freq, at, long, { type = 'sine', level = 0.3, attack = 0.005, to } = {}) {
  const a = audio(); const o = a.createOscillator(); const g = a.createGain(); o.type = type; o.frequency.setValueAtTime(freq, at); if (to) o.frequency.exponentialRampToValueAtTime(to, at + long);
  g.gain.setValueAtTime(0.0001, at); g.gain.exponentialRampToValueAtTime(level, at + attack); g.gain.exponentialRampToValueAtTime(0.0001, at + long); o.connect(g).connect(out); o.start(at); o.stop(at + long + 0.02);
}
let hiss;
function noise(out, at, long, level, low, type = 'highpass') {
  const a = audio(); if (!hiss) { hiss = a.createBuffer(1, a.sampleRate * 2, a.sampleRate); const d = hiss.getChannelData(0); for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1; }
  const s = a.createBufferSource(); s.buffer = hiss; s.loop = true; const f = a.createBiquadFilter(); f.type = type; f.frequency.value = low; const g = a.createGain(); g.gain.setValueAtTime(level, at); g.gain.exponentialRampToValueAtTime(0.0001, at + long); s.connect(f).connect(g).connect(out); s.start(at, Math.random()); s.stop(at + long + 0.02);
}
const tick = (freq, level) => note(audio().destination, freq, audio().currentTime, 0.09, { type: 'triangle', level, to: freq * 0.6 });
const loops = {};
function sound({ name, volume = 0.5, kind = 1 }) {
  const a = audio(); const now = a.currentTime + 0.02;
  if (name === 'bell') {
    const out = a.createGain(); out.gain.value = volume; out.connect(a.destination);
    if (kind === 1) { note(out, 659, now, 1.4, { level: 0.4 }); note(out, 1318, now, 0.7, { level: 0.1 }); note(out, 523, now + 0.55, 1.8, { level: 0.4 }); note(out, 1046, now + 0.55, 0.9, { level: 0.1 }); }
    if (kind === 2) [523, 659, 784, 1046].forEach((f, i) => note(out, f, now + i * 0.17, 0.9, { type: 'triangle', level: 0.32 }));
    if (kind === 3) [0, 0.34].forEach((t) => note(out, 118, now + t, 0.26, { type: 'square', level: 0.16, attack: 0.02 }));
    if (kind === 4) [880, 1174, 988, 1318].forEach((f, i) => { note(out, f, now + i * 0.24, 1.5, { level: 0.22 }); note(out, f * 2.76, now + i * 0.24, 0.5, { level: 0.05 }); });
    return;
  }
  let loop = loops[name];
  if (!loop && volume > 0) {
    loop = loops[name] = { out: a.createGain() }; loop.out.gain.value = 0; loop.out.connect(a.destination);
    const play_ = () => { const t = a.currentTime + 0.05; if (name === 'siren') { note(loop.out, 1500, t, 0.24, { type: 'square', level: 0.12, attack: 0.01 }); note(loop.out, 1120, t + 0.25, 0.24, { type: 'square', level: 0.12, attack: 0.01 }); } else noise(loop.out, t, 1.2, 0.18, 900, 'bandpass'); };
    play_(); loop.timer = setInterval(play_, name === 'siren' ? 500 : 420);
  }
  if (!loop) return;
  loop.out.gain.setTargetAtTime(volume, a.currentTime, 0.12);
  clearTimeout(loop.end);
  loop.end = setTimeout(() => { clearInterval(loop.timer); loop.out.disconnect(); delete loops[name]; }, volume > 0 ? (name === 'water' ? 12000 : 1800) : 250);
}

// Four pieces of our own, played live: chords, bass and drums from a pattern
const TRACKS = [
  { bpm: 82, swing: 0.16, chords: [[57, 60, 64, 67], [62, 65, 69, 72], [55, 59, 62, 65], [60, 64, 67, 71]], bass: 'x..x..x.x...x.x.', kick: 'x.....x.x.x.....', snare: '....x.......x...', hat: 'x.x.x.x.x.x.x.xx', lead: 'triangle', tone: 900 },
  { bpm: 94, swing: 0.05, chords: [[52, 59, 64, 67], [52, 59, 63, 66], [48, 55, 60, 64], [47, 54, 59, 63]], bass: 'x.x...x.x.x...xx', kick: 'x..x..x...x..x..', snare: '....x.......x..x', hat: 'xxxxxxxxxxxxxxxx', lead: 'sawtooth', tone: 700, high: 'x...x...x..x..x.' },
  { bpm: 112, swing: 0.02, chords: [[60, 64, 67, 71], [57, 60, 64, 67], [53, 57, 60, 64], [55, 59, 62, 67]], bass: 'x.x.x.x.x.x.x.x.', kick: 'x...x...x...x...', snare: '....x.......x...', hat: '..x...x...x...x.', lead: 'square', tone: 1400, high: 'x..x..x..x..x.x.' },
  { bpm: 70, swing: 0.1, chords: [[50, 57, 60, 65], [55, 58, 62, 65], [48, 55, 58, 64], [53, 57, 60, 64]], bass: 'x.......x.....x.', kick: 'x.........x.....', snare: '........x.......', hat: 'x...x...x...x...', lead: 'sine', tone: 1100, high: '....x.....x...x.' },
];
const hz = (midi) => 440 * 2 ** ((midi - 69) / 12);
let radio; let stream;
// A direct link to a file or a radio station
function link(data) {
  if (!data?.url) { if (stream) { stream.pause(); stream.removeAttribute('src'); stream.load(); stream = null; } return; }
  if (stream?.dataset.url !== data.url) {
    link(); stream = new Audio(data.url); stream.dataset.url = data.url; stream.loop = true; stream.volume = 0;
    const mine = stream; const passed = data.passed || 0;
    mine.addEventListener('loadedmetadata', () => { if (Number.isFinite(mine.duration) && mine.duration > 1) mine.currentTime = passed % mine.duration; }, { once: true });
    mine.play().catch(() => {});
  }
  stream.volume = Math.max(0, Math.min(1, data.volume * 0.5));
}
function music(data) {
  link(data);
  if (data?.url) { if (radio) music(); return; }
  if (!data) { if (radio) { clearInterval(radio.timer); radio.out.gain.setTargetAtTime(0, audio().currentTime, 0.15); const old = radio.out; setTimeout(() => old.disconnect(), 900); radio = null; } return; }
  if (!radio || radio.track !== data.track) {
    music(); const a = audio(); const t = TRACKS[data.track - 1]; if (!t) return;
    const out = a.createGain(); out.gain.value = 0; const soft = a.createBiquadFilter(); soft.type = 'lowpass'; soft.frequency.value = t.tone; soft.connect(out); const press = a.createDynamicsCompressor(); out.connect(press).connect(a.destination);
    const mine = radio = { track: data.track, out, step: 0, at: a.currentTime + 0.1 };
    const beat = 60 / t.bpm / 4;
    mine.timer = setInterval(() => {
      while (mine.at < a.currentTime + 0.35) {
        const i = mine.step % 16; const bar = Math.floor(mine.step / 16); const chord = t.chords[bar % 4]; const at = mine.at + (i % 2 ? beat * t.swing : 0); const on = (row) => row?.[i] === 'x';
        if (i === 0) chord.forEach((n) => note(soft, hz(n), at, beat * 15, { type: t.lead, level: 0.05, attack: 0.09 }));
        if (i === 8 && t.bpm > 80) chord.slice(1).forEach((n) => note(soft, hz(n + 12), at, beat * 5, { type: t.lead, level: 0.025, attack: 0.02 }));
        if (on(t.bass)) note(out, hz(chord[0] - 24 + (i === 14 ? 7 : 0)), at, beat * 2.4, { type: 'triangle', level: 0.3 });
        if (on(t.kick)) note(out, 128, at, 0.2, { level: 0.6, to: 42 });
        if (on(t.snare)) { noise(out, at, 0.15, 0.16, 1700); note(out, 210, at, 0.09, { type: 'triangle', level: 0.14 }); }
        if (on(t.hat)) noise(out, at, 0.04, i % 4 === 2 ? 0.06 : 0.035, 7500);
        if (on(t.high) && bar % 4 > 1) note(out, hz(chord[(i * 5 + bar) % 4] + 12), at, beat * 1.8, { type: 'triangle', level: 0.07 });
        mine.at += beat; mine.step += 1;
      }
    }, 90);
  }
  radio.out.gain.setTargetAtTime(data.volume * 0.75, audio().currentTime, 0.18);
}

// Pictures for the windows and of the game's apartments
function scene({ width, height, kind }) {
  eye = eye || openEye();
  document.body.style.visibility = 'hidden';
  requestAnimationFrame(() => requestAnimationFrame(() => {
    eye.look();
    const small = document.createElement('canvas'); small.width = width; small.height = height;
    const pen = small.getContext('2d'); pen.imageSmoothingQuality = 'high'; const w = Math.min(eye.canvas.width, eye.canvas.height * 16 / 9); const h = w * 9 / 16;
    pen.drawImage(eye.canvas, (eye.canvas.width - w) / 2, (eye.canvas.height - h) / 2, w, h, 0, 0, width, height);
    document.body.style.visibility = '';
    post('scene', { image: small.toDataURL(`image/${kind}`, 0.88).split(',')[1] });
  }));
}

// The agent's picture: the whole view, without anything of the page
function snap() {
  eye = eye || openEye();
  document.body.style.visibility = 'hidden';
  requestAnimationFrame(() => requestAnimationFrame(() => {
    eye.look();
    const small = document.createElement('canvas'); small.width = 960; small.height = 540;
    const pen = small.getContext('2d'); pen.imageSmoothingQuality = 'high'; const w = Math.min(eye.canvas.width, eye.canvas.height * 16 / 9) * 0.92; const h = w * 9 / 16;
    pen.drawImage(eye.canvas, (eye.canvas.width - w) / 2, (eye.canvas.height - h) / 2, w, h, 0, 0, 960, 540);
    document.body.style.visibility = '';
    post('snap', { image: small.toDataURL('image/webp', 0.78).split(',')[1] });
  }));
}

Object.assign(ACTIONS, { listing: richListing, admin, choose, game, sound, music, snap, scene });
post('ready');
