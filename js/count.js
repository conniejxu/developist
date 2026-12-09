/* Counts a page visit. No cookies, no visitor id: only the page, where the visit came from, and phone or computer. */
(function () {
  try {
    if (/bot|crawl|spider|headless|preview|lighthouse/i.test(navigator.userAgent)) return;
    if (!/(^|\.)thedevelopist\.com$/.test(location.hostname)) return;
    var p = location.pathname, k = 'dv:' + p;
    var q = new URLSearchParams(location.search), src = q.get('from') || q.get('utm_source') || '';
    if (src) sessionStorage.setItem('dv:src', src); else src = sessionStorage.getItem('dv:src') || '';
    if (sessionStorage.getItem(k)) return;
    sessionStorage.setItem(k, '1');
    var ref = '';
    try { var h = new URL(document.referrer).hostname; if (h && h !== location.hostname) ref = h.replace(/^www\./, ''); } catch (e) {}
    var KEY = 'sb_publishable_-LWGYK6tH8J8PkJgu-_YEw_-Fl0L4aG';
    fetch('https://bkrhwgffmqufqlpgsssj.supabase.co/rest/v1/rpc/developist_hit', {
      method: 'POST', keepalive: true,
      headers: { 'Content-Type': 'application/json', apikey: KEY, Authorization: 'Bearer ' + KEY },
      body: JSON.stringify({ p_path: p, p_source: src, p_ref: ref, p_device: matchMedia('(max-width: 820px)').matches ? 'phone' : 'computer' })
    }).catch(function () {});
  } catch (e) {}
})();
