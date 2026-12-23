// The rest of the client side of The Developist app, on the web (Dec 22, 2026).
// Same tables and functions the iPhone app uses (portal-v2, teams, studios): reviews (checkpoints),
// change requests, extra charges, the monthly plan, handoff, calls, team, and chat before a project.
// Calls stay optional: messages work end to end without one.

const esc = t => String(t ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const money = n => n == null ? '–' : '$' + Number(n).toLocaleString('en-US');
const day = d => new Date(String(d).length === 10 ? d + 'T12:00:00' : d).toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric' });
const when = d => new Date(d).toLocaleString('en-US', { weekday: 'short', month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' });
const safeUrl = u => /^https:\/\//i.test(u || '') ? u : '';
const $ = id => document.getElementById(id);

const CP_STATE = { upcoming: 'Coming up', needs_review: 'Ready for your review', approved: 'Approved', changes: 'Changes requested', done: 'Done' };
const CH_KIND = { feature: 'New feature', screen: 'New screen', tweak: 'Small tweak', plan: 'Plan change', cancel: 'Cancel plan', other: 'Question or other' };
const CH_HINT = {
  feature: 'Something new the app can do. Usually $1,000 to $2,000+, priced before we start.',
  screen: 'A new page with its own layout. Usually $500.',
  tweak: 'Text, photos, colors, or small layout changes. Usually covered by your monthly tweak time.',
  other: 'Ask anything. We\'ll answer here.',
};
const chStatus = c => ({ requested: 'Waiting for a price', quoted: 'Price ready to approve', approved: c.kind === 'cancel' ? 'Cancellation scheduled' : 'Approved', declined: 'Declined', done: 'Done', withdrawn: 'Withdrawn' }[c.status] || c.status);
const PLAN = { none: 'Starts the day your app launches', active: 'Active', cancel_requested: 'Ending', canceled: 'Ended', paused: 'Paused' };
const TALK = [['messages', 'Messages only', 'Everything in writing, here. No calls, ever.'], ['either', 'Either is fine', 'Mostly messages, with a call when it saves time.'], ['calls', 'I like a quick call', 'Talk things through on FaceTime, phone, or Meet.']];
const PLACES = { facetime: 'FaceTime', phone: 'Phone', meet: 'Google Meet', in_person: 'In person' };
const HANDOFF = [['paid', 'Final payment cleared'], ['code', 'Code moved to your GitHub'], ['apple', 'App under your Apple account'], ['logins', 'Logins shared in a password manager'], ['video', 'Walkthrough video sent'], ['warranty', '30-day bug warranty started']];
const TWEAK = { 'Web App': 30, 'Shop App': 60, 'Custom App': 120 };
const PLANS = ['Web App', 'Shop App', 'Custom App'];

const CSS = `
[hidden]{display:none!important}
.needs{display:grid;gap:8px;margin:0 0 18px}
.needs a{display:flex;justify-content:space-between;gap:12px;align-items:center;background:#fff;border:1px solid var(--line);border-radius:16px;padding:14px 16px;text-decoration:none}
.needs a b{font-weight:500}.needs a span{color:var(--mute);font-size:13.5px}
.row3{display:grid;grid-template-columns:1fr auto;gap:12px;padding:14px 0;border-top:1px solid var(--line);align-items:start}
.row3:first-of-type{border-top:none}
.pill{display:inline-block;font-size:12px;padding:3px 10px;border-radius:999px;background:var(--stone);white-space:nowrap}
.pill.dark{background:var(--ink);color:var(--bg)}
.chips{display:flex;flex-wrap:wrap;gap:8px;margin:6px 0 10px}
.chips button{border:1px solid var(--line);background:#fff;border-radius:999px;padding:8px 14px;font-size:14px;cursor:pointer}
.chips button[aria-pressed=true]{background:var(--ink);color:var(--bg);border-color:var(--ink)}
.imgs{display:flex;gap:8px;overflow-x:auto;margin:10px 0}
.imgs img{height:180px;border-radius:12px;border:1px solid var(--line)}
.slots{display:grid;gap:12px;max-height:340px;overflow:auto;margin:10px 0}
.slots .chips{margin:4px 0 0}
.sub{font-size:13.5px;color:var(--mute)}
.form{display:grid;gap:10px;margin-top:12px}
.form label{font-size:13px;color:var(--mute)}
select{width:100%;padding:12px 14px;border:1px solid var(--line);border-radius:12px;background:#fff;font-size:16px}
.ok{color:#2f5a35;font-size:14px}
.info{display:inline-flex;align-items:center;justify-content:center;width:18px;height:18px;border-radius:50%;border:1.5px solid var(--mute);color:var(--mute);font-size:11px;font-weight:600;cursor:pointer;background:none;padding:0;vertical-align:3px;margin-left:4px}
.row3>.pill{align-self:start}
@media(max-width:600px){.row3{grid-template-columns:1fr}.row3>.pill,.row3>div:last-child:not(:first-child){order:-1;justify-self:start}}
.tip{background:#fff;border:1px solid var(--line);border-radius:12px;padding:10px 12px;font-size:13.5px;margin-bottom:10px}
`;
function style() { if (!$('pmStyle')) document.head.insertAdjacentHTML('beforeend', `<style id="pmStyle">${CSS}</style>`); }
const info = (id, text) => `<button class="info" type="button" data-tip="${id}" aria-expanded="false" aria-label="What's this?">i</button><div class="tip" id="${id}" hidden>${esc(text)}</div>`;
document.addEventListener('click', e => {
  const b = e.target.closest('.info[data-tip]'); if (!b) return;
  const t = $(b.dataset.tip); if (!t) return; t.hidden = !t.hidden; b.setAttribute('aria-expanded', String(!t.hidden));
});

// ---------- the project room extras ----------
export async function mountProject(ctx) {
  const { sb, P, me, notify, reload } = ctx;
  style();
  const id = P.id;
  const [cp, ch, cg, mt, mb, st] = await Promise.all([
    sb.from('developist_checkpoints').select('*').eq('project_id', id).order('sort').order('created_at'),
    sb.from('developist_changes').select('*').eq('project_id', id).order('created_at', { ascending: false }),
    sb.from('developist_charges').select('*').eq('project_id', id).order('created_at'),
    sb.from('developist_meetings').select('*').eq('project_id', id).order('starts_at', { ascending: false }),
    sb.from('developist_members').select('*').eq('project_id', id).order('created_at'),
    P.studio_id ? sb.from('developist_studios').select('id,name,availability,hourly').eq('id', P.studio_id).maybeSingle() : Promise.resolve({ data: null }),
  ]);
  const checkpoints = cp.data || [], changes = ch.data || [], charges = cg.data || [], meetings = mt.data || [], members = mb.data || [];
  const studio = st.data;
  const isMain = (P.client_email || '').toLowerCase() === me;
  const mine = members.find(m => (m.email || '').toLowerCase() === me);
  const canApprove = isMain || mine?.role === 'owner';
  const hourly = studio?.hourly || 95;

  // What's waiting on you, at the top.
  const needs = [];
  if (canApprove) {
    for (const c of charges) if (!c.paid_at && safeUrl(c.link)) needs.push([`${c.label}, ${money(c.amount)}`, c.due_date ? 'Due ' + day(c.due_date) : 'Ready to pay', '#plan']);
    for (const c of checkpoints) if (c.status === 'needs_review') needs.push([`Review: ${c.title}`, c.build_link ? 'Try the test build, then approve' : 'Approve or request changes', '#cp-' + c.id]);
    for (const c of changes) if (c.status === 'quoted') needs.push([`Price ready: ${c.title}`, money(c.price) + (c.days ? `, adds ${c.days} days` : ''), '#ch-' + c.id]);
  }
  const nextEl = document.querySelector('.next');
  if (needs.length && nextEl && /Nothing needed/.test(nextEl.textContent)) nextEl.querySelector('b').textContent = needs.length === 1 ? 'One thing is waiting on you below.' : `${needs.length} things are waiting on you below.`;
  if (needs.length && nextEl) nextEl.insertAdjacentHTML('afterend', `<div class="needs" aria-label="Waiting on you">${needs.map(([t, d, a]) => `<a href="${a}"><div><b>${esc(t)}</b><br><span>${esc(d)}</span></div><span aria-hidden="true">›</span></a>`).join('')}</div>`);

  // Extra charges join the payments card.
  const pay = $('payments');
  if (pay && charges.length) {
    const rows = charges.map(c => {
      const late = !c.paid_at && c.due_date && new Date(c.due_date + 'T23:59:59') < new Date();
      const right = c.paid_at ? `<span class="signed"><span class="dot">✓</span>Paid ${day(c.paid_at)}</span>`
        : canApprove && safeUrl(c.link) ? `<a class="btn" href="${esc(c.link)}" target="_blank" rel="noopener">Pay ${money(c.amount)}</a>` : `<span class="mute">${safeUrl(c.link) ? 'An owner pays this' : 'Link coming soon'}</span>`;
      return `<div class="pay"><div><b>${esc(c.label)}</b><div class="mute">${money(c.amount)}${c.unlocks ? ' · unlocks ' + esc(c.unlocks) : ''}${c.due_date ? ' · due ' + day(c.due_date) : ''}${late ? ' · <span style="color:#8a2a1a">past due. Work pauses after 7 days late.</span>' : ''}</div></div>${right}</div>`;
    }).join('');
    pay.querySelector('p.mute:last-child')?.insertAdjacentHTML('beforebegin', rows);
  }

  const anchor = $('checklist');
  const html = [];

  // Reviews (checkpoints)
  html.push(`<div class="card" id="reviews"><h2>Reviews <em>and milestones</em> ${info('tipCp', 'At each step we show you the work. Approve it, or tell us what to change. Nothing moves on until you say so.')}</h2>
    ${checkpoints.length ? checkpoints.map(c => `<div class="row3" id="cp-${c.id}"><div><b>${esc(c.title)}</b>${c.due_date ? `<div class="sub">Target ${day(c.due_date)}</div>` : ''}
      ${c.detail ? `<p class="mute" style="white-space:pre-wrap;margin-top:6px">${esc(c.detail)}</p>` : ''}
      ${(c.images || []).length ? `<div class="imgs" data-imgs="${esc(JSON.stringify(c.images))}"></div>` : ''}
      ${safeUrl(c.build_link) ? `<p style="margin-top:8px"><a href="${esc(c.build_link)}" target="_blank" rel="noopener">Open the test build</a></p>` : ''}
      ${c.client_note ? `<p class="sub" style="margin-top:6px">Your note: ${esc(c.client_note)}</p>` : ''}
      ${c.status === 'needs_review' && canApprove ? `<div class="form"><textarea data-cpnote="${c.id}" placeholder="Anything to change? (optional)"></textarea>
        <div class="links"><button class="btn" data-cpok="${c.id}">Approve</button><button class="btn ghost" data-cpno="${c.id}">Request changes</button></div><div class="err" data-cperr="${c.id}"></div></div>` : ''}
      ${c.status === 'needs_review' && !canApprove ? '<p class="sub" style="margin-top:6px">An owner on your team approves this.</p>' : ''}
      </div><span class="pill ${c.status === 'needs_review' ? 'dark' : ''}">${esc(CP_STATE[c.status] || c.status)}</span></div>`).join('')
    : '<p class="mute">Your milestones show here once your build starts: design, build, test version, and launch.</p>'}
  </div>`);

  // Change requests
  html.push(`<div class="card" id="changes"><h2>Changes <em>and extras</em> ${info('tipCh', `Your plan covers hosting, updates, fixes, and a little tweak time each month. New features, new screens, and redesigns are priced first. Nothing is charged until you approve a price. Work outside a size is $${hourly} an hour.`)}</h2>
    ${changes.filter(c => c.kind !== 'cancel').map(c => `<div class="row3" id="ch-${c.id}"><div><b>${esc(c.title)}</b><div class="sub">${esc(CH_KIND[c.kind] || c.kind)} · ${day(c.created_at)}</div>
      ${c.detail ? `<p class="mute" style="white-space:pre-wrap;margin-top:6px">${esc(c.detail)}</p>` : ''}
      ${['quoted', 'approved', 'done'].includes(c.status) ? `<p style="margin-top:6px">${(c.price || 0) === 0 ? 'Used your monthly tweak time. No charge.' : money(c.price)}${c.monthly ? ` · monthly plan becomes ${money(c.monthly)}` : ''}${c.days ? ` · adds about ${c.days} working day${c.days === 1 ? '' : 's'}` : ''}</p>` : ''}
      ${c.status === 'quoted' && canApprove ? `<p class="sub" style="margin-top:6px">Approving adds it to your project. It's billed when it's delivered, due 7 days after.</p>
        <div class="links" style="margin-top:8px"><button class="btn" data-chok="${c.id}">Approve ${money(c.price)}</button><button class="btn ghost" data-chno="${c.id}">No thanks</button></div>` : ''}
      </div><span class="pill ${c.status === 'quoted' ? 'dark' : ''}">${esc(chStatus(c))}</span></div>`).join('') || '<p class="mute">Nothing requested yet.</p>'}
    <details style="margin-top:14px"><summary class="btn ghost" style="list-style:none">Request a change</summary>
      <div class="form"><div class="chips" role="group" aria-label="What kind?">${['feature', 'screen', 'tweak', 'other'].map((k, i) => `<button type="button" data-chk="${k}" aria-pressed="${i === 0}">${CH_KIND[k]}</button>`).join('')}</div>
        <p class="sub" id="chHint">${CH_HINT.feature}</p>
        <label for="chT">Short title</label><input id="chT" maxlength="160" placeholder="Add a wishlist">
        <label for="chD">Details</label><textarea id="chD" placeholder="What it should do, and why it matters to your customers"></textarea>
        <div><button class="btn" id="chSend">Send request</button></div><div class="err" id="chErr"></div>
        <p class="sub">We reply within 1 business day. Nothing is charged until you approve a price.</p></div></details>
  </div>`);

  // Monthly plan and handoff
  const ps = P.plan_status || 'none', tm = P.tweak_minutes || TWEAK[P.package] || 30;
  const handoff = P.handoff || {};
  html.push(`<div class="card" id="plan"><h2>Your <em>monthly plan</em> ${info('tipPlan', 'It covers hosting for the parts we run, updates for new iPhone software and Apple rule changes, bug and security fixes, a monthly report, and a set amount of small tweaks each month. The first three months are a minimum. After that you can cancel anytime, and it ends at the end of the month you already paid for.')}</h2>
    <div class="kv"><div><small>Plan</small><b style="font-size:22px">${esc(P.package || 'App')}</b></div><div><small>Monthly</small><b>${money(P.quote_monthly)}</b></div><div><small>Status</small><b style="font-size:22px">${esc(PLAN[ps] || ps)}</b></div></div>
    <p class="mute">Tweak time: ${tm >= 60 ? `${tm / 60} hour${tm >= 120 ? 's' : ''}` : `${tm} minutes`} a month. Not included: new features, screens, and redesigns.</p>
    ${ps === 'cancel_requested' ? `<p style="margin-top:10px">Your plan ends ${P.plan_ends_on ? day(P.plan_ends_on) : 'at the end of this paid month'}. We'll hand over your code and help you move hosting within 30 days.</p>` : ''}
    ${P.minimum_until && ps === 'active' && new Date(P.minimum_until) > new Date() ? `<p class="sub" style="margin-top:6px">Three-month minimum runs to ${day(P.minimum_until)}.</p>` : ''}
    ${canApprove ? `<div class="links" style="margin-top:14px">
      ${ps === 'cancel_requested' ? '<button class="btn" id="keepPlan">Keep my plan</button>' : ''}
      ${['active', 'none'].includes(ps) ? '<button class="btn ghost" id="planSwitch">Change plan or add-ons</button>' : ''}
      ${ps === 'active' ? '<button class="btn ghost" id="planCancel">Cancel plan</button>' : ''}</div>
      <div id="planForm" hidden class="form"><label for="plChoice">Switch to</label><select id="plChoice"><option value="">Keep my plan type</option>${PLANS.filter(p => p !== P.package).map(p => `<option>${p}</option>`).join('')}</select>
        ${P.package !== 'Custom App' ? `<label style="display:flex;gap:8px;align-items:center;color:var(--ink)"><input type="checkbox" id="plConn" style="width:auto">Add the Claude connector (+$49 a month) ${info('tipConn', 'A private link that lets Claude read your app\'s data and help you run it. It asks before any customer-facing change and never deletes anything.')}</label>` : ''}
        <label for="plNote">Anything else?</label><textarea id="plNote"></textarea>
        <p class="sub">We'll confirm the new price before anything changes.</p><div><button class="btn" id="plSend">Send request</button></div></div>
      <div id="cancelForm" hidden class="form"><p>It ends at the end of the month you've paid for${P.minimum_until && new Date(P.minimum_until) > new Date() ? ` or ${day(P.minimum_until)}, whichever is later` : ''}. You won't be charged after that. We'll hand over your code and help you move hosting within 30 days.</p>
        <div class="links"><button class="btn" id="cancelYes">Cancel plan</button><button class="btn ghost" id="cancelNo">Keep my plan</button></div></div>
      <div class="err" id="planErr"></div><div class="ok" id="planOk"></div>` : '<p class="sub" style="margin-top:10px">Only an owner on your team can change or cancel the plan.</p>'}
    ${P.stage === 'launched' || Object.keys(handoff).length ? `<h3 style="font-size:22px;margin:20px 0 6px">Handoff ${info('tipHo', 'Once everything is paid, your code, app listing, and logins move to you. Then a 30-day bug warranty starts.')}</h3>
      <ul class="tasks">${HANDOFF.map(([k, t]) => `<li class="${handoff[k] ? 'done' : ''}"><span class="dot" style="background:${handoff[k] ? 'var(--ink)' : 'var(--stone)'}">${handoff[k] ? '✓' : ''}</span><div class="t">${t}</div>${handoff[k] ? `<span class="who">${esc(day(handoff[k]))}</span>` : ''}</li>`).join('')}</ul>
      ${P.warranty_until ? `<p class="sub">Bug warranty runs to ${day(P.warranty_until)}.</p>` : ''}` : ''}
  </div>`);

  // Calls (always optional)
  const talk = P.talk || 'either';
  const upcoming = meetings.filter(m => m.status === 'confirmed' && new Date(m.starts_at).getTime() + m.minutes * 60000 > Date.now()).sort((a, b) => new Date(a.starts_at) - new Date(b.starts_at));
  const past = meetings.filter(m => !upcoming.includes(m) && m.status !== 'canceled' && (m.summary || m.notes || m.decisions || m.actions) && m.shared_at);
  html.push(`<div class="card" id="calls"><h2>Calls, <em>only if you want one</em></h2>
    <p class="mute">Messages work for everything, even your first consult. Pick what suits you.</p>
    <div class="chips" role="group" aria-label="How you like to talk">${TALK.map(([k, l]) => `<button type="button" data-talk="${k}" aria-pressed="${talk === k}">${l}</button>`).join('')}</div>
    <p class="sub" id="talkHint">${esc(TALK.find(t => t[0] === talk)?.[2] || '')}</p>
    ${upcoming.map(m => `<div class="row3"><div><b>${when(m.starts_at)}</b><div class="sub">${m.minutes} min · ${esc(PLACES[m.place] || m.place)}${m.topic ? ' · ' + esc(m.topic) : ''}</div>${safeUrl(m.link) ? `<a href="${esc(m.link)}" target="_blank" rel="noopener">Join link</a>` : ''}</div><button class="btn ghost" data-cancelcall="${m.id}">Cancel</button></div>`).join('')}
    ${past.map(m => `<details style="margin-top:10px"><summary>Notes from ${day(m.starts_at)}</summary>${['summary', 'decisions', 'actions', 'notes'].filter(k => m[k]).map(k => `<p style="white-space:pre-wrap;margin-top:8px"><b>${{ summary: 'Summary', decisions: 'Decided', actions: 'Next steps', notes: 'Notes' }[k]}</b><br>${esc(m[k])}</p>`).join('')}</details>`).join('')}
    ${talk === 'messages' ? '' : `<details style="margin-top:12px" id="bookBox"><summary class="btn ghost" style="list-style:none">Book a call</summary><div id="booker" class="form"><p class="mute">Loading open times…</p></div></details>`}
  </div>`);

  // Team
  html.push(`<div class="card" id="team"><h2>Your <em>team</em> ${info('tipTeam', 'Owners can approve, sign, pay, and change the plan. Staff can do everything else: message, upload files, and tick off the checklist.')}</h2>
    <div class="row3"><div><b>${esc(P.client_name)}</b><div class="sub">${esc(P.client_email)}</div></div><span class="pill">Owner</span></div>
    ${members.map(m => `<div class="row3"><div><b>${esc(m.name || m.email)}</b><div class="sub">${esc(m.email)}</div></div><div style="display:flex;gap:8px;align-items:center"><span class="pill">${m.role === 'owner' ? 'Owner' : 'Staff'}</span>${canApprove && (m.email || '').toLowerCase() !== me ? `<button class="btn ghost" style="padding:6px 12px" data-rm="${esc(m.email)}" aria-label="Remove ${esc(m.name || m.email)}">Remove</button>` : ''}</div></div>`).join('')}
    ${canApprove ? `<details style="margin-top:12px"><summary class="btn ghost" style="list-style:none">Add someone</summary><div class="form">
      <label for="tmE">Email</label><input id="tmE" type="email" autocomplete="off"><label for="tmN">Name</label><input id="tmN">
      <label for="tmR">Role</label><select id="tmR"><option value="staff">Staff</option><option value="owner">Owner</option></select>
      <p class="sub">They sign in here or in The Developist app with that email.</p><div><button class="btn" id="tmAdd">Add to team</button></div><div class="err" id="tmErr"></div></div></details>` : ''}
  </div>`);

  anchor.insertAdjacentHTML('beforebegin', html.join(''));

  // Ask for an update, next to the message box.
  $('sendMsg')?.insertAdjacentHTML('afterend', '<button class="btn ghost" id="askUp" style="margin-top:8px">Ask for an update</button>');
  $('askUp')?.addEventListener('click', async () => {
    const body = 'Hi! Could I get a quick progress update when you have a minute?';
    const { error } = await sb.from('developist_messages').insert({ project_id: id, body, sender_email: me });
    if (!error) { notify('message', body); reload(); }
  });

  // Checkpoint images are private files; show them with short-lived links.
  document.querySelectorAll('[data-imgs]').forEach(async box => {
    for (const path of JSON.parse(box.dataset.imgs)) {
      let url = safeUrl(path);
      if (!url) { const { data } = await sb.storage.from('developist').createSignedUrl(path, 600); url = data?.signedUrl; }
      if (url) box.insertAdjacentHTML('beforeend', `<a href="${esc(url)}" target="_blank" rel="noopener"><img src="${esc(url)}" alt="Screen to review"></a>`);
    }
  });

  const decideCp = async (cid, approve) => {
    const note = document.querySelector(`[data-cpnote="${cid}"]`)?.value.trim() || '';
    if (!approve && !note) { document.querySelector(`[data-cperr="${cid}"]`).textContent = 'Tell us what to change.'; return; }
    const { error } = await sb.rpc('developist_decide_checkpoint', { c: cid, approve, note });
    if (error) { document.querySelector(`[data-cperr="${cid}"]`).textContent = error.message; return; }
    const t = checkpoints.find(c => c.id === cid)?.title || '';
    notify(approve ? 'approved' : 'changes', t + (note ? ': ' + note : '')); reload();
  };
  document.querySelectorAll('[data-cpok]').forEach(b => b.onclick = () => decideCp(b.dataset.cpok, true));
  document.querySelectorAll('[data-cpno]').forEach(b => b.onclick = () => decideCp(b.dataset.cpno, false));

  const decideCh = async (cid, approve) => {
    const { error } = await sb.rpc('developist_decide_change', { c: cid, approve });
    if (!error) { notify(approve ? 'change_ok' : 'change_no', changes.find(c => c.id === cid)?.title || ''); reload(); }
  };
  document.querySelectorAll('[data-chok]').forEach(b => b.onclick = () => decideCh(b.dataset.chok, true));
  document.querySelectorAll('[data-chno]').forEach(b => b.onclick = () => decideCh(b.dataset.chno, false));

  let chKind = 'feature';
  document.querySelectorAll('[data-chk]').forEach(b => b.onclick = () => {
    chKind = b.dataset.chk;
    document.querySelectorAll('[data-chk]').forEach(x => x.setAttribute('aria-pressed', String(x === b)));
    $('chHint').textContent = CH_HINT[chKind]; $('chT').placeholder = chKind === 'tweak' ? 'Change the home banner photo' : 'Add a wishlist';
  });
  $('chSend').onclick = async () => {
    const t = $('chT').value.trim(); if (!t) { $('chErr').textContent = 'Add a short title.'; return; }
    $('chSend').disabled = true;
    const { error } = await sb.rpc('developist_request_change', { p: id, k: chKind, t, d: $('chD').value.trim(), plan: null });
    if (error) { $('chErr').textContent = error.message; $('chSend').disabled = false; return; }
    notify('change', t); reload();
  };

  const planMsg = (ok, err) => { if ($('planOk')) $('planOk').textContent = ok || ''; if ($('planErr')) $('planErr').textContent = err || ''; };
  $('planSwitch') && ($('planSwitch').onclick = () => { $('planForm').hidden = !$('planForm').hidden; $('cancelForm').hidden = true; });
  $('planCancel') && ($('planCancel').onclick = () => { $('cancelForm').hidden = false; $('planForm').hidden = true; });
  $('cancelNo') && ($('cancelNo').onclick = () => { $('cancelForm').hidden = true; });
  $('cancelYes') && ($('cancelYes').onclick = async () => {
    const { error } = await sb.rpc('developist_request_change', { p: id, k: 'cancel', t: 'Cancel monthly plan', d: '', plan: null });
    if (error) return planMsg('', error.message);
    notify('cancel', 'Cancel monthly plan'); reload();
  });
  $('keepPlan') && ($('keepPlan').onclick = async () => {
    const { error } = await sb.rpc('developist_keep_plan', { p: id });
    if (error) return planMsg('', error.message);
    notify('kept_plan', ''); reload();
  });
  $('plSend') && ($('plSend').onclick = async () => {
    const choice = $('plChoice').value, conn = $('plConn')?.checked, note = $('plNote').value.trim();
    if (!choice && !conn && !note) return planMsg('', 'Pick a change or write a note.');
    const title = [choice ? `Switch to ${choice} plan` : null, conn ? 'Add the Claude connector' : null].filter(Boolean).join(', ') || 'Plan question';
    const { error } = await sb.rpc('developist_request_change', { p: id, k: 'plan', t: title, d: note, plan: choice || null });
    if (error) return planMsg('', error.message);
    notify('change', title); reload();
  });

  document.querySelectorAll('[data-talk]').forEach(b => b.onclick = async () => {
    const t = b.dataset.talk;
    const { error } = await sb.rpc('developist_set_talk', { p: id, t });
    if (error) return;
    notify('talk', TALK.find(x => x[0] === t)[1]); reload();
  });
  document.querySelectorAll('[data-cancelcall]').forEach(b => b.onclick = async () => {
    b.disabled = true;
    const { error } = await sb.rpc('developist_cancel_call', { m: b.dataset.cancelcall });
    if (!error) reload(); else b.disabled = false;
  });
  $('bookBox')?.addEventListener('toggle', function () { if (this.open && !this.dataset.loaded) { this.dataset.loaded = '1'; mountBooker(sb, { projectId: id, studio, onBooked: () => { notify('booked', ''); reload(); } }); } }, { once: false });

  document.querySelectorAll('[data-rm]').forEach(b => b.onclick = async () => {
    const { error } = await sb.rpc('developist_remove_member', { p: id, e: b.dataset.rm });
    if (!error) reload();
  });
  $('tmAdd') && ($('tmAdd').onclick = async () => {
    const e = $('tmE').value.trim(), n = $('tmN').value.trim(), r = $('tmR').value;
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(e)) { $('tmErr').textContent = 'Enter their email.'; return; }
    const { error } = await sb.rpc('developist_invite_member', { p: id, e, n, r });
    if (error) { $('tmErr').textContent = error.message; return; }
    notify('team', `${n || e} joined as ${r}`); reload();
  });
}

// ---------- booking a call ----------
function slotsFor(a, minutes, busy) {
  const tz = a.tz || 'America/New_York', lead = (a.lead_hours ?? 24) * 3600e3, weeks = a.weeks || 3, step = Math.max(a.slot || 30, 5);
  const pad = (a.buffer || 0) * 60e3, limit = a.max_per_day || 0, off = new Set(a.days_off || []);
  const hours = a.hours || (a.days || [2, 3, 4]).map(d => ({ day: d, start: a.start || '10:00', end: a.end || '16:00' }));
  // Wall-clock time in the studio's zone -> a real instant.
  const zoned = (y, m, d, hh, mm) => {
    const guess = Date.UTC(y, m - 1, d, hh, mm);
    const parts = Object.fromEntries(new Intl.DateTimeFormat('en-US', { timeZone: tz, hourCycle: 'h23', year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit' }).formatToParts(new Date(guess)).map(p => [p.type, p.value]));
    const asIfUtc = Date.UTC(+parts.year, +parts.month - 1, +parts.day, +parts.hour, +parts.minute);
    return new Date(guess - (asIfUtc - guess));
  };
  const keyFmt = new Intl.DateTimeFormat('en-CA', { timeZone: tz, year: 'numeric', month: '2-digit', day: '2-digit' });
  const now = Date.now(), out = [];
  for (let i = 0; i < weeks * 7; i++) {
    const key = keyFmt.format(new Date(now + i * 86400e3));
    const [y, m, d] = key.split('-').map(Number);
    const wd = new Date(Date.UTC(y, m - 1, d)).getUTCDay() + 1;
    const h = hours.find(x => x.day === wd); if (!h || off.has(key)) continue;
    const [sh, sm] = h.start.split(':').map(Number), [eh, em] = h.end.split(':').map(Number);
    const open = zoned(y, m, d, sh, sm), close = zoned(y, m, d, eh, em);
    const todays = busy.filter(b => keyFmt.format(new Date(b.starts_at)) === key);
    if (limit && todays.length >= limit) continue;
    const list = [];
    for (let t = open.getTime(); t + minutes * 60e3 <= close.getTime(); t += step * 60e3) {
      const end = t + minutes * 60e3;
      const clash = busy.some(b => { const bs = new Date(b.starts_at).getTime(); return bs - pad < end && bs + b.minutes * 60e3 + pad > t; });
      if (t >= now + lead && !clash) list.push(new Date(t));
    }
    if (list.length) out.push([key, list]);
  }
  return out;
}
export async function mountBooker(sb, { projectId = null, requestId = null, studio = null, onBooked }) {
  const box = $('booker'); if (!box) return;
  let a = studio?.availability;
  if (!a) { const { data } = await sb.from('developist_settings').select('availability').eq('id', 1).maybeSingle(); a = data?.availability || {}; }
  const lengths = (a.lengths || [15, 30, 45, 60]).slice().sort((x, y) => x - y), places = a.places || Object.keys(PLACES);
  let minutes = lengths.includes(30) ? 30 : lengths[0], place = places[0], pick = null;
  const from = new Date(), to = new Date(Date.now() + (a.weeks || 3) * 7 * 86400e3);
  const { data: busy } = studio?.id ? await sb.rpc('developist_busy_for', { s: studio.id, from_ts: from.toISOString(), to_ts: to.toISOString() })
    : await sb.rpc('developist_busy', { from_ts: from.toISOString(), to_ts: to.toISOString() });
  const draw = () => {
    const days = slotsFor(a, minutes, busy || []);
    box.innerHTML = `<label>How long</label><div class="chips">${lengths.map(l => `<button type="button" data-len="${l}" aria-pressed="${l === minutes}">${l} min</button>`).join('')}</div>
      <label>How</label><div class="chips">${places.map(p => `<button type="button" data-pl="${p}" aria-pressed="${p === place}">${PLACES[p] || p}</button>`).join('')}</div>
      <label>When (your time)</label><div class="slots">${days.length ? days.map(([k, list]) => `<div><b>${new Date(list[0]).toLocaleDateString('en-US', { weekday: 'long', month: 'short', day: 'numeric' })}</b><div class="chips">${list.map(t => `<button type="button" data-slot="${t.toISOString()}" aria-pressed="${pick === t.toISOString()}">${t.toLocaleTimeString('en-US', { hour: 'numeric', minute: '2-digit' })}</button>`).join('')}</div></div>`).join('') : '<p class="mute">No open times right now. Message us and we\'ll find one.</p>'}</div>
      <label for="bkTopic">What to talk about (optional)</label><input id="bkTopic" maxlength="300">
      <label style="display:flex;gap:8px;align-items:center;color:var(--ink)"><input type="checkbox" id="bkRec" style="width:auto">OK to record for notes. We'll ask again at the start.</label>
      <div><button class="btn" id="bkGo" ${pick ? '' : 'disabled'}>Book ${pick ? new Date(pick).toLocaleString('en-US', { weekday: 'short', hour: 'numeric', minute: '2-digit' }) : 'a time'}</button></div><div class="err" id="bkErr"></div>`;
    box.querySelectorAll('[data-len]').forEach(b => b.onclick = () => { minutes = +b.dataset.len; pick = null; draw(); });
    box.querySelectorAll('[data-pl]').forEach(b => b.onclick = () => { place = b.dataset.pl; draw(); });
    box.querySelectorAll('[data-slot]').forEach(b => b.onclick = () => { pick = b.dataset.slot; draw(); });
    $('bkGo').onclick = async () => {
      $('bkGo').disabled = true;
      const { error } = await sb.rpc('developist_book_call', { p: projectId, r: requestId, starts: pick, mins: minutes, t: $('bkTopic').value.trim(), pl: place, rec: $('bkRec').checked });
      if (error) { $('bkErr').textContent = error.message; $('bkGo').disabled = false; return; }
      box.innerHTML = `<p class="ok">Booked for ${when(pick)}. It's on our calendar, and you can cancel here anytime.</p>`;
      onBooked && onBooked();
    };
  };
  draw();
}

// ---------- before there's a project: your requests and a chat ----------
export async function mountLeads(ctx) {
  const { sb, me, view } = ctx;
  style();
  const { data: reqs } = await sb.from('developist_requests').select('id,created_at,business,plan,status,details,studio_id').order('created_at', { ascending: false });
  if (!reqs?.length) return false;
  const STAT = { new: 'We got it', replied: 'Talking it through', call: 'Talking it through', quoted: 'Your quote is ready', won: 'Project started', lost: 'Talking it through', spam: 'We got it' };
  const r = reqs[0];
  const { data: msgs } = await sb.from('developist_lead_messages').select('*').eq('request_id', r.id).order('created_at');
  view.innerHTML = `<div class="hero"><h1>Your <em>request</em></h1><p>${esc(r.business || 'Your app')} · sent ${day(r.created_at)}</p></div>
    <div class="next"><div><small>Where it stands</small><b>${esc(STAT[r.status] || 'We got it')}</b></div></div>
    <div class="card"><h2>What you <em>asked for</em></h2><p class="mute">${esc(r.plan || 'Plan to be decided')}</p><p class="scope" style="margin-top:8px">${esc(r.details || '')}</p></div>
    <div class="card"><h2>Messages</h2><p class="mute" style="margin-bottom:10px">Ask anything here. We reply within 1 business day. Calls are optional.</p>
      <div class="feed" id="lfeed">${(msgs || []).map(m => `<div class="m ${m.from_studio ? '' : 'me'}"><small>${m.from_studio ? 'The Developist' : 'You'} · ${when(m.created_at)}</small><p>${esc(m.body)}</p></div>`).join('') || '<p class="mute">No messages yet.</p>'}</div>
      <div class="send"><textarea id="lbody" placeholder="Write a message"></textarea><button class="btn" id="lsend">Send</button></div><div class="err" id="lerr"></div>
      <details style="margin-top:12px" id="bookBox"><summary class="btn ghost" style="list-style:none">Prefer a quick call?</summary><div id="booker" class="form"><p class="mute">Loading open times…</p></div></details></div>
    ${reqs.length > 1 ? `<p class="mute" style="text-align:center">You've sent ${reqs.length} requests. This is the newest.</p>` : ''}`;
  const f = $('lfeed'); f.scrollTop = f.scrollHeight;
  $('lsend').onclick = async () => {
    const body = $('lbody').value.trim(); if (!body) return;
    $('lsend').disabled = true;
    const { error } = await sb.from('developist_lead_messages').insert({ request_id: r.id, body, sender_email: me, from_studio: false });
    if (error) { $('lerr').textContent = 'Could not send. Please try again.'; $('lsend').disabled = false; return; }
    try {
      const { data: { session } } = await sb.auth.getSession();
      await fetch('https://bkrhwgffmqufqlpgsssj.supabase.co/functions/v1/developist-request', { method: 'POST', headers: { 'Content-Type': 'application/json', apikey: 'sb_publishable_-LWGYK6tH8J8PkJgu-_YEw_-Fl0L4aG', Authorization: 'Bearer ' + session.access_token },
        body: JSON.stringify({ action: 'notify', request_id: r.id, event: 'lead_message', detail: body.slice(0, 500) }) });
    } catch { /* the studio still sees it */ }
    mountLeads(ctx);
  };
  $('bookBox').addEventListener('toggle', function () { if (this.open && !this.dataset.loaded) { this.dataset.loaded = '1'; mountBooker(sb, { requestId: r.id, onBooked: () => mountLeads(ctx) }); } });
  return true;
}
