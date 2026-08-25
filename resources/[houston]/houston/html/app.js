/* ═══════════════════════════════════════════════════════════════════
   HOUSTON — panel logic. Vanilla JS, no build step.
   Everything the panel does goes through post() → client lua →
   server callback, where permissions are enforced for real.
   ═══════════════════════════════════════════════════════════════════ */

const $ = (s) => document.querySelector(s);

function post(name, arg) {
  return fetch(`https://houston/${name}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ arg }),
  }).then((r) => r.json()).catch(() => ({ ok: false }));
}

function esc(s) {
  return String(s ?? '').replace(/[&<>"']/g, (c) => ({
    '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;',
  }[c]));
}

function avatarHtml(url, name, cls = '') {
  if (url) return `<img class="${cls}" src="${esc(url)}" onerror="this.outerHTML=avatarFallback('${esc(name)}')">`;
  return avatarFallback(name);
}
function avatarFallback(name) {
  const letter = (name || '?').trim().charAt(0).toUpperCase() || '?';
  return `<div class="sc-noavatar">${esc(letter)}</div>`;
}
window.avatarFallback = avatarFallback;

/* ═══════════════ NOTIFICATIONS ═══════════════ */
function showNotify(d) {
  const el = document.createElement('div');
  el.className = `toast ${esc(d.kind || 'info')}`;
  el.innerHTML = `<div class="t-title">${esc(d.title || 'Houston')}</div><div class="t-msg">${esc(d.message || '')}</div>`;
  $('#notify-stack').appendChild(el);
  setTimeout(() => { el.classList.add('out'); setTimeout(() => el.remove(), 260); }, 4500);
}

/* ═══════════════ SKY CHAT ═══════════════ */
const MAX_MSGS = 8;
function addChatMessage(m) {
  const wrap = $('#skychat-messages');
  const el = document.createElement('div');
  if (m.system) {
    el.className = `sc-msg sys sys-${esc(m.system)}`;
    el.innerHTML = `${m.avatar ? avatarHtml(m.avatar, m.name) : avatarFallback(m.name || '!')}<div class="sc-body"><span class="sc-text">${esc(m.text)}</span></div>`;
  } else {
    el.className = 'sc-msg';
    const staffChip = m.staff ? `<span class="sc-staffchip">🛡️ ${esc(m.staff.role)}</span>` : '';
    el.innerHTML = `${avatarHtml(m.avatar, m.name)}<div class="sc-body">` +
      `<span class="sc-name">${esc(m.name)}</span><span class="sc-id">#${esc(m.pid)}</span>${staffChip}` +
      `<span class="sc-text">${esc(m.text)}</span></div>`;
  }
  wrap.appendChild(el);
  while (wrap.children.length > MAX_MSGS) wrap.firstChild.remove();
  setTimeout(() => { el.classList.add('fade'); setTimeout(() => el.remove(), 850); }, 12000);
}

function focusChat() {
  $('#skychat-inputwrap').classList.remove('hidden');
  const inp = $('#skychat-input');
  inp.value = '';
  setTimeout(() => inp.focus(), 30);
}
function closeChat() {
  $('#skychat-inputwrap').classList.add('hidden');
  post('chatClose');
}
$('#skychat-input').addEventListener('keydown', (e) => {
  e.stopPropagation();
  if (e.key === 'Enter') {
    const text = $('#skychat-input').value.trim();
    if (text) fetch('https://houston/chatSend', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ text }) });
    closeChat();
  } else if (e.key === 'Escape') {
    closeChat();
  }
});

/* ═══════════════ ADMIN PANEL ═══════════════ */
const S = {
  open: false,
  self: null,
  view: 'players',
  players: [],
  detail: null,
  detailTab: 'inventory',
  staff: [],
  editingStaff: null, // { pid, name, team, role, level, perms:Set }
};

const NAV = [
  { key: 'players', ico: '👥', label: 'Players' },
  { key: 'search',  ico: '🔍', label: 'Search' },
  { key: 'tools',   ico: '🧰', label: 'Tools' },
  { key: 'staff',   ico: '🛡️', label: 'Staff', ownerOnly: true },
  { key: 'bans',    ico: '⛔', label: 'Bans' },
  { key: 'logs',    ico: '📜', label: 'Logs' },
];

function openAdmin(self) {
  S.open = true;
  S.self = self;
  S.view = 'players';
  $('#admin').classList.remove('hidden');
  $('#me-name').textContent = self.name;
  $('#me-sub').textContent = `#${self.cityId} · ${self.team} ${self.role} · Admin ${self.level}`;
  const av = $('#me-avatar');
  if (self.avatar) { av.src = self.avatar; av.style.display = ''; } else { av.style.display = 'none'; }
  renderNav();
  go('players');
}
function closeAdmin(fromLua) {
  S.open = false;
  $('#admin').classList.add('hidden');
  closeModal();
  if (!fromLua) post('close');
}
$('#admin-close').addEventListener('click', () => closeAdmin(false));

function renderNav() {
  $('#admin-nav').innerHTML = NAV
    .filter((n) => !n.ownerOnly || (S.self && S.self.can.staffmgmt))
    .map((n) => `<button class="nav-btn ${S.view === n.key ? 'active' : ''}" data-view="${n.key}">` +
      `<span class="ico">${n.ico}</span>${n.label}</button>`).join('');
  document.querySelectorAll('.nav-btn').forEach((b) =>
    b.addEventListener('click', () => go(b.dataset.view)));
}

function go(view) {
  S.view = view;
  renderNav();
  const main = $('#admin-main');
  main.innerHTML = '<div class="empty">Loading…</div>';
  if (view === 'players') renderPlayers();
  else if (view === 'search') renderSearch();
  else if (view === 'tools') renderTools();
  else if (view === 'staff') renderStaffPage();
  else if (view === 'bans') renderBans();
  else if (view === 'logs') renderLogs();
}

/* ── PLAYERS ── */
async function renderPlayers() {
  const res = await post('players');
  S.players = res.data || [];
  const main = $('#admin-main');
  const cards = S.players.map((p) => `
    <div class="pcard" data-pid="${p.pid}">
      ${avatarHtml(p.avatar, p.name)}
      <div class="pc-info">
        <div class="pc-name">${esc(p.name)} ${p.muted ? '🔇' : ''}</div>
        <div class="pc-sub">#${p.pid}${p.charName ? ' · ' + esc(p.charName) : ''}</div>
      </div>
      ${p.staff ? `<span class="chip">${esc(p.staff.role)}</span>` : ''}
    </div>`).join('');
  main.innerHTML = `<div class="page-title">Online Players <small>${S.players.length} in the city</small></div>` +
    (cards ? `<div class="grid">${cards}</div>` : '<div class="empty">Nobody is on right now.</div>');
  main.querySelectorAll('.pcard').forEach((c) =>
    c.addEventListener('click', () => openDetail(parseInt(c.dataset.pid))));
}

/* ── SEARCH ── */
function renderSearch() {
  const main = $('#admin-main');
  main.innerHTML = `
    <div class="page-title">Search the City <small>name or city ID — online and offline</small></div>
    <input type="text" id="search-inp" placeholder="Type a name or #id and press Enter…">
    <div id="search-results" style="margin-top:14px"></div>`;
  const inp = $('#search-inp');
  inp.focus();
  inp.addEventListener('keydown', async (e) => {
    if (e.key !== 'Enter') return;
    const q = inp.value.trim();
    if (!q) return;
    $('#search-results').innerHTML = '<div class="empty">Searching…</div>';
    const res = await post('search', q);
    const rows = (res.data || []).map((p) => `
      <div class="row pcard" data-pid="${p.pid}" style="cursor:pointer">
        ${avatarHtml(p.avatar, p.name)}
        <div class="grow">
          <div class="pc-name">${esc(p.name)}</div>
          <div class="pc-sub">#${p.pid}${p.charName ? ' · ' + esc(p.charName) : ''} · ${p.hours}h played</div>
        </div>
        <span class="dot ${p.online ? 'on' : 'off'}"></span>
      </div>`).join('');
    $('#search-results').innerHTML = rows || '<div class="empty">No one found.</div>';
    $('#search-results').querySelectorAll('[data-pid]').forEach((c) =>
      c.addEventListener('click', () => openDetail(parseInt(c.dataset.pid))));
  });
}

/* ── PLAYER DETAIL ── */
async function openDetail(pid) {
  const main = $('#admin-main');
  main.innerHTML = '<div class="empty">Loading player…</div>';
  const res = await post('player', pid);
  if (!res.data) { main.innerHTML = '<div class="empty">Player not found.</div>'; return; }
  S.detail = res.data;
  S.view = 'player';
  S.detailTab = 'inventory';
  renderDetail();
}

function can(k) { return S.self && (S.self.perms.includes(k) || S.self.can[k]); }

function renderDetail() {
  const d = S.detail;
  const main = $('#admin-main');
  const online = d.online;
  const acts = [];
  const A = (label, cls, action, need, enabled = true) => {
    if (need && !can(need)) return;
    acts.push(`<button class="btn ${cls}" data-act="${action}" ${enabled ? '' : 'disabled'}>${label}</button>`);
  };
  A('🎯 Go To', '', 'goto', 'tpto', online);
  A('🧲 Bring', '', 'bring', 'tptome', online);
  A('💚 Revive', 'green', 'revive', 'god', online);
  A(d.muted ? '🔊 Unmute' : '🔇 Mute', 'orange', 'mute', 'mute', online);
  A('🤸 Ney', 'purple', 'ney', 'ney', online);
  A('⚠️ Warn', 'orange', 'warn', null, true);
  A('👢 Kick', 'red', 'kick', 'kick', online);
  A('⛔ Ban', 'red', 'ban', 'ban', true);
  if (can('unban') && d.bans && d.bans.some((b) => b.active)) acts.push(`<button class="btn" data-act="unban">🔵 Unban</button>`);

  main.innerHTML = `
    <button class="btn" id="back-btn" style="margin-bottom:12px">← Back</button>
    <div class="hero">
      ${avatarHtml(d.avatar, d.name)}
      <div style="flex:1">
        <h2>${esc(d.name)} <span class="sc-id" style="font-size:13px;vertical-align:3px">#${d.pid}</span>
          ${d.staff ? `<span class="chip">${esc(d.staff.team)} ${esc(d.staff.role)} · Admin ${d.staff.level}</span>` : ''}
        </h2>
        <div class="stats">
          <div class="stat">Status<b class="${online ? 'green' : ''}">${online ? '🟢 Online' : '⚪ Offline'}</b></div>
          <div class="stat">Hours<b>${d.hours}h ${d.minutes}m</b></div>
          ${d.money ? `<div class="stat">Cash<b class="gold">$${Number(d.money.cash).toLocaleString()}</b></div>
          <div class="stat">Bank<b class="gold">$${Number(d.money.bank).toLocaleString()}</b></div>` : ''}
          ${d.charName ? `<div class="stat">Character<b>${esc(d.charName)}</b></div>` : ''}
          ${d.gang ? `<div class="stat">Gang<b>${esc(d.gang)}</b></div>` : ''}
          ${d.job ? `<div class="stat">Job<b>${esc(d.job)}</b></div>` : ''}
          <div class="stat">Warnings<b class="${(d.warnings || []).length ? 'gold' : ''}">${(d.warnings || []).length}</b></div>
        </div>
      </div>
    </div>
    <div class="actions-row">${acts.join('')}</div>
    <div class="tabs">
      ${['inventory', 'warnings', 'bans', 'history'].map((t) =>
        `<button class="tab ${S.detailTab === t ? 'active' : ''}" data-tab="${t}">${t[0].toUpperCase() + t.slice(1)}</button>`).join('')}
    </div>
    <div id="detail-tab"></div>`;

  $('#back-btn').addEventListener('click', () => go('players'));
  main.querySelectorAll('.tab').forEach((t) =>
    t.addEventListener('click', () => { S.detailTab = t.dataset.tab; renderDetail(); }));
  main.querySelectorAll('[data-act]').forEach((b) =>
    b.addEventListener('click', () => doAction(b.dataset.act)));
  renderDetailTab();
}

function renderDetailTab() {
  const d = S.detail;
  const el = $('#detail-tab');
  const t = S.detailTab;
  if (t === 'inventory') {
    if (!d.online) { el.innerHTML = '<div class="empty">Inventory is only visible while they are online.</div>'; return; }
    const rows = (d.inventory || []).map((it) => `
      <div class="row">
        <div class="grow"><b>${esc(it.label)}</b> <span class="dim">×${it.count}</span></div>
        <span class="dim">slot ${it.slot ?? '-'}</span>
        <button class="mini" data-rm="${esc(it.name)}" data-slot="${it.slot ?? ''}" data-count="${it.count}">Remove</button>
      </div>`).join('');
    el.innerHTML = rows || '<div class="empty">Pockets are empty.</div>';
    el.querySelectorAll('[data-rm]').forEach((b) => b.addEventListener('click', () => {
      modal(`<h3>🎒 Remove ${esc(b.dataset.rm)}</h3>
        <div class="sub">They are holding ${esc(b.dataset.count)}. How many do you want gone?</div>
        <input type="number" id="m-count" value="${esc(b.dataset.count)}" min="1" max="${esc(b.dataset.count)}">
        <div class="btns"><button class="btn" id="m-cancel">Cancel</button>
        <button class="btn red" id="m-go">Remove</button></div>`);
      $('#m-go').addEventListener('click', async () => {
        const count = parseInt($('#m-count').value);
        if (!count || count < 1) return;
        const res = await post('removeItem', { pid: d.pid, name: b.dataset.rm, slot: b.dataset.slot || null, count });
        closeModal();
        if (res.ok) openDetail(d.pid);
      });
    }));
  } else if (t === 'warnings') {
    const rows = (d.warnings || []).map((w) => `
      <div class="row">
        <div class="grow"><b>${esc(w.reason)}</b>
          <div class="dim">by ${esc(w.staff_name || '#' + w.staff_id)} · ${esc(String(w.created_at).replace('T', ' ').slice(0, 16))}</div>
        </div>
        ${w.clip ? `<span class="chip blue" title="${esc(w.clip)}">🎬 clip</span>` : ''}
      </div>`).join('');
    el.innerHTML = `<button class="btn orange" id="add-warn" style="margin-bottom:10px">⚠️ Issue a Warning</button>` +
      (rows || '<div class="empty">Clean record — no warnings.</div>');
    $('#add-warn').addEventListener('click', () => doAction('warn'));
  } else if (t === 'bans') {
    const rows = (d.bans || []).map((b) => `
      <div class="row">
        <div class="grow"><b>${esc(b.reason)}</b>
          <div class="dim">by ${esc(b.staff_name || '?')} · ${esc(String(b.created_at).replace('T', ' ').slice(0, 16))}
          ${b.expires_at ? ' · until ' + esc(String(b.expires_at).replace('T', ' ').slice(0, 16)) : ' · permanent'}</div>
        </div>
        <span class="chip ${b.active ? 'red' : 'green'}">${b.active ? 'ACTIVE' : 'lifted'}</span>
      </div>`).join('');
    el.innerHTML = rows || '<div class="empty">Never banned.</div>';
  } else if (t === 'history') {
    const rows = (d.history || []).map((h) => `
      <div class="row">
        <div class="grow"><b>${esc(h.action)}</b> <span class="dim">by ${esc(h.actor_name || 'system')}</span>
          <div class="dim">${esc(detailsText(h.details))}</div>
        </div>
        <span class="dim">${esc(String(h.created_at).replace('T', ' ').slice(0, 16))}</span>
      </div>`).join('');
    el.innerHTML = rows || '<div class="empty">Nothing on record.</div>';
  }
}

function detailsText(raw) {
  try {
    const o = JSON.parse(raw);
    return o.text || o.reason || Object.entries(o).map(([k, v]) => `${k}: ${v}`).join(' · ');
  } catch { return raw || ''; }
}

/* ── ACTIONS + MODALS ── */
async function doAction(act) {
  const d = S.detail;
  if (act === 'kick') {
    modal(`<h3>👢 Kick ${esc(d.name)} <span class="sc-id">#${d.pid}</span></h3>
      <div class="sub">The reason shows on their screen and floats where they stood — everyone will see it.</div>
      <label class="f">Reason</label><input type="text" id="m-reason" placeholder="What did they do?">
      <div class="btns"><button class="btn" id="m-cancel">Cancel</button>
      <button class="btn red" id="m-go">Kick them</button></div>`);
    $('#m-reason').focus();
    $('#m-go').addEventListener('click', async () => {
      const reason = $('#m-reason').value.trim();
      if (!reason) return;
      await post('action', { action: 'kick', pid: d.pid, reason });
      closeModal(); openDetail(d.pid);
    });
  } else if (act === 'ban') {
    const btns = (S.self.config.banReasons || []).map((r) =>
      `<button class="btn red big" data-reason="${r.key}">${esc(r.label)}${r.days ? ` <small>(${r.days} days)</small>` : ''}</button>`).join('');
    modal(`<h3>⛔ Ban ${esc(d.name)} <span class="sc-id">#${d.pid}</span></h3>
      <div class="sub">Pick why. Everything is permanent except Whitelist Removed (7 days).</div>
      <div class="reason-grid">${btns}</div>
      <div class="btns"><button class="btn" id="m-cancel">Cancel</button></div>`);
    document.querySelectorAll('[data-reason]').forEach((b) => b.addEventListener('click', async () => {
      await post('action', { action: 'ban', pid: d.pid, reason: b.dataset.reason });
      closeModal(); openDetail(d.pid);
    }));
  } else if (act === 'warn') {
    modal(`<h3>⚠️ Warn ${esc(d.name)} <span class="sc-id">#${d.pid}</span></h3>
      <div class="sub">Goes on their permanent record and into the Discord logs.</div>
      <label class="f">Reason</label><input type="text" id="m-reason" placeholder="What happened?">
      <label class="f">Medal clip (optional)</label><input type="text" id="m-clip" placeholder="https://medal.tv/...">
      <div class="btns"><button class="btn" id="m-cancel">Cancel</button>
      <button class="btn orange" id="m-go">Issue warning</button></div>`);
    $('#m-reason').focus();
    $('#m-go').addEventListener('click', async () => {
      const reason = $('#m-reason').value.trim();
      if (!reason) return;
      await post('action', { action: 'warn', pid: d.pid, reason, clip: $('#m-clip').value.trim() });
      closeModal(); openDetail(d.pid);
    });
  } else if (act === 'unban') {
    await post('action', { action: 'unban', pid: d.pid });
    openDetail(d.pid);
  } else {
    await post('action', { action: act, pid: d.pid });
    setTimeout(() => openDetail(d.pid), 400);
  }
}

function modal(html) {
  $('#modal').innerHTML = html;
  $('#modal-backdrop').classList.remove('hidden');
  const c = $('#m-cancel');
  if (c) c.addEventListener('click', closeModal);
}
function closeModal() { $('#modal-backdrop').classList.add('hidden'); }

/* ── TOOLS ── */
function renderTools() {
  const main = $('#admin-main');
  const T = (label, sub, cmd, cls, need) => (need && !can(need)) ? '' :
    `<button class="btn big ${cls || ''}" data-cmd="${cmd}">${label}<small style="font-weight:500;color:var(--ink-dim)">${sub}</small></button>`;
  main.innerHTML = `
    <div class="page-title">Tools <small>your powers, one tap each</small></div>
    <div class="tools-grid">
      ${T('🚀 No Clip', '/nc', 'nc', '', 'noclip')}
      ${T('👁️ Walls', '/wall', 'wall', '', 'walls')}
      ${T('💚 God Self', '/god', 'god', 'green', 'god')}
      ${T('📍 TP to Waypoint', '/tpway', 'tpway', '', 'tpway')}
      ${T('🚗 Delete Vehicle', '/dv', 'dv', 'red', 'deletevehicle')}
      ${T('🪓 Clear Objects', '/dvo — 20ft', 'dvo', 'red', 'deleteobject')}
      ${T('🦘 Super Jump', '/jump', 'jump', 'purple', 'jump')}
      ${T('🆔 My City ID', '/id', 'id', '')}
    </div>
    <div style="height:14px"></div>
    <div class="tools-grid">
      ${can('godarea') ? `<div class="tool-area"><div class="lbl">🌐 God Area<small>revive everyone in range</small></div>
        <input type="number" id="ft-god" value="1000" min="10"><button class="btn green" data-area="godarea" data-inp="ft-god">GO</button></div>` : ''}
      ${can('deletearea') ? `<div class="tool-area"><div class="lbl">🧹 Delete Area<small>clear empty vehicles</small></div>
        <input type="number" id="ft-dv" value="1000" min="10"><button class="btn red" data-area="dvarea" data-inp="ft-dv">GO</button></div>` : ''}
      ${can('mute') ? `<div class="tool-area"><div class="lbl">🔇 Mute Area<small>silence the crowd</small></div>
        <input type="number" id="ft-mute" value="100" min="10"><button class="btn orange" data-area="mutearea" data-inp="ft-mute">GO</button></div>` : ''}
    </div>
    <div class="sub" style="margin-top:16px;color:var(--ink-dim);font-size:11.5px">
      💡 H grabs the nearest player · all distances are in feet · everything you do is logged
    </div>`;
  main.querySelectorAll('[data-cmd]').forEach((b) =>
    b.addEventListener('click', () => runCmd(b.dataset.cmd)));
  main.querySelectorAll('[data-area]').forEach((b) =>
    b.addEventListener('click', () => {
      const ft = parseInt($(`#${b.dataset.inp}`).value) || 0;
      if (ft > 0) runCmd(`${b.dataset.area} ${ft}`);
    }));
}
function runCmd(cmd) {
  fetch('https://houston/runCommand', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ cmd }) });
}

/* ── STAFF (owner only) ── */
async function renderStaffPage() {
  const res = await post('staffList');
  S.staff = res.data || [];
  const main = $('#admin-main');
  const rows = S.staff.map((s) => `
    <div class="row">
      ${avatarHtml(s.avatar, s.name)}
      <div class="grow">
        <div class="pc-name">${esc(s.name)} <span class="sc-id">#${s.pid}</span></div>
        <div class="pc-sub">${esc(s.team)} · ${esc(s.role)} · Admin ${s.level} · ${(s.perms || []).length} perms</div>
      </div>
      <span class="dot ${s.online ? 'on' : 'off'}"></span>
      <button class="mini blue" data-edit="${s.pid}">Edit</button>
      <button class="mini" data-del="${s.pid}">Remove</button>
    </div>`).join('');
  main.innerHTML = `
    <div class="page-title">Staff <small>${S.staff.length} on the team — only you can change this</small></div>
    <div class="row" style="border-color:var(--line-hot)">
      <div class="grow"><b>Add someone to staff</b><div class="dim">type their city ID</div></div>
      <input type="number" id="add-pid" placeholder="#id" style="width:110px">
      <button class="btn green" id="add-staff">Add</button>
    </div>
    <div style="height:8px"></div>
    ${rows || '<div class="empty">Just you so far, boss.</div>'}
    <div id="staff-editor"></div>`;
  $('#add-staff').addEventListener('click', () => {
    const pid = parseInt($('#add-pid').value);
    if (pid) openStaffEditor({ pid, team: 'Tickets', role: 'Member', level: 4, perms: [] });
  });
  main.querySelectorAll('[data-edit]').forEach((b) => b.addEventListener('click', () => {
    const s = S.staff.find((x) => x.pid === parseInt(b.dataset.edit));
    if (s) openStaffEditor(s);
  }));
  main.querySelectorAll('[data-del]').forEach((b) => b.addEventListener('click', () => {
    const pid = parseInt(b.dataset.del);
    const s = S.staff.find((x) => x.pid === pid);
    modal(`<h3>Remove ${esc(s ? s.name : '#' + pid)} from staff?</h3>
      <div class="sub">They keep their city record — they just stop being staff.</div>
      <div class="btns"><button class="btn" id="m-cancel">Cancel</button>
      <button class="btn red" id="m-go">Remove them</button></div>`);
    $('#m-go').addEventListener('click', async () => {
      await post('staffRemove', pid);
      closeModal();
      renderStaffPage();
    });
  }));
}

function openStaffEditor(s) {
  const cfg = S.self.config;
  const perms = new Set(s.perms || []);
  const permBoxes = cfg.perms.map((p) => `
    <div class="perm-box ${perms.has(p.key) ? 'on' : ''}" data-perm="${p.key}">
      <span>${p.icon} ${esc(p.label)}</span><span class="cmd">${esc(p.cmd)}</span>
    </div>`).join('');
  modal(`<h3>🛡️ Staff — ${esc(s.name || '#' + s.pid)} <span class="sc-id">#${s.pid}</span></h3>
    <div class="sub">Levels: 2 = everything + jump/ney/unban & untouchable · 3 = + ban · 4 = base perms only.<br>H-grab comes free with staff. Level 1 is you and only you.</div>
    <label class="f">Team</label><select id="se-team">${cfg.teams.map((t) => `<option ${t === s.team ? 'selected' : ''}>${t}</option>`).join('')}</select>
    <label class="f">Role</label><select id="se-role">${cfg.roles.map((r) => `<option ${r === s.role ? 'selected' : ''}>${r}</option>`).join('')}</select>
    <label class="f">Admin level</label><select id="se-level">
      ${[2, 3, 4].map((l) => `<option value="${l}" ${l === s.level ? 'selected' : ''}>Admin ${l}</option>`).join('')}</select>
    <label class="f">Base permissions</label>
    <div class="perm-grid" style="max-height:200px;overflow-y:auto">${permBoxes}</div>
    <div class="btns"><button class="btn" id="m-cancel">Cancel</button>
    <button class="btn green" id="se-save">Save</button></div>`);
  document.querySelectorAll('.perm-box').forEach((b) => b.addEventListener('click', () => {
    const k = b.dataset.perm;
    if (perms.has(k)) { perms.delete(k); b.classList.remove('on'); }
    else { perms.add(k); b.classList.add('on'); }
  }));
  $('#se-save').addEventListener('click', async () => {
    const res = await post('staffSet', {
      pid: s.pid,
      team: $('#se-team').value,
      role: $('#se-role').value,
      level: parseInt($('#se-level').value),
      perms: [...perms],
    });
    closeModal();
    if (S.view === 'staff') renderStaffPage();
  });
}

/* ── BANS ── */
async function renderBans() {
  const res = await post('bans');
  const bans = res.data || [];
  const main = $('#admin-main');
  const rows = bans.map((b) => `
    <div class="row">
      ${avatarHtml(b.avatar, b.name)}
      <div class="grow">
        <div class="pc-name">${esc(b.name || 'Unknown')} <span class="sc-id">#${b.pid}</span></div>
        <div class="pc-sub">${esc(b.reason)} · by ${esc(b.staff_name || '?')} · ${esc(String(b.created_at).replace('T', ' ').slice(0, 16))}
        ${b.expires_at ? ' · until ' + esc(String(b.expires_at).replace('T', ' ').slice(0, 16)) : ' · permanent'}</div>
      </div>
      ${can('unban') ? `<button class="mini blue" data-unban="${b.pid}">Unban</button>` : ''}
    </div>`).join('');
  main.innerHTML = `<div class="page-title">Active Bans <small>${bans.length}</small></div>` +
    (rows || '<div class="empty">Nobody is banned. A peaceful city.</div>');
  main.querySelectorAll('[data-unban]').forEach((b) => b.addEventListener('click', async () => {
    await post('action', { action: 'unban', pid: parseInt(b.dataset.unban) });
    renderBans();
  }));
}

/* ── LOGS ── */
async function renderLogs() {
  const res = await post('logs');
  const logs = res.data || [];
  const main = $('#admin-main');
  const rows = logs.map((l) => `
    <div class="row">
      <div class="grow"><b>${esc(l.actor_name || 'system')}</b> <span class="dim">${esc(l.action)}</span>
        ${l.target_name ? `→ <b>${esc(l.target_name)}</b> <span class="sc-id">#${l.target_id}</span>` : ''}
        <div class="dim">${esc(detailsText(l.details))}</div>
      </div>
      <span class="dim">${esc(String(l.created_at).replace('T', ' ').slice(0, 16))}</span>
    </div>`).join('');
  main.innerHTML = `<div class="page-title">Recent Activity <small>last ${logs.length} actions — everything is also in Discord</small></div>` +
    (rows || '<div class="empty">Quiet so far.</div>');
}

/* ═══════════════ MESSAGE ROUTER ═══════════════ */
window.addEventListener('message', (e) => {
  const { type, payload } = e.data || {};
  if (type === 'notify') showNotify(payload);
  else if (type === 'chat:message') addChatMessage(payload);
  else if (type === 'chat:focus') focusChat();
  else if (type === 'admin:open') openAdmin(payload);
  else if (type === 'admin:close') closeAdmin(true);
  else if (type === 'admin:self') { if (S.open) openAdmin(payload); }
});

window.addEventListener('keydown', (e) => {
  if (e.key === 'Escape') {
    if (!$('#modal-backdrop').classList.contains('hidden')) { closeModal(); return; }
    if (!$('#skychat-inputwrap').classList.contains('hidden')) { closeChat(); return; }
    if (S.open) closeAdmin(false);
  }
});
