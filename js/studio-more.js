// The studio side of The Developist app, on the web (Dec 22, 2026).
// Same tables and calls as the iPhone app's studio screens: reviews (checkpoints), quoting change requests,
// extra charges, the monthly plan, handoff, calls, the team, chat with requesters, and open hours.

const esc = t => String(t ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const money = n => n == null ? '–' : '$' + Number(n).toLocaleString('en-US');
const day = d => d ? new Date(String(d).length === 10 ? d + 'T12:00:00' : d).toLocaleDateString('en-US', { month: 'short', day: 'numeric' }) : '';
const when = d => new Date(d).toLocaleString('en-US', { weekday: 'short', month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' });
const $ = id => document.getElementById(id);
const today = () => new Date().toLocaleDateString('en-CA');
const HOUSE = '00000000-0000-4000-8000-000000000001';

const CP_KINDS = [['design', 'Design'], ['build', 'Build'], ['testflight', 'Test version'], ['review', 'App Review'], ['launch', 'Launch']];
const CP_STATE = { upcoming: 'Coming up', needs_review: 'Waiting on client', approved: 'Approved', changes: 'Changes asked', done: 'Done' };
const CH_KIND = { feature: 'New feature', screen: 'New screen', tweak: 'Small tweak', plan: 'Plan change', cancel: 'Cancel plan', other: 'Question' };
const SIZES = [['small', 'Small', 500, 2], ['medium', 'Medium', 1000, 5], ['large', 'Large', 2000, 10], ['custom', 'Custom', null, null]];
const CH_STATE = { requested: 'To price', quoted: 'Price sent', approved: 'Approved', declined: 'Declined', done: 'Delivered', withdrawn: 'Withdrawn' };
const PLAN = [['none', 'Not started'], ['active', 'Active'], ['cancel_requested', 'Ending'], ['canceled', 'Ended'], ['paused', 'Paused']];
const HANDOFF = [['paid', 'Final payment cleared'], ['code', 'Code moved to their GitHub'], ['apple', 'App under their Apple account'], ['logins', 'Logins shared in a password manager'], ['video', 'Walkthrough video sent'], ['warranty', '30-day bug warranty started']];
const PLACES = { facetime: 'FaceTime', phone: 'Phone', meet: 'Google Meet', in_person: 'In person' };
const WEEK = [[1, 'Sun'], [2, 'Mon'], [3, 'Tue'], [4, 'Wed'], [5, 'Thu'], [6, 'Fri'], [7, 'Sat']];

const CSS = `
[hidden]{display:none!important}
.sm-row{display:grid;grid-template-columns:1fr auto;gap:10px;padding:12px 0;border-top:1px solid var(--line);align-items:start}
.sm-row:first-of-type{border-top:none}
.sm-row b{font-weight:500}
.sm-sub{font-size:13px;color:var(--mute)}
.sm-tag{display:inline-block;font-size:12px;padding:3px 10px;border-radius:999px;background:#ebe5d9;white-space:nowrap}
.sm-tag.hot{background:var(--ink);color:var(--bg)}
.sm-form{display:grid;gap:10px;margin-top:10px;padding:14px;border:1px solid var(--line);border-radius:14px;background:#fff}
.sm-btns{display:flex;gap:8px;flex-wrap:wrap;align-items:center}
.sm-small{padding:6px 12px!important;font-size:13px!important}
.sm-err{color:#8a2a1a;font-size:13px}
.sm-hours{display:grid;gap:8px}
.sm-hours .d{display:grid;grid-template-columns:70px 1fr 1fr;gap:8px;align-items:center}
.sm-today{display:grid;grid-template-columns:repeat(auto-fit,minmax(130px,1fr));gap:8px;padding:12px}
.sm-today div{background:#fff;border:1px solid var(--line);border-radius:14px;padding:12px 14px}
.sm-today b{display:block;font-family:"Instrument Serif",serif;font-size:30px;font-weight:400}
.sm-today em{display:block;font-style:normal;font-size:12.5px;color:var(--mute)}
.sm-lead{margin-top:14px}
.sm-lead .pm{margin-bottom:8px}
@media(max-width:700px){.sm-row{grid-template-columns:1fr}.sm-hours .d{grid-template-columns:60px 1fr 1fr}}
`;
function style() { if (!$('smStyle')) document.head.insertAdjacentHTML('beforeend', `<style id="smStyle">${CSS}</style>`); }

async function tell(sb, body) {
  try {
    const { data: { session } } = await sb.auth.getSession();
    await fetch('https://bkrhwgffmqufqlpgsssj.supabase.co/functions/v1/developist-request', { method: 'POST', headers: { 'Content-Type': 'application/json', apikey: 'sb_publishable_-LWGYK6tH8J8PkJgu-_YEw_-Fl0L4aG', Authorization: 'Bearer ' + session.access_token }, body: JSON.stringify({ action: 'tell', ...body }) });
  } catch { /* the client still sees it in the portal */ }
}
export const tellClient = (sb, project_id, event, detail = '') => tell(sb, { project_id, event, detail });

// ---------- inside one project ----------
export async function mountStudioProject({ sb, p, reopen }) {
  style();
  const id = p.id;
  const [cp, ch, cg, mt, mb] = await Promise.all([
    sb.from('developist_checkpoints').select('*').eq('project_id', id).order('sort').order('created_at'),
    sb.from('developist_changes').select('*').eq('project_id', id).order('created_at', { ascending: false }),
    sb.from('developist_charges').select('*').eq('project_id', id).order('created_at'),
    sb.from('developist_meetings').select('*').eq('project_id', id).order('starts_at', { ascending: false }),
    sb.from('developist_members').select('*').eq('project_id', id).order('created_at'),
  ]);
  const checkpoints = cp.data || [], changes = ch.data || [], charges = cg.data || [], meetings = mt.data || [], members = mb.data || [];
  const handoff = p.handoff || {};
  const open = changes.filter(c => c.status === 'requested');
  const anchor = [...document.querySelectorAll('#pdetail .card')].find(c => c.querySelector('h3')?.textContent.trim() === 'Checklist');
  const opt = (list, v) => list.map(([k, l]) => `<option value="${k}" ${k === v ? 'selected' : ''}>${l}</option>`).join('');

  const html = `
  <div class="card" id="smCp"><h3>Reviews <em>and milestones</em></h3>
    <p class="meta" style="margin-bottom:6px">Send a step for review and the client gets an email and a note in the app. Nothing moves on until they approve.</p>
    ${checkpoints.map(c => `<div class="sm-row"><div><b>${esc(c.title)}</b><div class="sm-sub">${esc(CP_KINDS.find(k => k[0] === c.kind)?.[1] || c.kind)}${c.due_date ? ' · target ' + day(c.due_date) : ''}${c.decided_at ? ' · decided ' + day(c.decided_at) : ''}</div>
      ${c.client_note ? `<div class="sm-sub" style="color:var(--ink)">Client: ${esc(c.client_note)}</div>` : ''}</div>
      <div class="sm-btns"><span class="sm-tag ${c.status === 'changes' ? 'hot' : ''}">${CP_STATE[c.status] || c.status}</span>
      ${['upcoming', 'changes'].includes(c.status) ? `<button class="btn sm-small" data-cpsend="${c.id}">Send for review</button>` : ''}
      ${c.status === 'approved' ? `<button class="btn ghost sm-small" data-cpdone="${c.id}">Mark done</button>` : ''}
      <button class="btn ghost sm-small" data-cpedit="${c.id}">Edit</button></div></div>`).join('') || '<p class="meta">No milestones yet.</p>'}
    <div class="sm-btns" style="margin-top:10px"><button class="btn ghost" id="cpNew">Add a milestone</button></div>
    <div id="cpForm" class="sm-form" hidden></div>
  </div>

  <div class="card" id="smCh"><h3>Change <em>requests</em>${open.length ? ` <span class="sm-tag hot">${open.length} to price</span>` : ''}</h3>
    ${changes.map(c => `<div class="sm-row"><div><b>${esc(c.title)}</b><div class="sm-sub">${esc(CH_KIND[c.kind] || c.kind)} · ${day(c.created_at)} · ${esc(c.requested_by || '')}${c.plan_name ? ' · wants ' + esc(c.plan_name) : ''}</div>
      ${c.detail ? `<div class="sm-sub" style="white-space:pre-wrap;color:var(--ink)">${esc(c.detail)}</div>` : ''}
      ${c.price != null && c.status !== 'requested' ? `<div class="sm-sub">${c.price === 0 ? 'Covered by tweak time' : money(c.price)}${c.days ? ` · ${c.days} days` : ''}${c.monthly ? ` · plan becomes ${money(c.monthly)}` : ''}</div>` : ''}
      <div id="q-${c.id}" class="sm-form" hidden></div></div>
      <div class="sm-btns"><span class="sm-tag ${c.status === 'requested' ? 'hot' : ''}">${esc(CH_STATE[c.status] || c.status)}</span>
      ${c.status === 'requested' && c.kind !== 'cancel' ? `<button class="btn sm-small" data-quote="${c.id}">Price it</button>` : ''}
      ${c.status === 'approved' && c.kind !== 'cancel' ? `<button class="btn ghost sm-small" data-chdone="${c.id}">Mark delivered</button>` : ''}
      ${['requested', 'quoted'].includes(c.status) ? `<button class="btn ghost sm-small" data-chno="${c.id}">Decline</button>` : ''}</div></div>`).join('') || '<p class="meta">No requests yet.</p>'}
  </div>

  <div class="card" id="smCg"><h3>Extra <em>charges</em></h3>
    <p class="meta" style="margin-bottom:6px">For approved changes, milestones, or anything outside the plan. Paste a Stripe payment link and the client sees a Pay button.</p>
    ${charges.map(c => `<div class="sm-row"><div><b>${esc(c.label)}</b> ${money(c.amount)}<div class="sm-sub">${c.unlocks ? 'Unlocks ' + esc(c.unlocks) + ' · ' : ''}${c.due_date ? 'due ' + day(c.due_date) : 'no due date'}${c.link ? '' : ' · no pay link yet'}</div></div>
      <div class="sm-btns"><label style="display:flex;gap:6px;align-items:center;font-size:14px"><input type="checkbox" data-cgpaid="${c.id}" ${c.paid_at ? 'checked' : ''} style="width:auto">Paid${c.paid_at ? ' ' + day(c.paid_at) : ''}</label>
      ${c.link ? '' : `<button class="btn ghost sm-small" data-cglink="${c.id}">Add link</button>`}</div></div>`).join('') || '<p class="meta">No extra charges.</p>'}
    <div class="sm-btns" style="margin-top:10px"><button class="btn ghost" id="cgNew">Add a charge</button></div>
    <div id="cgForm" class="sm-form" hidden>
      <div class="two"><div><label>What it's for</label><input id="cgL" placeholder="Gift wrapping feature"></div><div><label>Amount ($)</label><input id="cgA" type="number" min="1"></div></div>
      <div class="two"><div><label>Unlocks (optional)</label><input id="cgU" placeholder="gift wrap at checkout"></div><div><label>Due</label><input id="cgD" type="date"></div></div>
      <div><label>Stripe payment link (optional)</label><input id="cgK" placeholder="https://buy.stripe.com/..."></div>
      <div class="sm-btns"><button class="btn" id="cgSave">Add charge</button><span class="sm-err" id="cgErr"></span></div></div>
  </div>

  <div class="card" id="smPlan"><h3>Monthly plan <em>and handoff</em></h3>
    <div class="three"><div><label>Plan status</label><select id="plS">${opt(PLAN, p.plan_status || 'none')}</select></div>
      <div><label>Ends on</label><input id="plE" type="date" value="${esc(p.plan_ends_on || '')}"></div>
      <div><label>Minimum until</label><input id="plM" type="date" value="${esc(p.minimum_until || '')}"></div></div>
    <div class="two row"><div><label>Tweak time (minutes a month)</label><input id="plT" type="number" min="0" value="${esc(p.tweak_minutes ?? '')}" placeholder="30 Web, 60 Shop, 120 Custom"></div><div style="align-self:end"><button class="btn ghost" id="plSave">Save plan</button> <span class="meta" id="plOk"></span></div></div>
    <h3 style="font-size:20px;margin:16px 0 6px">Handoff</h3>
    ${HANDOFF.map(([k, t]) => `<label style="display:flex;gap:8px;align-items:center;margin:6px 0"><input type="checkbox" data-ho="${k}" ${handoff[k] ? 'checked' : ''} style="width:auto">${t}${handoff[k] ? ` <span class="sm-sub">${day(handoff[k])}</span>` : ''}</label>`).join('')}
    ${p.warranty_until ? `<p class="meta">Warranty runs to ${day(p.warranty_until)}.</p>` : '<p class="meta">When every step is ticked, the 30-day warranty starts and the client is told.</p>'}
  </div>

  <div class="card" id="smCalls"><h3>Calls <em>(optional)</em></h3>
    <p class="meta" style="margin-bottom:6px">Client prefers: ${esc({ messages: 'messages only', either: 'either', calls: 'calls' }[p.talk] || 'either')}.</p>
    ${meetings.map(m => `<div class="sm-row"><div><b>${when(m.starts_at)}</b><div class="sm-sub">${m.minutes} min · ${esc(PLACES[m.place] || m.place)}${m.topic ? ' · ' + esc(m.topic) : ''} · ${esc(m.status)}${m.record_ok ? ' · OK to record' : ''}</div>
      <div id="mn-${m.id}" class="sm-form" hidden>
        ${['summary', 'decisions', 'actions', 'notes'].map(k => `<div><label>${{ summary: 'Summary', decisions: 'Decided', actions: 'Next steps', notes: 'Notes' }[k]}</label><textarea data-mk="${k}">${esc(m[k] || '')}</textarea></div>`).join('')}
        <div class="sm-btns"><button class="btn sm-small" data-mnsave="${m.id}">Save notes</button><button class="btn ghost sm-small" data-mnshare="${m.id}">${m.shared_at ? 'Shared ' + day(m.shared_at) : 'Save and share with client'}</button></div></div></div>
      <div class="sm-btns">${m.link ? `<a class="btn ghost sm-small" href="${esc(m.link)}" target="_blank" rel="noopener">Join</a>` : ''}<button class="btn ghost sm-small" data-mnopen="${m.id}">Notes</button>
      ${m.status === 'confirmed' && new Date(m.starts_at) > new Date() ? `<button class="btn ghost sm-small" data-mncancel="${m.id}">Cancel</button>` : ''}</div></div>`).join('') || '<p class="meta">No calls. Messages work for everything.</p>'}
    <div class="sm-btns" style="margin-top:10px"><button class="btn ghost" id="mtNew">Schedule a call</button></div>
    <div id="mtForm" class="sm-form" hidden>
      <div class="three"><div><label>When</label><input id="mtW" type="datetime-local"></div><div><label>Length</label><select id="mtL">${[15, 30, 45, 60].map(n => `<option ${n === 30 ? 'selected' : ''}>${n}</option>`).join('')}</select></div><div><label>How</label><select id="mtP">${opt(Object.entries(PLACES), 'facetime')}</select></div></div>
      <div class="two"><div><label>Topic</label><input id="mtT"></div><div><label>Join link (optional)</label><input id="mtK" placeholder="https://"></div></div>
      <div class="sm-btns"><button class="btn" id="mtSave">Schedule and tell the client</button><span class="sm-err" id="mtErr"></span></div></div>
  </div>

  <div class="card"><h3>Client <em>team</em></h3>
    <div class="sm-row"><div><b>${esc(p.client_name)}</b><div class="sm-sub">${esc(p.client_email)}</div></div><span class="sm-tag">Owner</span></div>
    ${members.map(m => `<div class="sm-row"><div><b>${esc(m.name || m.email)}</b><div class="sm-sub">${esc(m.email)}</div></div><span class="sm-tag">${m.role === 'owner' ? 'Owner' : 'Staff'}</span></div>`).join('')}
    <p class="meta">Clients add and remove their own team in the portal or the app.</p>
  </div>`;
  (anchor || $('pdetail').lastElementChild).insertAdjacentHTML('beforebegin', html);

  // Checkpoints
  const cpForm = c => {
    const f = $('cpForm'); f.hidden = false;
    f.innerHTML = `<div class="two"><div><label>Title</label><input id="cpT" value="${esc(c?.title || '')}" placeholder="Home screen design"></div><div><label>Kind</label><select id="cpK">${opt(CP_KINDS, c?.kind || 'design')}</select></div></div>
      <div><label>What to look at</label><textarea id="cpD">${esc(c?.detail || '')}</textarea></div>
      <div class="two"><div><label>Test build link (optional)</label><input id="cpB" value="${esc(c?.build_link || '')}" placeholder="https://testflight.apple.com/..."></div><div><label>Target date</label><input id="cpDue" type="date" value="${esc(c?.due_date || '')}"></div></div>
      <div><label>Screens to review</label><input id="cpImg" type="file" accept="image/*" multiple> <span class="sm-sub">${(c?.images || []).length} attached</span></div>
      <div class="sm-btns"><button class="btn" id="cpSave">Save</button><button class="btn ghost" id="cpSaveSend">Save and send for review</button>${c ? '<button class="btn ghost" id="cpDel">Delete</button>' : ''}<span class="sm-err" id="cpErr"></span></div>`;
    const save = async send => {
      const title = $('cpT').value.trim(); if (!title) { $('cpErr').textContent = 'Add a title.'; return; }
      const link = $('cpB').value.trim(); if (link && !/^https:\/\//i.test(link)) { $('cpErr').textContent = 'Links start with https://'; return; }
      const images = [...(c?.images || [])];
      for (const file of $('cpImg').files) {
        const path = `${id}/checkpoints/${Date.now()}-${file.name.replace(/[^\w.\-]+/g, '_')}`;
        const { error } = await sb.storage.from('developist').upload(path, file); if (!error) images.push(path);
      }
      const row = { title, kind: $('cpK').value, detail: $('cpD').value.trim() || null, build_link: link || null, due_date: $('cpDue').value || null, images };
      if (send) Object.assign(row, { status: 'needs_review', sent_at: new Date().toISOString() });
      const { error } = c ? await sb.from('developist_checkpoints').update(row).eq('id', c.id)
        : await sb.from('developist_checkpoints').insert({ ...row, project_id: id, status: row.status || 'upcoming', sort: Math.max(-1, ...checkpoints.map(x => x.sort || 0)) + 1 });
      if (error) { $('cpErr').textContent = error.message; return; }
      if (send) tellClient(sb, id, 'review', title);
      reopen();
    };
    $('cpSave').onclick = () => save(false); $('cpSaveSend').onclick = () => save(true);
    if ($('cpDel')) $('cpDel').onclick = async () => { await sb.from('developist_checkpoints').delete().eq('id', c.id); reopen(); };
  };
  $('cpNew').onclick = () => cpForm(null);
  document.querySelectorAll('[data-cpedit]').forEach(b => b.onclick = () => cpForm(checkpoints.find(c => c.id === b.dataset.cpedit)));
  document.querySelectorAll('[data-cpsend]').forEach(b => b.onclick = async () => {
    const c = checkpoints.find(x => x.id === b.dataset.cpsend);
    const { error } = await sb.from('developist_checkpoints').update({ status: 'needs_review', sent_at: new Date().toISOString() }).eq('id', c.id);
    if (!error) { tellClient(sb, id, 'review', c.title); reopen(); }
  });
  document.querySelectorAll('[data-cpdone]').forEach(b => b.onclick = async () => { await sb.from('developist_checkpoints').update({ status: 'done' }).eq('id', b.dataset.cpdone); reopen(); });

  // Quotes
  document.querySelectorAll('[data-quote]').forEach(b => b.onclick = () => {
    const c = changes.find(x => x.id === b.dataset.quote), f = $('q-' + c.id); f.hidden = !f.hidden;
    const tm = p.tweak_minutes || 0;
    f.innerHTML = `<div class="sm-btns" role="group" aria-label="Size">${SIZES.map(([k, l, pr]) => `<button type="button" class="btn ghost sm-small" data-sz="${k}">${l}${pr ? ' ' + money(pr) : ''}</button>`).join('')}</div>
      <div class="three"><div><label>Price ($)</label><input data-f="price" type="number" min="0"></div><div><label>Adds working days</label><input data-f="days" type="number" min="0"></div><div><label>New monthly ($, if it changes)</label><input data-f="monthly" type="number" min="0"></div></div>
      <label style="display:flex;gap:8px;align-items:center"><input type="checkbox" data-f="covered" style="width:auto" ${c.kind === 'tweak' ? 'checked' : ''}>Covered by their monthly tweak time${tm ? ` (${tm} min)` : ''}. No charge.</label>
      <div><label>Note to the client (optional)</label><textarea data-f="note"></textarea></div>
      <div class="sm-btns"><button class="btn sm-small" data-qsend>Send price</button><span class="sm-err" data-qerr></span></div>`;
    let size = 'custom';
    f.querySelectorAll('[data-sz]').forEach(z => z.onclick = () => {
      size = z.dataset.sz; const s = SIZES.find(x => x[0] === size);
      f.querySelectorAll('[data-sz]').forEach(y => y.classList.toggle('ghost', y !== z));
      if (s[2] != null) { f.querySelector('[data-f=price]').value = s[2]; f.querySelector('[data-f=days]').value = s[3]; }
    });
    f.querySelector('[data-qsend]').onclick = async () => {
      const v = k => f.querySelector(`[data-f=${k}]`), covered = v('covered').checked, price = covered ? 0 : Number(v('price').value);
      if (!covered && !(price > 0)) { f.querySelector('[data-qerr]').textContent = 'Add a price, or tick covered.'; return; }
      const patch = { size, price, days: v('days').value ? Number(v('days').value) : null, monthly: v('monthly').value ? Number(v('monthly').value) : null, quoted_at: new Date().toISOString(), status: covered ? 'approved' : 'quoted' };
      if (covered) patch.decided_at = new Date().toISOString();
      const note = v('note').value.trim(); if (note) patch.detail = ((c.detail || '') + '\n\nStudio: ' + note).trim();
      const { error } = await sb.from('developist_changes').update(patch).eq('id', c.id);
      if (error) { f.querySelector('[data-qerr]').textContent = error.message; return; }
      tellClient(sb, id, covered ? 'covered' : 'quote', c.title); reopen();
    };
  });
  document.querySelectorAll('[data-chdone]').forEach(b => b.onclick = async () => { await sb.from('developist_changes').update({ status: 'done' }).eq('id', b.dataset.chdone); reopen(); });
  document.querySelectorAll('[data-chno]').forEach(b => b.onclick = async () => { await sb.from('developist_changes').update({ status: 'declined' }).eq('id', b.dataset.chno); reopen(); });

  // Charges
  $('cgNew').onclick = () => { $('cgForm').hidden = !$('cgForm').hidden; };
  $('cgSave').onclick = async () => {
    const label = $('cgL').value.trim(), amount = Number($('cgA').value), link = $('cgK').value.trim();
    if (!label || !(amount > 0)) { $('cgErr').textContent = 'Add what it is for and an amount.'; return; }
    if (link && !/^https:\/\//i.test(link)) { $('cgErr').textContent = 'The link starts with https://'; return; }
    const { error } = await sb.from('developist_charges').insert({ project_id: id, kind: 'extra', label, amount, unlocks: $('cgU').value.trim() || null, due_date: $('cgD').value || null, link: link || null });
    if (error) { $('cgErr').textContent = error.message; return; }
    if (link) tellClient(sb, id, 'payment', label);
    reopen();
  };
  document.querySelectorAll('[data-cgpaid]').forEach(c => c.onchange = async () => { await sb.from('developist_charges').update({ paid_at: c.checked ? new Date().toISOString() : null }).eq('id', c.dataset.cgpaid); reopen(); });
  document.querySelectorAll('[data-cglink]').forEach(b => b.onclick = () => {
    b.outerHTML = `<input class="sm-small" data-cgk="${b.dataset.cglink}" placeholder="https://buy.stripe.com/..." style="width:220px"><button class="btn sm-small" data-cgks="${b.dataset.cglink}">Save</button>`;
    document.querySelector(`[data-cgks="${b.dataset.cglink}"]`).onclick = async () => {
      const link = document.querySelector(`[data-cgk="${b.dataset.cglink}"]`).value.trim(); if (!/^https:\/\//i.test(link)) return;
      const { error } = await sb.from('developist_charges').update({ link }).eq('id', b.dataset.cglink);
      if (!error) { tellClient(sb, id, 'payment', charges.find(c => c.id === b.dataset.cglink)?.label || ''); reopen(); }
    };
  });

  // Plan + handoff
  $('plSave').onclick = async () => {
    const patch = { plan_status: $('plS').value, plan_ends_on: $('plE').value || null, minimum_until: $('plM').value || null, tweak_minutes: $('plT').value ? Number($('plT').value) : null };
    const { error } = await sb.from('developist_projects').update(patch).eq('id', id);
    $('plOk').textContent = error ? error.message : 'Saved'; if (!error) Object.assign(p, patch);
  };
  document.querySelectorAll('[data-ho]').forEach(c => c.onchange = async () => {
    const h = { ...(p.handoff || {}) }; if (c.checked) h[c.dataset.ho] = today(); else delete h[c.dataset.ho];
    const patch = { handoff: h }, all = HANDOFF.every(([k]) => h[k]);
    if (all && !p.handoff_done_at) { patch.handoff_done_at = new Date().toISOString(); patch.warranty_until = new Date(Date.now() + 30 * 864e5).toLocaleDateString('en-CA'); }
    const { error } = await sb.from('developist_projects').update(patch).eq('id', id);
    if (!error) { Object.assign(p, patch); if (all) tellClient(sb, id, 'handoff'); reopen(); }
  });

  // Calls
  $('mtNew').onclick = () => { $('mtForm').hidden = !$('mtForm').hidden; };
  $('mtSave').onclick = async () => {
    const w = $('mtW').value; if (!w) { $('mtErr').textContent = 'Pick a time.'; return; }
    const link = $('mtK').value.trim(); if (link && !/^https:\/\//i.test(link)) { $('mtErr').textContent = 'The link starts with https://'; return; }
    const starts = new Date(w);
    const { error } = await sb.from('developist_meetings').insert({ project_id: id, client_email: (p.client_email || '').toLowerCase(), client_name: p.client_name, starts_at: starts.toISOString(), minutes: Number($('mtL').value), place: $('mtP').value, topic: $('mtT').value.trim() || null, link: link || null });
    if (error) { $('mtErr').textContent = error.message; return; }
    tellClient(sb, id, 'call', when(starts)); reopen();
  };
  document.querySelectorAll('[data-mnopen]').forEach(b => b.onclick = () => { const f = $('mn-' + b.dataset.mnopen); f.hidden = !f.hidden; });
  const notes = mid => Object.fromEntries([...document.querySelectorAll(`#mn-${mid} [data-mk]`)].map(t => [t.dataset.mk, t.value.trim() || null]));
  document.querySelectorAll('[data-mnsave]').forEach(b => b.onclick = async () => { await sb.from('developist_meetings').update(notes(b.dataset.mnsave)).eq('id', b.dataset.mnsave); reopen(); });
  document.querySelectorAll('[data-mnshare]').forEach(b => b.onclick = async () => { await sb.from('developist_meetings').update({ ...notes(b.dataset.mnshare), shared_at: new Date().toISOString(), status: 'done' }).eq('id', b.dataset.mnshare); reopen(); });
  document.querySelectorAll('[data-mncancel]').forEach(b => b.onclick = async () => { await sb.rpc('developist_cancel_call', { m: b.dataset.mncancel }); reopen(); });
}

// ---------- chat with someone who sent a request ----------
export async function mountLeadChat({ sb, r }) {
  style();
  const box = document.createElement('div'); box.className = 'card sm-lead'; box.id = 'leadChat';
  $('detail').querySelector('.actions')?.before(box);
  const draw = async () => {
    const [{ data: msgs }, { data: calls }] = await Promise.all([
      sb.from('developist_lead_messages').select('*').eq('request_id', r.id).order('created_at'),
      sb.from('developist_meetings').select('*').eq('request_id', r.id).order('starts_at'),
    ]);
    box.innerHTML = `<h3>Chat <em>with ${esc((r.name || '').split(' ')[0] || 'them')}</em></h3>
      <p class="meta" style="margin-bottom:8px">They see this when they sign in to the portal with ${esc(r.email)}, and get an email when you write.</p>
      <div class="pfeed">${(msgs || []).map(m => `<div class="pm ${m.from_studio ? 'studio' : ''}"><small>${m.from_studio ? 'You' : esc(r.name)} · ${when(m.created_at)}</small>${esc(m.body)}</div>`).join('') || '<p class="meta">No messages yet.</p>'}</div>
      ${(calls || []).filter(c => c.status === 'confirmed').map(c => `<p class="meta">Call booked: ${when(c.starts_at)}, ${c.minutes} min, ${esc(PLACES[c.place] || c.place)}${c.topic ? ', ' + esc(c.topic) : ''}</p>`).join('')}
      <textarea id="lcB" placeholder="Write to ${esc(r.name || 'them')}"></textarea>
      <div class="sm-btns" style="margin-top:8px"><button class="btn" id="lcS">Send</button><span class="sm-err" id="lcE"></span></div>`;
    const f = box.querySelector('.pfeed'); f.scrollTop = f.scrollHeight;
    $('lcS').onclick = async () => {
      const body = $('lcB').value.trim(); if (!body) return;
      const me = (await sb.auth.getUser()).data.user?.email || '';
      const { error } = await sb.from('developist_lead_messages').insert({ request_id: r.id, body, from_studio: true, sender_email: me });
      if (error) { $('lcE').textContent = error.message; return; }
      tell(sb, { request_id: r.id, event: 'lead_message', detail: body.slice(0, 500) });
      draw();
    };
  };
  draw();
}

// ---------- today: what needs us ----------
export async function mountToday({ sb, el }) {
  style();
  const [ch, cp, cg, mt, lm] = await Promise.all([
    sb.from('developist_changes').select('id,project_id,title,status').eq('status', 'requested'),
    sb.from('developist_checkpoints').select('id,project_id,title,status,due_date').in('status', ['changes', 'needs_review']),
    sb.from('developist_charges').select('id,amount,paid_at,due_date,label').is('paid_at', null),
    sb.from('developist_meetings').select('id,starts_at,status').eq('status', 'confirmed').gte('starts_at', new Date().toISOString()),
    sb.from('developist_lead_messages').select('request_id,from_studio,created_at').order('created_at', { ascending: false }).limit(500),
  ]);
  const last = new Map(); for (const m of lm.data || []) if (!last.has(m.request_id)) last.set(m.request_id, m);
  const unanswered = [...last.values()].filter(m => !m.from_studio).length;
  const owed = (cg.data || []).reduce((s, c) => s + Number(c.amount || 0), 0);
  const late = (cg.data || []).filter(c => c.due_date && new Date(c.due_date + 'T23:59:59') < new Date()).length;
  const cps = cp.data || [];
  el.innerHTML = `<div class="sm-today">
    <div><b>${(ch.data || []).length}</b>Changes to price<em>Clients wait on these</em></div>
    <div><b>${cps.filter(c => c.status === 'changes').length}</b>Reviews sent back<em>${cps.filter(c => c.status === 'needs_review').length} waiting on clients</em></div>
    <div><b>${unanswered}</b>Request chats to answer<em>Last word was theirs</em></div>
    <div><b>${money(owed)}</b>Extra charges unpaid<em>${late ? late + ' past due' : 'None past due'}</em></div>
    <div><b>${(mt.data || []).length}</b>Calls coming up<em>All optional</em></div></div>`;
}

// ---------- open hours for calls ----------
export async function mountHours({ sb, el }) {
  style();
  const { data } = await sb.from('developist_settings').select('availability').eq('id', 1).maybeSingle();
  const a = data?.availability || {};
  const hours = a.hours || (a.days || [2, 3, 4]).map(d => ({ day: d, start: a.start || '10:00', end: a.end || '16:00' }));
  const lengths = a.lengths || [15, 30, 45, 60], places = a.places || Object.keys(PLACES);
  el.innerHTML = `<div class="card" style="max-width:760px;margin:0 auto"><h3>Open hours <em>for calls</em></h3>
    <p class="meta" style="margin-bottom:12px">Clients and people who sent a request can book inside these hours, from the portal or the app. Calls are always optional.</p>
    <div class="sm-hours">${WEEK.map(([d, l]) => { const h = hours.find(x => x.day === d); return `<div class="d"><label style="display:flex;gap:6px;align-items:center;color:var(--ink)"><input type="checkbox" data-hd="${d}" ${h ? 'checked' : ''} style="width:auto">${l}</label><input type="time" data-hs="${d}" value="${h?.start || '10:00'}"><input type="time" data-he="${d}" value="${h?.end || '16:00'}"></div>`; }).join('')}</div>
    <div class="three row"><div><label>Time zone</label><input id="hTz" value="${esc(a.tz || 'America/New_York')}"></div><div><label>Notice (hours)</label><input id="hLead" type="number" min="0" value="${a.lead_hours ?? 24}"></div><div><label>Weeks ahead</label><input id="hWeeks" type="number" min="1" max="12" value="${a.weeks ?? 3}"></div></div>
    <div class="three row"><div><label>Starts every (min)</label><input id="hSlot" type="number" min="5" value="${a.slot ?? 30}"></div><div><label>Gap around calls (min)</label><input id="hBuf" type="number" min="0" value="${a.buffer ?? 0}"></div><div><label>Most calls a day (0 = no limit)</label><input id="hMax" type="number" min="0" value="${a.max_per_day ?? 0}"></div></div>
    <div class="row"><label>Lengths</label><div class="sm-btns">${[15, 30, 45, 60].map(n => `<label style="display:flex;gap:6px;align-items:center;color:var(--ink)"><input type="checkbox" data-len="${n}" ${lengths.includes(n) ? 'checked' : ''} style="width:auto">${n} min</label>`).join('')}</div></div>
    <div class="row"><label>Ways to meet</label><div class="sm-btns">${Object.entries(PLACES).map(([k, l]) => `<label style="display:flex;gap:6px;align-items:center;color:var(--ink)"><input type="checkbox" data-pl="${k}" ${places.includes(k) ? 'checked' : ''} style="width:auto">${l}</label>`).join('')}</div></div>
    <div class="row"><label>Days off (one per line, like 2026-12-25)</label><textarea id="hOff">${esc((a.days_off || []).join('\n'))}</textarea></div>
    <div class="actions"><button class="btn" id="hSave">Save hours</button><span class="meta" id="hOk"></span></div></div>`;
  $('hSave').onclick = async () => {
    const week = WEEK.filter(([d]) => el.querySelector(`[data-hd="${d}"]`).checked).map(([d]) => ({ day: d, start: el.querySelector(`[data-hs="${d}"]`).value, end: el.querySelector(`[data-he="${d}"]`).value }));
    if (week.some(w => w.end <= w.start)) { $('hOk').textContent = 'Each day must end after it starts.'; return; }
    const pick = q => [...el.querySelectorAll(q)].filter(i => i.checked);
    const av = { days: week.map(w => w.day), start: week[0]?.start || '10:00', end: week[0]?.end || '16:00', slot: Number($('hSlot').value) || 30, tz: $('hTz').value.trim() || 'America/New_York',
      lead_hours: Number($('hLead').value) || 0, weeks: Number($('hWeeks').value) || 3, hours: week, buffer: Number($('hBuf').value) || 0, max_per_day: Number($('hMax').value) || 0,
      lengths: pick('[data-len]').map(i => Number(i.dataset.len)), places: pick('[data-pl]').map(i => i.dataset.pl),
      days_off: $('hOff').value.split(/\s+/).filter(s => /^\d{4}-\d{2}-\d{2}$/.test(s)).sort() };
    if (!av.lengths.length || !av.places.length) { $('hOk').textContent = 'Pick at least one length and one way to meet.'; return; }
    const { error } = await sb.from('developist_settings').update({ availability: av, updated_at: new Date().toISOString() }).eq('id', 1);
    if (error) { $('hOk').textContent = error.message; return; }
    await sb.from('developist_studios').update({ availability: av }).eq('id', HOUSE); // booking reads the studio's copy
    $('hOk').textContent = 'Saved';
  };
}
