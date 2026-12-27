'use strict';
const $ = (id) => document.getElementById(id);
const calm = matchMedia('(prefers-reduced-motion: reduce)').matches;
const play = (el, frames, options) => el.animate(frames, { easing: 'cubic-bezier(.2, .8, .3, 1)', fill: 'backwards', ...options, duration: calm ? 1 : options.duration }).finished.catch(() => {});
const post = (name, body = {}) => (window.GetParentResourceName
  ? fetch(`https://${GetParentResourceName()}/${name}`, { method: 'POST', body: JSON.stringify(body) }).then((r) => r.json()).catch(() => ({}))
  : Promise.resolve(window.FAKE?.(name, body) ?? {}));
const run = (action, body = {}) => post('do', { action, ...body });
const safe = (text) => String(text ?? '').replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
const money = (value) => `$${String(Math.round(value)).replace(/\B(?=(\d{3})+$)/g, tr('number.separator'))}`;
const number = (value) => String(Math.round(value)).replace(/\B(?=(\d{3})+$)/g, tr('number.separator'));
const plan = (interior) => `homes/${String(interior).padStart(2, '0')}.webp`;
const layout = (value) => (/^\d/.test(value) ? value : tr(`layout.${value}`));
const facts = (rows) => `<dl class="facts">${rows.filter(Boolean).map(([k, v]) => `<div><dt>${k}</dt><dd>${v}</dd></div>`).join('')}</dl>`;

const box = $('window');
let view = null;        // the open window

function show(html, enter) {
  const fresh = box.hidden;
  box.innerHTML = html;
  box.hidden = false;
  if (fresh || enter) play(box.firstElementChild, [{ opacity: 0, scale: 0.98 }, { opacity: 1, scale: 1 }], { duration: 200 });
}
function shut() { box.hidden = true; box.innerHTML = ''; view = null; }
const leave = () => { shut(); post('close'); };
const cross = () => `<button type="button" class="x" data-close aria-label="${tr('ui.close')}">×</button>`;

function toast({ text, good }) {
  [...document.querySelectorAll('.toast')].slice(2).forEach((old) => old.remove());
  const el = document.createElement('div');
  el.className = `toast${good ? ' good' : ''}`;
  el.textContent = text;
  $('messages').prepend(el);
  play(el, [{ opacity: 0, transform: 'translateY(-1.5vh)' }, { opacity: 1, transform: 'none' }], { duration: 240 });
  setTimeout(() => play(el, [{ opacity: 1 }, { opacity: 0 }], { duration: 200 }).then(() => el.remove()), 4600);
}

// ---------------------------------------------------------------- a home on the market
function listing(home) {
  view = { name: 'listing', home };
  show(`<section class="panel listing"><div class="top"><div><h2>${safe(home.label)}</h2><span class="muted">${safe(home.name)}, ${safe(home.zone)}</span></div>${cross()}</div>
    <div class="plan"><img src="${plan(home.interior)}" alt=""></div>
    ${facts([[tr('home.size'), `${home.area} m², ${layout(home.layout)}`], [tr('home.garage'), home.garages ? tr('home.cars', home.garages) : tr('home.no_garage')], [tr('home.tax'), money(home.tax)], home.lease && home.sale && [tr('home.weekly_rent'), money(home.rent)]])}
    <div class="price"><span>${home.sale ? tr('home.for_sale') : tr('home.weekly_rent')}</span><b>${money(home.sale ? home.price : home.rent)}</b></div>
    ${home.sale ? `<button type="button" class="btn wide" data-ask="buy">${tr('home.buy')}</button>` : `<button type="button" class="btn wide" data-ask="rent">${tr('home.rent')}</button>`}
    <div class="pair">${[home.sale && home.lease && `<button type="button" class="btn dim" data-ask="rent">${tr('home.rent')}</button>`, home.visit && `<button type="button" class="btn dim" data-run="visit">${tr('home.visit')}</button>`].filter(Boolean).join('')}</div>
    <p class="muted" style="margin-top:1.4vh">${tr('home.comes_empty')}</p></section>`);
}

// Papers: the deed and the lease. Signed with a pen, then stamped
const PEN = 'M4 40C14 8 26 2 28 14S14 52 22 50 40 20 46 22 40 44 48 44 62 22 66 26 60 46 70 42 80 8 88 8 78 50 88 46 104 24 110 28 104 46 114 42 126 26 134 30 150 40 176 24';
function paper(data) {
  const buy = data.kind === 'buy';
  view = { name: 'paper', data };
  show(`<section class="panel paper"><h2>${buy ? tr('paper.deed') : tr('paper.lease')}</h2><p class="sub">${tr('paper.city')}</p>
    <p>${buy ? tr('paper.deed_text', safe(data.label)) : tr('paper.lease_text', safe(data.label))}</p>
    ${facts([[tr('home.address'), safe(data.label)], [tr('home.interior'), `${safe(data.name)}, ${data.area} m²`], buy ? [tr('paper.price'), money(data.price)] : [tr('home.weekly_rent'), money(data.price)], !buy && [tr('paper.deposit'), money(data.price)], data.agent && [tr('paper.agent'), safe(data.agent)]])}
    <div class="sign"><div><svg viewBox="0 0 180 60"><path d="${PEN}"/></svg>${buy ? tr('paper.buyer') : tr('paper.tenant')}</div><div>${data.agent ? safe(data.agent) : tr('paper.office')}</div></div>
    <span class="stamp">${tr('paper.stamp')}</span>
    <div class="pair" id="paper-go"><button type="button" class="btn dim" data-close>${tr('ui.cancel')}</button><button type="button" class="btn" data-sign>${tr('paper.sign', money(data.price))}</button></div></section>`, true);
}
async function sign(button) {
  const { data } = view;
  button.disabled = true;
  const result = data.agent ? await run('answer') : await run(data.kind, { id: data.id });
  if (view?.name !== 'paper') return;
  if (!result.ok) { button.disabled = false; if (data.agent) shut(); return; }
  box.querySelector('.paper').classList.add('signed');
  $('paper-go').innerHTML = `<button type="button" class="btn" data-close style="grid-column: 1 / -1">${tr('ui.done')}</button>`;
}

// ---------------------------------------------------------------- the market, for everyone
function market(homes) {
  view = { name: 'market', homes, filter: 'all' };
  drawMarket();
}
function drawMarket() {
  const { homes, filter } = view;
  const list = homes.filter((h) => filter === 'all' || (filter === 'sale' ? h.sale : h.lease));
  show(`<section class="panel home" style="width: 104vh"><div class="page"><div class="top"><h2>${tr('market.title')}</h2>${cross()}</div>
    <div class="tools-row"><div class="chips">${['all', 'sale', 'lease'].map((f) => `<button type="button" class="chip${f === filter ? ' on' : ''}" data-filter="${f}">${tr(`market.${f}`)}</button>`).join('')}</div></div>
    <div class="scroll"><div class="rows">${list.map((h) => `<div class="row"><img src="${plan(h.interior)}" alt=""><div class="grow"><b>${safe(h.label)}</b><span class="muted">${h.area} m², ${layout(h.layout)}, ${safe(h.zone)}</span></div><span class="sum">${h.auction ? `${tr('auction.title')} ${money(h.auction.bid)}` : h.sale ? money(h.price) : ''}${h.sale && h.lease ? ' / ' : ''}${h.lease ? tr('home.a_week', money(h.rent)) : ''}</span><button type="button" class="btn dim" data-way="${h.id}">${tr('home.show_way')}</button></div>`).join('') || `<p class="empty">${tr('market.empty')}</p>`}</div></div></div></section>`);
}

// ---------------------------------------------------------------- the agent's list
function agent(data) {
  view = { name: 'agent', ...data, filter: 'all' };
  drawAgent();
}
function drawAgent() {
  const { homes, filter, grade } = view;
  const kinds = { all: () => true, draft: (h) => h.status === 'draft', open: (h) => h.status === 'live' && !h.taken, taken: (h) => h.taken };
  const list = homes.filter(kinds[filter]);
  const can = (h) => !h.taken && (grade >= view.publish || (h.mine && h.status === 'draft'));
  show(`<section class="panel home" style="width: 118vh"><div class="page"><div class="top"><div><h2>${tr('agent.title')}</h2><span class="muted">${tr('agent.sub', homes.length)}</span></div>${cross()}</div>
    <div class="tools-row"><div class="chips">${Object.keys(kinds).map((f) => `<button type="button" class="chip${f === filter ? ' on' : ''}" data-filter="${f}">${tr(`agent.${f}`)} ${homes.filter(kinds[f]).length}</button>`).join('')}</div>${grade >= view.build ? `<button type="button" class="btn" data-run="build">${tr('agent.new')}</button>` : ''}</div>
    <div class="scroll"><div class="rows">${list.map((h) => `<div class="row"><img src="${plan(h.interior)}" alt=""><div class="grow"><b>${safe(h.label)}</b><span class="muted">${safe(h.name)}, ${h.status === 'draft' ? tr('agent.draft_one') : h.taken ? tr('agent.taken_one') : tr('agent.open_one')}</span></div><span class="sum">${money(h.price)}</span>
      <button type="button" class="btn dim" data-way="${h.id}">${tr('home.show_way')}</button>${can(h) ? `<button type="button" class="btn dim" data-edit="${h.id}">${tr('agent.edit')}</button>${h.status === 'draft' && grade >= view.publish ? `<button type="button" class="btn" data-publish="${h.id}">${tr('agent.publish')}</button>` : ''}<button type="button" class="btn red" data-delete="${h.id}">${tr('agent.delete')}</button>` : ''}</div>`).join('') || `<p class="empty">${tr('agent.empty')}</p>`}</div></div></div></section>`);
}

// ---------------------------------------------------------------- the resident's home
const GROUPS = ['seating', 'table', 'bed', 'storage', 'kitchen', 'bath', 'electronics', 'light', 'plant', 'rug', 'decor', 'studio', 'gaming', 'wall', 'hood', 'smoke', 'bar', 'garden'];
const ICONS = {
  garden: 'M12 21v-8M12 13c-5 0-7-3-7-7 4 0 7 2 7 7zM12 15c0-4 2-6 6-6 0 4-2 6-6 6zM5 21h14',
  seating: 'M4 12V8a3 3 0 0 1 3-3h10a3 3 0 0 1 3 3v4M3 12a2 2 0 0 1 4 0v3h10v-3a2 2 0 0 1 4 0v6H3zM5 18v2M19 18v2', table: 'M3 8h18M5 8v11M19 8v11M5 12h14', bed: 'M3 18V6M3 14h18v4M21 14v-2a3 3 0 0 0-3-3H9v5M6 11.5h.01', storage: 'M5 3h14v18H5zM12 3v18M9.5 11v2M14.5 11v2', kitchen: 'M4 10h16v10H4zM7 10V5h10v5M8 14h8v4H8z',
  bath: 'M4 12h16v2a5 5 0 0 1-5 5H9a5 5 0 0 1-5-5zM6 12V6a2 2 0 0 1 4 0M8 19v2M16 19v2', electronics: 'M3 5h18v11H3zM9 20h6M12 16v4', light: 'M8 3h8l3 8H5zM12 11v9M8 20h8', plant: 'M12 14V7M12 10C8 10 6 8 6 4c4 0 6 2 6 6zM12 12c0-3 2-5 6-5 0 4-2 5-6 5zM7 14h10l-1 7H8z', rug: 'M4 6h16v12H4zM8 10h8v4H8z', decor: 'M4 4h16v13H4zM8 13l3-4 2 2.5 2-2 2 3.5zM9 21h6',
};
const SIGNS = {
  lock: 'M7 11h10a2 2 0 0 1 2 2v5a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2v-5a2 2 0 0 1 2-2zM8 11V8a4 4 0 0 1 8 0v3', light: 'M9 18h6M10 21h4M12 3a6 6 0 0 0-3.6 10.8c.6.5 1 1.2 1 2.2h5.2c0-1 .4-1.700 1-2.200A6 6 0 0 0 12 3z',
  clean: 'M14 3l-3 9M7 12h9l1 9H6z', sofa: 'M4 12V9a2 2 0 0 1 4 0v3h8V9a2 2 0 0 1 4 0v8H4zM6 17v2M18 17v2', box: 'M4 8l8-4 8 4v9l-8 4-8-4zM4 8l8 4 8-4M12 12v9', key: 'M14 10a4 4 0 1 1-3-3.900M13 9l7 7v3h-3v-2h-2v-2', bill: 'M6 3h12v18l-3-2-3 2-3-2-3 2zM9 8h6M9 12h6', moon: 'M19 14a8 8 0 1 1-9-10 6.500 6.500 0 0 0 9 10z',
};
const sign_ = (name) => `<svg viewBox="0 0 24 24"><path d="${SIGNS[name]}"/></svg>`;
const COLORS = ['#f4b860', '#fff1dc', '#dfeaff', '#ff5f8f', '#8b7bff', '#3fb6ff', '#35c48d', '#ff4d3d'];
const picture = (item) => (item.image ? `<img src="${item.image}" alt="" loading="lazy" decoding="async">` : `<svg viewBox="0 0 24 24"><path d="${ICONS[item.group] || ICONS.decor}"/></svg>`);
const date = (seconds) => new Date(seconds * 1000).toLocaleDateString(tr('language'));
const time = (seconds) => new Date(seconds * 1000).toLocaleTimeString(tr('language'), { hour: '2-digit', minute: '2-digit' });
let last = { tab: null, group: 'all', page: 60, search: '', part: 'store' };

function home({ home: data, store, sets }) {
  const same = last.id === data.id;
  if (!same) last = { id: data.id, tab: null, group: 'all', page: 60, search: '', part: 'store' };
  view = { name: 'home', data, sets: sets || [], store: store || view?.store, tab: last.tab || 'main', room: last.room || 0, pick: last.pick };
  view.byModel = Object.fromEntries(view.store.map((i) => [i.model, i]));
  // Colours of the same piece share one card
  const kinds = new Map();
  view.store.filter((i) => !i.off).forEach((i) => { const id = i.source === 'own' && i.color ? i.kind : i.model; if (kinds.has(id)) kinds.get(id).colors.push(i); else kinds.set(id, { ...i, id, colors: [i] }); });
  view.cards = [...kinds.values()];
  drawHome(same);
}
const unpaid = (d) => d.bills.filter((b) => !b.paid).reduce((sum, b) => sum + b.amount, 0);
const lives = (d) => d.role === 'owner' || d.role === 'tenant';
const resident = (d) => d.role !== 'landlord';
const express = (price, d) => Math.min(d.limits.most, Math.floor(price * d.limits.part + 0.5));

// Rooms of the same kind get a number
function roomNames(d) {
  const total = {}; const seen = {};
  d.rooms.forEach((k) => { total[k] = (total[k] || 0) + 1; });
  return d.rooms.map((k) => { seen[k] = (seen[k] || 0) + 1; return total[k] > 1 ? `${tr(`room.${k}`)} ${seen[k]}` : tr(`room.${k}`); });
}

// The home from above. The rooms are as bright and as colourful as they really are
function cutaway(d, marks) {
  const map = window.PLANS?.[d.interior];
  const lights = d.live.lights;
  const dark = d.missed >= d.limits.unpaid.power;
  const shapes = map ? map.rooms.map((r, i) => {
    const light = lights[i]; const on = resident(d) && light?.on && !dark;
    const points = r.p.map((p) => p.join()).join(' ');
    return `<polygon points="${points}" class="shade" style="opacity:${on ? (0.5 * (1 - light.level / 100)).toFixed(2) : resident(d) ? 0.8 : 0}"/><polygon points="${points}" class="tint" style="fill:${on ? light.color : 'transparent'};opacity:${on && light.color !== '#f4b860' && light.color !== '#fff1dc' ? 0.38 : 0}"/>`;
  }).join('') : '';
  return `<div class="cut"><img src="${plan(d.interior)}" alt=""><svg viewBox="0 0 100 100" preserveAspectRatio="none">${shapes}</svg>${map ? marks(map) : ''}</div>`;
}
const spot = ([x, y], text, { on, color, picked, room } = {}) => `<${room === undefined ? 'span' : `button type="button" data-room="${room}"`} class="mark${on ? ' on' : ''}${picked ? ' picked' : ''}" style="left:${x}%;top:${y}%;${color ? `--c:${color}` : ''}"><i></i>${text}</${room === undefined ? 'span' : 'button'}>`;
const roomMarks = (d, pick) => (map) => { const names = roomNames(d); return map.rooms.map((r, i) => spot(r.c, names[i], { on: d.live.lights[i]?.on, color: d.live.lights[i]?.color, picked: pick === i, room: i })).join(''); };
const tile = (icon, title, text, attributes, tone = '') => `<button type="button" class="tile ${tone}" ${attributes}>${sign_(icon)}<span><b>${title}</b>${text}</span></button>`;
const line_ = (name, value, tone = '') => `<div><dt>${name}</dt><dd class="${tone}">${value}</dd></div>`;
const toggle = (on, attributes, label) => `<button type="button" class="switch solo${on ? ' on' : ''}" ${attributes} aria-label="${label}"><i></i></button>`;

function drawHome(keep) {
  const { data: d, tab } = view;
  const scrolls = keep ? [...box.querySelectorAll('.scroll')].map((el) => el.scrollTop) : [];
  last.tab = tab; last.room = view.room; last.pick = view.pick;
  const debt = unpaid(d);
  const tabs = [['main', tr('tab.main')], d.furnish && ['items', tr('tab.items')], d.furnish && !d.fixed && ['finish', tr('tab.finish')], resident(d) && !d.fixed && ['light', tr('tab.light')], resident(d) && ['life', tr('tab.life')], lives(d) && ['safe', tr('tab.safe')], d.role !== 'key' && ['bills', d.starter ? tr('tab.bills') : tr('tab.papers'), debt]].filter(Boolean);
  if (!tabs.some(([id]) => id === tab)) { view.tab = 'main'; drawHome(); return; }
  show(`<section class="whole"><header><div><h1>${safe(d.label)}</h1><span>${SUB[tab](d)}</span></div><nav>${tabs.map(([id, name, mark]) => `<button type="button" class="${id === tab ? 'on' : ''}" data-tab="${id}">${name}${mark ? '<i></i>' : ''}</button>`).join('')}</nav>${cross()}</header>${PAGES[tab](d)}</section>`);
  box.querySelectorAll('.scroll').forEach((el, i) => { if (scrolls[i]) el.scrollTop = scrolls[i]; });
}

const SUB = {
  main: (d) => `${safe(d.name)}, ${layout(d.layout)}, ${d.area} m²`,
  items: (d) => tr('store.count', d.count, d.limit),
  finish: () => tr('finish.sub'),
  light: () => tr('light.sub'),
  safe: () => tr('safe.sub'),
  bills: () => tr('bill.when'),
};

const PAGES = {
  main: (d) => {
    const debt = unpaid(d);
    const on = d.live.lights.filter((l) => l.on).length;
    const inside = [...d.people.map(safe), d.guests && tr('main.guests', d.guests)].filter(Boolean).join(', ') || tr('main.nobody');
    const week = (resident(d) ? d.use.power + d.use.water + d.use.internet : 0);
    return `${cutaway(d, roomMarks(d))}<aside>
      ${d.missed ? `<p class="warn">${d.sealed ? tr('bill.warn_sealed') : d.missed >= d.limits.unpaid.power ? tr('bill.warn_power') : tr('bill.warn', d.missed)}</p>` : ''}
      <div class="panel_"><h3>${tr('main.now')}</h3><dl class="facts">${resident(d) ? line_(tr('main.inside'), inside) : ''}${d.rang ? line_(tr('main.rang'), `${time(d.rang.at)}${d.rang.missed ? `, ${tr('main.missed')}` : ''}`) : ''}${line_(tr('main.parcel'), d.parcels.there ? tr('main.parcel_there', d.parcels.there) : d.parcels.waiting ? tr('main.parcel_way', time(d.parcels.next)) : tr('main.parcel_none'), d.parcels.there ? 'good' : '')}${d.garages ? line_(tr('home.garage'), tr('home.cars', d.garages)) : ''}</dl></div>
      ${resident(d) ? `<div class="panel_"><h3>${tr('main.clean')}</h3><div class="gauge"><i style="width:${d.live.clean}%;background:${d.live.clean > 60 ? 'var(--g)' : d.live.clean > 30 ? 'var(--y)' : 'var(--b)'}"></i></div><p>${d.live.bag ? tr('main.bag_full') : d.live.clean < 90 ? tr('main.litter') : tr('main.is_clean')}</p></div>` : ''}
      ${d.role === 'key' ? `<div class="panel_"><h3>${tr('role.key')}</h3><p>${tr('main.key_text')}</p><button type="button" class="btn red wide" data-call="keyTake" data-args='${safe(JSON.stringify([d.me]))}'>${tr('key.give_back')}</button></div>`
        : `<div class="panel_"><h3>${tr('bill.next')}</h3><dl class="facts">${d.role === 'tenant' ? line_(tr('bill.rent'), money(d.weekly)) : ''}${d.tax ? line_(tr('bill.tax'), money(d.tax)) : ''}${week ? line_(tr('main.usage'), money(week)) : ''}${debt ? line_(tr('main.debt'), money(debt), 'bad') : ''}</dl>${debt ? `<button type="button" class="btn wide" data-call="pay">${tr('bill.pay')}</button>` : ''}</div>`}
    </aside><footer>${resident(d) ? [
      d.broken ? (lives(d) ? tile('lock', tr('door.is_broken_short'), tr('door.repair', d.limits.repair), 'data-call="repair"', 'bad_') : '') : tile('lock', d.locked ? tr('main.locked') : tr('main.unlocked'), d.locked ? tr('main.press_open') : tr('main.press_lock'), 'data-call="lock"', d.locked ? 'good_' : 'warn_'),
      d.fixed ? '' : tile('light', on ? tr('main.lights', on) : tr('main.lights_off'), on ? tr('main.all_off') : tr('main.all_on'), `data-light='${JSON.stringify(['all', { on: !on }])}'`, on ? 'lamp_' : ''),
      d.waiting.length && d.furnish ? tile('box', tr('escrow.title'), tr('escrow.bring'), 'data-call="collect"', 'warn_') : '',
      d.furnish ? tile('sofa', d.inside ? tr('main.furnish') : tr('main.see_items'), tr('store.count', d.count, d.limit), 'data-tab="items"') : '',
      lives(d) ? tile('key', tr('tab.keys'), tr('key.count', d.keys.length, d.limits.keys), 'data-tab="safe"') : '',
    ].join('') : ''}</footer>`;
  },

  items: (d) => {
    const part = last.part;
    if (part === 'sets') return SETS(d);
    const owned = d.items.map((i) => ({ ...(view.byModel[i.model] || { label: i.model, group: 'decor' }), own: i }));
    const words = last.search.toLocaleLowerCase(tr('language'));
    const groups = GROUPS.filter((g) => view.store.some((i) => i.group === g));
    const list = (part === 'store' ? view.cards : owned).filter((i) => (part === 'own' || last.group === 'all' || i.group === last.group) && (!words || i.label.toLocaleLowerCase(tr('language')).includes(words)));
    const some = list.slice(0, last.page);
    const key = (i) => (part === 'store' ? i.id : i.own.id);
    const card = list.find((i) => key(i) === view.pick) || list[0];
    const model = part === 'store' && card ? card.colors.find((c) => c.model === view.color) || card.colors[0] : card;
    return `<div class="shop"><div class="tools-row"><div class="chips"><button type="button" class="chip${part === 'store' ? ' on' : ''}" data-part="store">${tr('tab.store')}</button><button type="button" class="chip" data-part="sets">${tr('tab.sets')}</button><button type="button" class="chip${part === 'own' ? ' on' : ''}" data-part="own">${tr('items.yours', d.count)}</button></div><input type="text" id="search" placeholder="${tr('store.search')}" value="${safe(last.search)}">${part === 'store' ? `<button type="button" class="btn dim" data-run="undo">${tr('store.undo')}</button>` : ''}</div>
      ${part === 'store' ? `<div class="chips groups">${['all', ...groups].map((g) => `<button type="button" class="chip${g === last.group ? ' on' : ''}" data-group="${g}">${tr(`group.${g}`)}</button>`).join('')}</div>` : ''}
      <div class="scroll"><div class="grid">${some.map((i) => `<button type="button" class="card${card && key(i) === key(card) ? ' on' : ''}" data-pick="${key(i)}"><span class="pic">${picture(i)}</span><span>${safe(i.label)}</span>${part === 'store' ? `<b>${money(i.price)}</b>${i.colors.length > 1 ? `<em>${i.colors.map((c) => `<i style="background:${c.color}"></i>`).join('')}</em>` : ''}` : `<small class="${i.own.placed ? 'good' : 'muted'}">${i.own.yard ? tr('items.yard') : i.own.placed ? tr('items.placed') : tr('items.stored')}</small>`}</button>`).join('')}</div>${list.length > some.length ? `<button type="button" class="btn dim wide" style="margin-top:1.2vh" data-more>${tr('store.more', list.length - some.length)}</button>` : ''}${list.length ? '' : `<p class="empty">${part === 'store' ? tr('store.nothing') : tr('items.empty')}</p>`}</div></div>
      <aside>${card ? `<div class="panel_ detail"><div class="pic">${picture(model)}</div><div class="price"><h3>${safe(model.label)}</h3>${part === 'store' ? `<b>${money(model.price)}</b>` : ''}</div>
        ${part === 'store' && card.colors.length > 1 ? `<div class="swatches">${card.colors.map((c) => `<button type="button" class="${c === model ? 'on' : ''}" style="--c:${c.color}" data-color="${c.model}" aria-label="${c.color}"></button>`).join('')}</div>` : ''}
        ${model.use ? `<p>${tr(`does.${model.use}`)}</p>` : ''}${model.watt ? `<p>${tr('store.watt', money(model.watt))}</p>` : ''}
        ${part === 'store' ? `${d.inside ? `<button type="button" class="btn wide" data-place="${model.model}">${tr('store.now', money(model.price + express(model.price, d)))}</button><p class="muted small">${tr('store.now_text', money(express(model.price, d)))}</p>` : ''}${d.yard && model.out ? `<button type="button" class="btn wide" data-place="${model.model}" data-yard>${tr('yard.now', money(model.price + express(model.price, d)))}</button>` : ''}<button type="button" class="btn dim wide" data-order="${model.model}">${tr('store.order', money(model.price))}</button><p class="muted small">${tr('store.order_text', Math.round(d.limits.minutes / 60))}</p>`
          : d.yard && (card.own.yard || !card.own.placed && card.out) ? `<button type="button" class="btn wide" data-put="${card.own.id}" data-model="${card.own.model}" data-yard>${card.own.yard ? tr('items.move') : tr('yard.put')}</button>${card.own.yard ? `<button type="button" class="btn dim wide" data-call="store" data-id="${card.own.id}" data-item>${tr('items.store')}</button>` : ''}`
          : d.inside && card.own.yard ? `<p>${tr('yard.go_out')}</p><button type="button" class="btn dim wide" data-call="store" data-id="${card.own.id}" data-item>${tr('items.store')}</button>`
          : d.inside ? `${card.own.placed ? `<button type="button" class="btn wide" data-put="${card.own.id}" data-model="${card.model || card.own.model}">${tr('items.move')}</button><button type="button" class="btn dim wide" data-find="${card.own.id}">${tr('items.show')}</button><button type="button" class="btn dim wide" data-call="store" data-id="${card.own.id}" data-item>${tr('items.store')}</button>` : `<button type="button" class="btn wide" data-put="${card.own.id}" data-model="${card.own.model}">${tr('items.place')}</button>`}${lives(d) ? `<button type="button" class="btn red wide" data-twice="sellItem" data-id="${card.own.id}">${tr('items.sell', money(card.own.paid * (card.own.fresh ? 1 : d.limits.refund)))}</button>` : ''}` : `<p>${tr('items.go_in')}</p>`}</div>` : ''}
        ${d.parcels.there || d.parcels.waiting ? `<div class="panel_"><h3>${tr('delivery.title')}</h3><dl class="facts">${d.parcels.there ? line_(tr('delivery.at_door'), tr('main.parcel_there', d.parcels.there), 'good') : ''}${d.parcels.waiting ? line_(tr('delivery.coming', d.parcels.waiting), time(d.parcels.next)) : ''}</dl></div>` : ''}</aside>`;
  },

  finish: (d) => {
    const { surface, now, choice } = chosen(d);
    const own = choice.name === surface.from; const has = choice.name === now;
    return `<div class="shop"><div class="chips surfaces">${d.surfaces.map((s, i) => `<button type="button" class="chip${s === surface ? ' on' : ''}" data-surface="${i}"><img src="finish/${d.live.finish[s.from] || s.from}.webp" alt="">${tr(`part.${s.part}`)}</button>`).join('')}</div>
      <div class="scroll"><div class="grid">${surface.choices.map((c) => `<button type="button" class="card cover_${c === choice ? ' on' : ''}" data-cover="${c.name}"><span class="pic"><img src="finish/${c.name}.webp" alt="" loading="lazy"></span><span>${tr(`finish.${c.name}`)}</span>${c.name === now ? `<small class="good">${tr('finish.now')}</small>` : c.price ? `<b>${money(c.price)}</b>` : `<small class="muted">${tr('finish.first')}</small>`}</button>`).join('')}</div></div></div>
      <aside><div class="panel_ detail"><div class="cover" style="background-image:url(finish/${choice.name}.webp)"></div><div class="price"><h3>${tr(`finish.${choice.name}`)}</h3><b>${own ? tr('finish.free') : money(choice.price)}</b></div><p>${tr(`part.${surface.part}`)}, ${surface.area} m²</p>
        ${has ? `<p class="good">${tr('finish.now')}</p>` : `<button type="button" class="btn wide" data-call="finish" data-args='${JSON.stringify([surface.from, choice.name])}'>${own ? tr('finish.restore') : tr('finish.buy', money(choice.price))}</button>${d.inside ? `<button type="button" class="btn dim wide" data-try="${choice.name}">${tr('finish.try')}</button><p class="muted small">${tr('finish.try_text')}</p>` : ''}`}</div>
        <div class="panel_"><div class="head"><h3>${tr('layout.title')}</h3><span class="muted">${tr('layout.full', d.layouts.length, d.layoutLimit)}</span></div><p class="small">${tr('layout.text')}</p>${d.layouts.map((l, i) => `<div class="option"><span>${safe(l.name)}<small>${tr('layout.count', l.count)}</small></span><div class="pair_"><button type="button" class="btn dim" data-call="layoutUse" data-args="[${i + 1}]">${tr('layout.use')}</button><button type="button" class="btn red" data-twice="layoutDrop" data-args="[${i + 1}]">${tr('layout.drop')}</button></div></div>`).join('')}<div class="saver"><input type="text" id="layout" maxlength="24" placeholder="${tr('layout.name')}"><button type="button" class="btn" data-layout>${tr('layout.save')}</button></div></div></aside>`;
  },

  light: (d) => {
    const names = roomNames(d);
    const room = Math.min(view.room, d.rooms.length - 1); const light = d.live.lights[room];
    return `${cutaway(d, roomMarks(d, room))}<aside><div class="panel_"><div class="head"><h3>${names[room]}</h3>${toggle(light.on, `data-light='${JSON.stringify([room + 1, { on: !light.on }])}'`, names[room])}</div>
      <div class="ends"><span>${tr('light.level')}</span><b class="n" id="level-now">${tr('light.percent', light.level)}</b></div><input type="range" id="level" min="5" max="100" step="5" value="${light.level}" style="--v:${light.level}%">
      <p style="margin-top:2.2vh">${tr('light.color')}</p><div class="swatches">${COLORS.map((c) => `<button type="button" class="${c === light.color ? 'on' : ''}" style="--c:${c}" data-light='${JSON.stringify([room + 1, { on: true, color: c }])}' aria-label="${c}"></button>`).join('')}</div></div>
      <div class="panel_"><h3>${tr('light.presets')}</h3><div class="pair" style="margin-top:1.4vh">${['day', 'film', 'party', 'sleep'].map((p) => `<button type="button" class="btn dim" data-preset="${p}">${tr(`light.${p}`)}</button>`).join('')}</div></div>
      <div class="panel_"><h3>${tr('light.auto')}</h3><div class="option"><span>${tr('light.evening')}<small>${tr('light.evening_text')}</small></span>${toggle(d.live.evening, 'data-auto="evening"', tr('light.evening'))}</div><div class="option"><span>${tr('light.leave')}<small>${tr('light.leave_text')}</small></span>${toggle(d.live.leave, 'data-auto="leave"', tr('light.leave'))}</div></div></aside>
      <footer>${tile('light', tr('light.all_on'), tr('light.rooms', d.rooms.length), `data-light='["all",{"on":true}]'`, 'lamp_')}${tile('moon', tr('light.all_off'), tr('light.rooms', d.rooms.length), `data-light='["all",{"on":false}]'`)}${tile('box', tr('light.same'), tr('light.same_text', names[room]), `data-light='${JSON.stringify(['all', { on: true, level: light.level, color: light.color }])}'`)}</footer>`;
  },

  safe: (d) => `${cutaway(d, (map) => spot(map.door, d.broken ? tr('door.is_broken_short') : d.locked ? tr('main.locked') : tr('main.unlocked'), { on: true, picked: true, color: d.broken ? '#ff6b66' : d.locked ? '#35c48d' : '#e5bd5a' }))}
    <aside><div class="panel_ fill"><div class="head"><h3>${tr('tab.keys')}</h3><span class="muted">${tr('key.count', d.keys.length, d.limits.keys)}</span></div><div class="scroll">${d.keys.map((k) => `<div class="keyrow"><div class="head"><b>${safe(k.name)}</b><button type="button" class="btn red" data-twice="keyTake" data-args='${safe(JSON.stringify([k.id]))}'>${tr('key.take')}</button></div><div class="rights">${['storage', 'furnish', 'garage'].map((r) => `<button type="button" class="switch${k[r] ? ' on' : ''}" data-call="keySet" data-args='${safe(JSON.stringify([k.id, r, !k[r]]))}'>${tr(`key.${r}`)}<i></i></button>`).join('')}</div></div>`).join('') || `<p class="muted" style="margin:1vh 0">${tr('key.none')}</p>`}</div><button type="button" class="btn wide" data-call="keyGive">${tr('key.give')}</button><p class="muted small">${tr('key.help')}</p></div></aside>
    <footer>${d.broken ? tile('lock', tr('door.is_broken_short'), tr('door.repair', d.limits.repair), 'data-call="repair"', 'bad_') : tile('lock', d.locked ? tr('main.locked') : tr('main.unlocked'), d.locked ? tr('main.press_open') : tr('main.press_lock'), 'data-call="lock"', d.locked ? 'good_' : 'warn_')}</footer>`,

  bills: (d) => {
    const debt = unpaid(d);
    const top = Math.max(1, ...d.use.rows.map((r) => r.amount));
    const week = (resident(d) ? d.use.power + d.use.water + d.use.internet : 0) + d.tax + (d.role === 'tenant' ? d.weekly : 0);
    return `<div class="papers"><div class="col"><div class="panel_"><h3>${tr('bill.next')}</h3><b class="huge n">${money(week)}</b><dl class="facts">${[d.role === 'tenant' && line_(tr('bill.rent'), money(d.weekly)), d.tax && line_(tr('bill.tax'), money(d.tax)), resident(d) && line_(tr('bill.power'), money(d.use.power)), resident(d) && line_(tr('bill.water'), money(d.use.water)), resident(d) && line_(tr('bill.internet'), money(d.use.internet))].filter(Boolean).join('')}</dl></div>
      <div class="panel_ fill">${resident(d) ? `<h3>${tr('bill.what_uses')}</h3><div class="scroll">${d.use.rows.length ? `<div class="meter">${d.use.rows.map((r) => `<div><span>${safe(r.label)}${r.count > 1 ? ` ×${r.count}` : ''}</span><span class="n">${money(r.amount)}</span><i style="--v:${r.amount / top}"></i></div>`).join('')}</div>` : `<p>${tr('bill.no_use')}</p>`}</div>${lives(d) ? `<div class="option"><span>${tr('bill.internet_on')}</span>${toggle(d.internet, `data-call="internet" data-args="[${!d.internet}]"`, tr('bill.internet_on'))}</div>` : ''}` : `<h3>${tr('bill.tenant_pays')}</h3><p>${tr('bill.tenant_text')}</p>`}</div></div>
      <div class="panel_ fill"><h3>${tr('bill.past')}</h3><div class="scroll"><div class="rows">${d.bills.map((b) => `<div class="row"><div class="grow"><b>${tr(`bill.${b.kind}`)}</b><span class="muted">${date(b.at)}</span></div><span class="sum">${money(b.amount)}</span><span class="${b.paid ? 'good' : 'bad'}">${b.paid ? tr('bill.paid') : tr('bill.owed')}</span></div>`).join('') || `<p class="empty">${tr('bill.none')}</p>`}</div></div>${debt ? `<button type="button" class="btn wide" data-call="pay">${tr('bill.pay_sum', money(debt))}</button>` : ''}</div>
      <div class="col">${d.starter ? `<div class="panel_"><h3>${tr('starter.title')}</h3><p>${tr('starter.text')}</p></div>` : DEED(d)}</div></div>`;
  },
};

// The surface that is open, what it wears now and the covering that is looked at
function chosen(d) {
  const surface = d.surfaces[last.surface || 0] || d.surfaces[0];
  const now = d.live.finish[surface.from] || surface.from;
  return { surface, now, choice: surface.choices.find((c) => c.name === last.cover) || surface.choices.find((c) => c.name === now) };
}

// Room sets: everything for a room in one go
const SETS = (d) => `<div class="shop"><div class="tools-row"><div class="chips"><button type="button" class="chip" data-part="store">${tr('tab.store')}</button><button type="button" class="chip on" data-part="sets">${tr('tab.sets')}</button><button type="button" class="chip" data-part="own">${tr('items.yours', d.count)}</button></div></div>
  <div class="scroll"><div class="sets">${view.sets.map((s) => `<article><div class="pieces">${s.images.map((i) => `<img src="${i}" alt="">`).join('')}</div><div class="price"><h3>${tr(`set.${s.name}`)}</h3><b>${money(s.price)}</b></div><p class="muted">${tr('set.pieces', s.images.length)} <s>${money(s.full)}</s></p><button type="button" class="btn wide" data-set="${s.name}" data-price="${s.price}" ${d.inside ? '' : 'disabled'}>${d.inside ? tr('set.place') : tr('set.go_in')}</button></article>`).join('')}</div></div></div>
  <aside><div class="panel_"><h3>${tr('tab.sets')}</h3><p>${tr('set.text')}</p></div><div class="panel_"><h3>${tr('set.move_title')}</h3><p>${tr('set.move_text')}</p></div>${d.yard ? `<div class="panel_"><h3>${tr('yard.title')}</h3><p>${tr('yard.text')}</p></div>` : ''}</aside>`;

const DEED = (d) => {
  if (d.role === 'tenant') return `<div class="panel_"><h3>${tr('tab.lease')}</h3><dl class="facts">${line_(tr('home.weekly_rent'), money(d.weekly))}${line_(tr('paper.deposit'), tr('lease.deposit_back'))}</dl><p>${d.ends ? tr('lease.ends', date(d.ends)) : tr('lease.text', d.limits.notice)}</p>${d.ends ? '' : `<button type="button" class="btn red wide" data-twice="notice">${tr('lease.end')}</button>`}</div>`;
  if (d.tenant) return `<div class="panel_"><h3>${tr('deed.rented')}</h3><dl class="facts">${line_(tr('home.weekly_rent'), money(d.weekly))}${line_(tr('deed.you_get'), money(d.weekly * (1 - d.limits.rent.tax)))}</dl><p>${d.ends ? tr('lease.ends', date(d.ends)) : tr('deed.end_text', d.limits.notice)}</p>${d.ends ? '' : `<button type="button" class="btn red wide" data-twice="notice">${tr('deed.end')}</button>`}</div>`;
  return `<div class="panel_"><h3>${tr('deed.sell')}</h3><p>${tr('deed.sell_text', Math.round(d.limits.dues * 100))}</p>${d.sale ? `<p class="good">${tr('deed.on_sale', money(d.price))}</p><button type="button" class="btn dim wide" data-call="list" data-args='["off"]'>${tr('deed.take_off')}</button>` : `<div class="field"><label for="sale">${tr('paper.price')}</label><input type="number" class="n" id="sale" value="${d.worth}" min="0"></div><button type="button" class="btn wide" data-list="sale">${tr('deed.put_sale')}</button><p class="muted small">${tr('deed.wait', d.limits.cooldown)}</p>`}</div>
    <div class="panel_"><h3>${tr('deed.let')}</h3><p>${tr('deed.let_text', Math.round(d.limits.rent.tax * 100))}</p>${d.lease ? `<p class="good">${tr('deed.on_lease', money(d.rent))}</p><button type="button" class="btn dim wide" data-call="list" data-args='["off"]'>${tr('deed.take_off')}</button>` : `<div class="field"><label for="lease">${tr('home.weekly_rent')}</label><input type="number" class="n" id="lease" value="${Math.round(d.worth * d.limits.rent.rate)}" min="0"></div><button type="button" class="btn wide" data-list="lease">${tr('deed.put_lease')}</button><p class="muted small">${tr('deed.empty_first')}</p>`}</div>`;
};

// Lights answer at once, the server hears about it a moment later
let lightTimer;
function setLight(room, change, later) {
  const d = view.data;
  d.live.lights.forEach((light, i) => { if (room === 'all' || room === i + 1) Object.assign(light, change); });
  clearTimeout(lightTimer);
  lightTimer = setTimeout(() => run('light', { id: d.id, args: [room, change] }), later ? 180 : 0);
}

// ---------------------------------------------------------------- the code of a safe
function code({ kind }) {
  view = { name: 'code', value: '' };
  show(`<section class="panel codebox"><h2>${kind === 'new' ? tr('safe.new') : tr('safe.enter')}</h2><div class="digits"><b></b><b></b><b></b><b></b></div><div class="pad">${[1, 2, 3, 4, 5, 6, 7, 8, 9, '', 0, '⌫'].map((k) => (k === '' ? '<span></span>' : `<button type="button" data-digit="${k}">${k}</button>`)).join('')}</div><button type="button" class="btn dim wide" data-close>${tr('ui.cancel')}</button></section>`);
}
function digit(key) {
  view.value = key === '⌫' ? view.value.slice(0, -1) : (view.value + key).slice(0, 4);
  box.querySelectorAll('.digits b').forEach((el, i) => { el.textContent = view.value[i] ? '•' : ''; });
  if (view.value.length === 4) { const { value } = view; shut(); post('code', { code: value }); }
}

// ---------------------------------------------------------------- building a home
const STEPS = ['area', 'door', 'garage', 'interior', 'price', 'publish'];
const keys = (list) => `<div class="keys">${list.map(([k, text]) => `<span>${k.map((v) => `<kbd>${v}</kbd>`).join('')}${text}</span>`).join('')}</div>`;
const steps = (on) => `<div class="steps">${STEPS.map((s, i) => `<span class="${i < on ? 'ok' : i === on ? 'on' : ''}"><i>${i + 1}</i>${tr(`step.${s}`)}</span>`).join('')}</div>`;
let plot = null;
function builder(data) {
  const el = $('builder');
  if (!data) { el.hidden = true; el.innerHTML = ''; plot = null; return; }
  el.hidden = false;
  const click = tr('ui.click'); const right = tr('ui.right_click');
  if (data.step === 1) {
    el.innerHTML = `${steps(0)}<section class="panel info"><h2>${tr('step.area')}</h2><p>${tr('build.area_help')}</p>${facts([[tr('build.corners'), data.corners], [tr('build.size'), `${number(data.size)} m²`], [tr('build.round'), `${data.round} m`]])}${data.bad ? `<p class="bad">${tr('build.crossed')}</p>` : ''}</section>${keys([[[click], tr('build.put_corner')], [[right], tr('build.undo')], [['W', 'A', 'S', 'D'], tr('build.fly')], [['Enter'], tr('build.next')], [['⌫'], tr('build.quit')]])}`;
  } else if (data.step === 2) {
    el.innerHTML = `${steps(1)}<section class="panel info"><h2>${tr('step.door')}</h2><p>${tr('build.door_help')}</p></section>${keys([[[tr('ui.mouse')], tr('build.move')], [['Q', 'E'], tr('build.turn')], [[click], tr('build.put')], [['⌫'], tr('build.back')]])}`;
  } else if (data.step === 3) {
    el.innerHTML = `${steps(2)}<section class="panel info"><h2>${tr('step.garage')}</h2><p>${tr('build.garage_help')}</p>${facts([[tr('build.places'), `${data.garages} / ${data.most}`]])}</section>${keys([[[click], tr('build.put')], [[right], tr('build.undo')], [['Q', 'E'], tr('build.turn')], [['Tab'], tr('build.other_car')], [['Enter'], tr('build.next')], [['⌫'], tr('build.back')]])}`;
  } else {
    plot = { ...data, ...data.draft, filter: 'all', part: data.draft.interior && data.draft.price ? 'price' : 'interior' };
    drawPlot();
  }
}
function drawPlot() {
  const p = plot; const el = $('builder');
  const chosen = p.interiors.find((i) => i.id === p.interior);
  if (p.part === 'interior') {
    const list = p.interiors.filter((i) => p.filter === 'all' || i.class === p.filter);
    el.innerHTML = `${steps(3)}<section class="panel big"><div><div class="chips">${['all', 'economy', 'standard', 'luxury'].map((f) => `<button type="button" class="chip${f === p.filter ? ' on' : ''}" data-class="${f}">${tr(`class.${f}`)}</button>`).join('')}</div><div class="scroll"><div class="grid">${list.map((i) => `<button type="button" class="card${i.id === p.interior ? ' on' : ''}" data-interior="${i.id}"><span class="pic"><img src="${plan(i.id)}" alt=""></span><span>${safe(i.name)}</span><span class="muted">${i.area} m², ${layout(i.layout)}</span></button>`).join('')}</div></div></div>
      <div>${chosen ? `<div class="plan"><img src="${plan(chosen.id)}" alt=""></div><h2>${safe(chosen.name)}</h2>${facts([[tr('home.size'), `${chosen.area} m²`], [tr('home.rooms'), layout(chosen.layout)], [tr('home.class'), tr(`class.${chosen.class}`)], [tr('home.furniture'), chosen.items], [tr('home.storage'), `${chosen.weight} kg`]])}<div style="margin-top:auto;display:grid;gap:1vh"><button type="button" class="btn dim" data-build="preview">${tr('build.preview')}</button><button type="button" class="btn" data-part="price">${tr('build.use')}</button></div>` : `<p class="empty">${tr('build.choose')}</p>`}<button type="button" class="btn dim" style="margin-top:1vh" data-build="back">${tr('build.back')}</button></div></section>`;
    return;
  }
  const q = p.quote;
  if (!q || q.interior !== p.interior) {
    post('quote', { interior: p.interior }).then((quote) => { if (plot === p) { p.quote = { ...quote, interior: p.interior }; if (!p.price || p.price < quote.price * (1 - p.haggle) - 1 || p.price > quote.price * (1 + p.haggle) + 1) p.price = quote.price; drawPlot(); } });
    return;
  }
  const low = Math.ceil(q.price * (1 - p.haggle) / 100) * 100; const high = Math.floor(q.price * (1 + p.haggle) / 100) * 100;
  el.innerHTML = `${steps(4)}<section class="panel big" style="width:112vh;height:70vh;grid-template-columns:1fr 1fr"><div><h2>${tr('build.price')}</h2>${facts([[`${q.area} m² × ${money(p.meter)}`, money(q.area * p.meter)], [safe(p.zone), `× ${q.zone.toFixed(2)}`], [tr(`class.${q.class}`), ''], [tr('home.garage'), p.draft.garages ? `+ ${money(p.draft.garages * p.garage)}` : tr('home.no_garage')]])}<div class="price"><span>${tr('build.asking')}</span><b id="ask">${money(p.price)}</b></div><input type="range" id="range" min="${low}" max="${high}" step="100" value="${p.price}"><div class="ends n"><span>${money(low)}</span><span>${money(high)}</span></div><p class="muted" style="margin-top:1.4vh">${tr('build.price_help', money(q.price))}</p></div>
    <div><div class="field"><label for="label">${tr('home.address')}</label><input type="text" id="label" maxlength="60" value="${safe(p.label)}"></div><div class="field"><label>${tr('build.how')}</label><div class="pair" style="margin:0"><button type="button" class="chip${p.sale ? ' on' : ''}" data-offer="sale">${tr('build.sale')}</button><button type="button" class="chip${p.lease ? ' on' : ''}" data-offer="lease">${tr('build.lease')}</button></div></div>
    ${facts([[tr('home.weekly_rent'), `<span id="r-rent">${money(p.price * p.rate)}</span>`], [tr('home.tax'), `<span id="r-tax">${money(q.price * p.tax)}</span>`], [tr('build.share'), `<span id="r-share">${money(p.price * p.commission)}</span>`]])}
    <div style="margin-top:auto;display:grid;gap:1vh">${p.publish ? `<button type="button" class="btn" data-build="publish">${p.live ? tr('build.save') : tr('agent.publish')}</button>` : `<p class="muted">${tr('build.needs_senior')}</p>`}${p.live ? '' : `<button type="button" class="btn dim" data-build="save">${tr('build.save_draft')}</button>`}<button type="button" class="btn dim" data-part="interior">${tr('build.back')}</button></div></div></section>`;
}
const sendPlot = (action) => post('build', { action, draft: { label: plot.label, interior: plot.interior, price: plot.price, sale: plot.sale, lease: plot.lease } });

// ---------------------------------------------------------------- clicks
let armed = null;       // buttons that need a second click
function twice(button, action) {
  if (armed === button) { armed = null; action(); return; }
  armed = button;
  const text = button.textContent;
  button.textContent = tr('ui.sure');
  setTimeout(() => { if (armed === button) { armed = null; button.textContent = text; } }, 2600);
}

document.addEventListener('click', async (event) => {
  const el = event.target.closest('button');
  if (!el || el.disabled) return;
  const d = el.dataset;
  if ('close' in d) { if (view?.name === 'code') { shut(); post('close'); } else leave(); return; }
  if (el.closest('#builder')) {
    if (d.class) { plot.filter = d.class; drawPlot(); } else if (d.interior) { plot.interior = Number(d.interior); drawPlot(); } else if (d.part) { plot.part = d.part; drawPlot(); } else if (d.offer) { plot[d.offer] = !plot[d.offer]; drawPlot(); } else if (d.build) { el.disabled = true; await sendPlot(d.build); setTimeout(() => { el.disabled = false; }, 900); }
    return;
  }
  if (!view) return;
  if (d.digit) { digit(d.digit); return; }
  if (d.ask) { paper({ ...view.home, kind: d.ask, price: d.ask === 'buy' ? view.home.price : view.home.rent }); return; }
  if ('sign' in d) { sign(el); return; }
  if (d.run === 'visit') { const { id } = view.home; shut(); run('visit', { id }); return; }
  if (d.run === 'build') { shut(); run('build'); return; }
  if (d.run === 'undo') { run('undo'); return; }
  if (d.filter) { view.filter = d.filter; (view.name === 'market' ? drawMarket : drawAgent)(); return; }
  if (d.way) { const found = view.homes.find((h) => h.id === Number(d.way)); run('way', { id: found.id, door: found.door }); return; }
  if (d.edit) { const found = view.homes.find((h) => h.id === Number(d.edit)); shut(); run('edit', { home: found }); return; }
  if (d.publish) { el.disabled = true; run('publish', { id: Number(d.publish) }); return; }
  if (d.delete) { twice(el, () => run('delete', { id: Number(d.delete) })); return; }
  if (d.tab) { view.tab = d.tab; drawHome(); return; }
  if (d.group) { last.group = d.group; last.page = 60; view.pick = null; drawHome(); return; }
  if (d.part) { last.part = d.part; last.page = 60; last.search = ''; view.pick = null; drawHome(); return; }
  if (d.pick) { view.pick = last.part === 'store' ? d.pick : Number(d.pick); view.color = null; drawHome(true); return; }
  if (d.color) { view.color = d.color; drawHome(true); return; }
  if (d.room) { view.room = Number(d.room); view.tab = 'light'; drawHome(); return; }
  if (d.light) { setLight(...JSON.parse(d.light)); drawHome(true); return; }
  if (d.preset) { const result = await run('lightPreset', { id: view.data.id, args: [d.preset] }); if (result.lights && view?.name === 'home') { view.data.live.lights = result.lights; drawHome(true); } return; }
  if (d.surface) { last.surface = Number(d.surface); last.cover = null; drawHome(); return; }
  if (d.cover) { last.cover = d.cover; drawHome(true); return; }
  if (d.try) { const { surface } = chosen(view.data); shut(); run('try', { from: surface.from, to: d.try }); return; }
  if ('layout' in d) { const field = $('layout'); if (!field.value.trim()) { field.focus(); return; } el.disabled = true; run('layoutSave', { id: view.data.id, args: [field.value] }); return; }
  if (d.auto) { const live = view.data.live; live[d.auto] = !live[d.auto]; run('lightAuto', { id: view.data.id, args: [d.auto, live[d.auto]] }); drawHome(true); return; }
  if (d.order) { el.disabled = true; const result = await run('order', { id: view.data.id, model: d.order }); if (result.ok && view?.name === 'home') run('again'); else el.disabled = false; return; }
  if ('more' in d) { last.page += 60; drawHome(true); return; }
  if (d.place) { shut(); run('place', { model: d.place, stay: true, yard: 'yard' in d }); return; }
  if (d.set) { shut(); run('set', { name: d.set, price: Number(d.price) }); return; }
  if (d.put) { const id = Number(d.put); const { model } = d; shut(); run('put', { id, model, yard: 'yard' in d }); return; }
  if (d.find) { shut(); run('find', { id: Number(d.find) }); return; }
  if (d.list) { el.disabled = true; run('list', { id: view.data.id, args: [d.list, Number(box.querySelector(`#${d.list}`).value)] }); return; }
  if (d.twice) { twice(el, () => run(d.twice, { id: d.id ? Number(d.id) : view.data.id, args: d.args ? JSON.parse(d.args) : [] })); return; }
  if (d.call) { el.disabled = true; run(d.call, { id: 'item' in d ? Number(d.id) : view.data.id, args: d.args ? JSON.parse(d.args) : [] }); setTimeout(() => { el.disabled = false; }, 1200); }
});
document.addEventListener('input', (event) => {
  const { id, value } = event.target;
  if (id === 'search') { last.search = value; last.page = 60; drawHome(); const field = $('search'); field.focus(); field.setSelectionRange(value.length, value.length); }
  if (id === 'level' && view?.name === 'home') { const room = Math.min(view.room, view.data.rooms.length - 1); setLight(room + 1, { on: true, level: Number(value) }, true); $('level-now').textContent = tr('light.percent', value); event.target.style.setProperty('--v', `${value}%`); const shade = box.querySelectorAll('.cut .shade')[room]; if (shade) shade.style.opacity = 0.5 * (1 - value / 100); }
  if (id === 'label' && plot) plot.label = value;
  if (id === 'range' && plot) { plot.price = Number(value); $('ask').textContent = money(plot.price); $('r-rent').textContent = money(plot.price * plot.rate); $('r-share').textContent = money(plot.price * plot.commission); }
});

// ---------------------------------------------------------------- furnishing
let placing = false; let beat; let at = { x: 0.5, y: 0.5 };
const px = ([x, y]) => [x * innerWidth, y * innerHeight];
const line = (el, a, b) => { const [x1, y1] = px(a); const [x2, y2] = px(b); Object.entries({ x1, y1, x2, y2 }).forEach(([k, v]) => el.setAttribute(k, v)); };
function place(data) {
  placing = !!data;
  $('placer').hidden = !data;
  clearInterval(beat);
  if (!data) return;
  shut();
  $('p-title').textContent = data.title;
  $('p-image').hidden = !data.image;
  if (data.image) $('p-image').src = data.image;
  $('p-ok').textContent = data.moving ? tr('place.put') : tr('place.buy', money(data.price));
  $('p-again').hidden = data.moving || !!data.single;
  $('bar').querySelector('[value=turning]').hidden = !!data.group || !!data.single;
  down.clear();
  beat = setInterval(() => post('place', { action: 'alive' }), 1500);
}
function gizmo(data) {
  if (!placing) return;
  const origin = px(data.origin);
  const mark = (el, name) => { el.classList.toggle('on', data.hover === name); el.classList.toggle('dim', !!data.held && data.held !== name); };
  ['x', 'y', 'z'].forEach((name) => {
    const group = $(`g-${name}`); const [x, y] = px(data[name]);
    const length = Math.hypot(x - origin[0], y - origin[1]) || 1; const ux = (x - origin[0]) / length; const uy = (y - origin[1]) / length; const head = innerHeight * (data.hover === name ? 0.024 : 0.019);
    line(group.querySelector('line'), data.origin, data[name]);
    group.querySelector('path').setAttribute('d', `M${x + ux * head} ${y + uy * head}L${x - uy * head * 0.45} ${y + ux * head * 0.45}L${x + uy * head * 0.45} ${y - ux * head * 0.45}Z`);
    mark(group, name);
    group.style.display = data.turning ? 'none' : '';
  });
  ['tilt', 'roll'].forEach((name) => { const ring = $(`g-${name}`); ring.style.display = data[name] ? '' : 'none'; if (data[name]) { ring.setAttribute('points', data[name].map((p) => px(p).join()).join(' ')); mark(ring, name); } });
  $('g-ring').setAttribute('points', data.ring.map((p) => px(p).join()).join(' ')); mark($('g-ring'), 'turn'); mark($('g-free'), 'free'); mark($('g-front'), 'turn');
  const front = px(data.front); $('g-front').setAttribute('cx', front[0]); $('g-front').setAttribute('cy', front[1]); $('g-free').setAttribute('cx', origin[0]); $('g-free').setAttribute('cy', origin[1]);
  line($('g-swing'), data.origin, data.front); $('g-swing').style.display = data.held === 'turn' ? '' : 'none';
  $('g-label').hidden = !data.label; $('g-label').textContent = data.label || ''; $('g-label').style.transform = `translate(${at.x * innerWidth + innerHeight * 0.025}px, ${at.y * innerHeight - innerHeight * 0.05}px)`;
  $('placer').style.cursor = data.held ? 'grabbing' : data.hover ? 'grab' : 'default';
  $('p-state').textContent = data.reason || tr('place.fits'); $('p-state').classList.toggle('bad', !!data.reason); $('p-ok').disabled = !!data.reason;
  $('p-straight').hidden = !data.turning;
  ['ground', 'grid', 'magnet', 'axes', 'turning'].forEach((name) => $('bar').querySelector(`[value=${name}]`).classList.toggle('active', !!data[name]));
}
const mouse = (extra = {}) => post('mouse', { ...at, ...extra });
let waiting = false;
addEventListener('mousemove', (e) => {
  at = { x: e.clientX / innerWidth, y: e.clientY / innerHeight };
  if (!placing || waiting) return;
  waiting = true;
  requestAnimationFrame(() => { waiting = false; mouse(); });
});
addEventListener('mousedown', (e) => { if (placing && !e.target.closest('#bar')) mouse(e.button === 2 ? { right: true } : { down: true }); });
addEventListener('mouseup', (e) => { if (placing) mouse(e.button === 2 ? { right: false } : { down: false }); });
addEventListener('wheel', (e) => { if (placing) mouse({ wheel: e.deltaY }); });
addEventListener('contextmenu', (e) => e.preventDefault());
$('bar').addEventListener('click', (e) => { const value = e.target.closest('button')?.value; if (value) post('place', { action: value }); });
const PLACE = { KeyR: 'turning', KeyT: 'straight', KeyF: 'ground', KeyG: 'grid', KeyV: 'magnet', Space: 'look', KeyX: 'axes', KeyC: 'again', KeyQ: 'left', KeyE: 'right', Enter: 'confirm', Escape: 'cancel', Backspace: 'cancel' };
// WASD walks the camera around while a piece is placed
const WALK = { KeyW: [0, 1], KeyS: [0, -1], KeyA: [-1, 0], KeyD: [1, 0] };
const down = new Set();
const walk = () => { let x = 0; let y = 0; down.forEach((k) => { x += WALK[k][0]; y += WALK[k][1]; }); post('place', { action: 'walk', x, y }); };
addEventListener('keyup', (e) => { if (down.delete(e.code) && placing) walk(); });
addEventListener('blur', () => { if (down.size) { down.clear(); if (placing) walk(); } });
addEventListener('keydown', (e) => {
  if (placing && WALK[e.code]) { if (!down.has(e.code)) { down.add(e.code); walk(); } return; }
  if (placing) { if (PLACE[e.code]) { e.preventDefault(); post('place', { action: PLACE[e.code] }); } return; }
  if (view?.name === 'code' && /^\d$/.test(e.key)) digit(e.key);
  else if (view?.name === 'code' && e.key === 'Backspace') digit('⌫');
  else if (e.key === 'Escape') { if (plot && !$('builder').hidden) post('build', { action: 'stop' }); else if (view) leave(); }
});

// ---------------------------------------------------------------- small things on the screen
let clock;
function visit(data) {
  clearInterval(clock);
  $('visit').hidden = !data;
  if (!data) return;
  const end = Date.now() + data.seconds * 1000;
  $('visit').children[0].textContent = data.label;
  $('visit').children[1].textContent = data.preview ? tr('build.previewing') : tr('home.visiting');
  const tick = () => { const left = Math.max(0, Math.round((end - Date.now()) / 1000)); $('visit').children[2].textContent = `${Math.floor(left / 60)}:${String(left % 60).padStart(2, '0')}`; };
  tick();
  clock = setInterval(tick, 500);
}
function hint(data) { $('hint').hidden = !data; if (data) $('hint').innerHTML = `<kbd>${data.key || 'X'}</kbd>${safe(data.text)}`; }

// The game's picture as a texture. FiveM puts it there when it sees this order of wrap modes
let eye;
function openEye() {
  const canvas = document.createElement('canvas'); canvas.width = innerWidth; canvas.height = innerHeight;
  const gl = canvas.getContext('webgl', { antialias: false, depth: false, stencil: false, alpha: false, preserveDrawingBuffer: true });
  const make = (type, code) => { const s = gl.createShader(type); gl.shaderSource(s, code); gl.compileShader(s); return s; };
  const program = gl.createProgram();
  gl.attachShader(program, make(gl.VERTEX_SHADER, 'attribute vec2 p; varying vec2 v; void main() { v = p * .5 + .5; gl_Position = vec4(p, 0., 1.); }'));
  gl.attachShader(program, make(gl.FRAGMENT_SHADER, 'precision mediump float; varying vec2 v; uniform sampler2D t; void main() { gl_FragColor = vec4(texture2D(t, v).rgb, 1.); }'));
  gl.linkProgram(program); gl.useProgram(program);
  gl.bindTexture(gl.TEXTURE_2D, gl.createTexture());
  gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, 1, 1, 0, gl.RGBA, gl.UNSIGNED_BYTE, new Uint8Array([0, 0, 255, 255]));
  gl.texParameterf(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.NEAREST); gl.texParameterf(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.NEAREST); gl.texParameterf(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
  [gl.CLAMP_TO_EDGE, gl.MIRRORED_REPEAT, gl.REPEAT, gl.CLAMP_TO_EDGE].forEach((mode) => gl.texParameterf(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, mode));
  gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1]), gl.STATIC_DRAW);
  gl.enableVertexAttribArray(0); gl.bindAttribLocation(program, 0, 'p'); gl.vertexAttribPointer(gl.getAttribLocation(program, 'p'), 2, gl.FLOAT, false, 0, 0);
  gl.viewport(0, 0, canvas.width, canvas.height);
  return { canvas, look: () => gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4) };
}
// Cuts the furniture out of the plain background, so it stands on the card like our own pieces
function cutOut(source, width, height) {
  const w = source.width; const h = source.height; const pen = source.getContext('2d', { willReadFrequently: true });
  const image = pen.getImageData(0, 0, w, h); const p = image.data;
  const edge = [[], [], []];
  for (let x = 0; x < w; x += 3) for (const y of [0, 1, h - 2, h - 1]) for (let c = 0; c < 3; c += 1) edge[c].push(p[(y * w + x) * 4 + c]);
  const back = edge.map((list) => list.sort((a, b) => a - b)[list.length >> 1]);
  if (Math.max(...back) < 20) return null; // still black, nothing was drawn yet
  const near = (i) => Math.max(Math.abs(p[i * 4] - back[0]), Math.abs(p[i * 4 + 1] - back[1]), Math.abs(p[i * 4 + 2] - back[2]));
  const empty = new Uint8Array(w * h); const stack = [];
  const visit_ = (i) => { if (!empty[i] && near(i) < 10) { empty[i] = 1; stack.push(i); } };
  for (let x = 0; x < w; x += 1) { visit_(x); visit_((h - 1) * w + x); }
  for (let y = 0; y < h; y += 1) { visit_(y * w); visit_(y * w + w - 1); }
  const fill = () => { while (stack.length) { const i = stack.pop(); const x = i % w; if (x) visit_(i - 1); if (x < w - 1) visit_(i + 1); if (i >= w) visit_(i - w); if (i < w * (h - 1)) visit_(i + w); } };
  fill();
  // Holes between legs and arms have exactly the colour of the background
  for (let y = 1; y < h - 1; y += 1) for (let x = 1; x < w - 1; x += 1) { const i = y * w + x; if (!empty[i] && near(i) < 2 && near(i + 1) < 2 && near(i + w) < 2 && near(i - 1) < 2 && near(i - w) < 2) { visit_(i); fill(); } }
  let [left, top, right, bottom] = [w, h, 0, 0];
  for (let y = 0; y < h; y += 1) for (let x = 0; x < w; x += 1) {
    const i = y * w + x;
    if (empty[i]) { p[i * 4 + 3] = 0; continue; }
    let open = 0;
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const a = x + dx; const b = y + dy; if (a < 0 || b < 0 || a >= w || b >= h || empty[b * w + a]) open += 1; }
    p[i * 4 + 3] = 255 - open * 62;
    for (let c = 0; c < 3; c += 1) p[i * 4 + c] = 255 * (p[i * 4 + c] / 255) ** 0.86;
    left = Math.min(left, x); right = Math.max(right, x); top = Math.min(top, y); bottom = Math.max(bottom, y);
  }
  if (right - left < 8 || bottom - top < 8) return null;
  pen.putImageData(image, 0, 0);
  const out = document.createElement('canvas'); out.width = width; out.height = height;
  const brush = out.getContext('2d'); brush.imageSmoothingQuality = 'high';
  const cw = right - left + 1; const ch = bottom - top + 1; const scale = Math.min(width * 0.89 / cw, height * 0.86 / ch);
  brush.drawImage(source, left, top, cw, ch, (width - cw * scale) / 2, (height - ch * scale) / 2, cw * scale, ch * scale);
  return out;
}
function photo() {
  eye = eye || openEye();
  requestAnimationFrame(() => {
    eye.look();
    const big = document.createElement('canvas'); big.width = 960; big.height = 540;
    const pen = big.getContext('2d'); pen.imageSmoothingQuality = 'high';
    const w = Math.min(eye.canvas.width, eye.canvas.height * 16 / 9) * 0.7; const h = w * 9 / 16;
    pen.drawImage(eye.canvas, (eye.canvas.width - w) / 2, (eye.canvas.height - h) / 2, w, h, 0, 0, 960, 540);
    const done = cutOut(big, 480, 270);
    post('photo', { image: done ? done.toDataURL('image/webp', 0.9).split(',')[1] : false });
  });
}

const ACTIONS = { photo, toast, listing, market, agent, home, offer: paper, code, builder, place, gizmo, visit, hint, close: shut, changed() {} };
addEventListener('message', ({ data }) => ACTIONS[data.action]?.(data.data));

