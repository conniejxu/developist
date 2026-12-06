// The Developist: public app-request form endpoint.
// POST JSON from thedevelopist.com -> validate, rate-limit, save to developist_requests, email a notification.
// Deploy with Verify JWT OFF (public form). Secrets: RESEND_API_KEY (Resend), optional NOTIFY_TO, NOTIFY_FROM.
import { createClient } from "npm:@supabase/supabase-js@2.45.4";

const ALLOWED = ["https://thedevelopist.com", "https://www.thedevelopist.com", "https://conniejxu.github.io"];
const cors = (o: string | null) => ({
  "Access-Control-Allow-Origin": o && (ALLOWED.includes(o) || o.startsWith("http://localhost")) ? o : ALLOWED[0],
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
});
const key = () => {
  try { const d = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS") ?? "{}"); const k = d.default ?? Object.values(d)[0]; if (k) return String(k); } catch { /* fall back */ }
  return Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
};
const db = createClient(Deno.env.get("SUPABASE_URL")!, key(), { auth: { persistSession: false } });
const s = (v: unknown, max: number) => (typeof v === "string" ? v.trim().slice(0, max) : "");
const esc = (t: string) => t.replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]!));

async function sha(t: string) {
  const b = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(t + (Deno.env.get("SUPABASE_URL") ?? "")));
  return [...new Uint8Array(b)].map((x) => x.toString(16).padStart(2, "0")).join("").slice(0, 32);
}

// Client portal: a signed-in client tells the studio something happened (signed, message, task, files).
const EVENTS: Record<string, string> = { signed: "signed the agreement", message: "sent a message", task: "checked off a task", files: "uploaded files" };
async function notify(req: Request, b: Record<string, unknown>) {
  const token = (req.headers.get("authorization") ?? "").replace(/^Bearer\s+/i, "");
  const { data: u } = await db.auth.getUser(token);
  const email = u?.user?.email?.toLowerCase();
  const event = s(b.event, 20), pid = s(b.project_id, 40);
  if (!email || !EVENTS[event] || !/^[0-9a-f-]{36}$/.test(pid)) return { ok: false };
  const { data: p } = await db.from("developist_projects").select("id,business,client_email").eq("id", pid).single();
  if (!p || p.client_email.toLowerCase() !== email) return { ok: false };
  const rk = Deno.env.get("RESEND_API_KEY");
  if (!rk) return { ok: true };
  const detail = s(b.detail, 600);
  await fetch("https://api.resend.com/emails", {
    method: "POST", headers: { Authorization: `Bearer ${rk}`, "Content-Type": "application/json" },
    body: JSON.stringify({
      from: Deno.env.get("NOTIFY_FROM") ?? "The Developist <hello@furelisepets.com>",
      to: [Deno.env.get("NOTIFY_TO") ?? "info@thedevelopist.com"], reply_to: email,
      subject: `${p.business} ${EVENTS[event]}`,
      html: `<div style="font-family:Inter,Arial,sans-serif;color:#0B0B0B;background:#F4F0E8;padding:24px"><h2 style="font-family:Georgia,serif;font-weight:400;margin:0 0 10px">${esc(p.business)} ${EVENTS[event]}</h2>${detail ? `<p style="white-space:pre-wrap;background:#fff;border:1px solid #E2DACD;border-radius:12px;padding:14px">${esc(detail)}</p>` : ""}<p style="font-size:13px;color:#6E675E">Open it in the Requests app: https://thedevelopist.com/admin.html</p></div>`,
    }),
  }).catch(() => {});
  return { ok: true };
}

Deno.serve(async (req) => {
  const h = { ...cors(req.headers.get("origin")), "Content-Type": "application/json" };
  const out = (b: unknown, status = 200) => new Response(JSON.stringify(b), { status, headers: h });
  if (req.method === "OPTIONS") return new Response("ok", { headers: h });
  if (req.method !== "POST") return out({ error: "method" }, 405);

  let b: Record<string, unknown>;
  try { b = await req.json(); } catch { return out({ error: "bad json" }, 400); }
  if (b.action === "notify") return out(await notify(req, b));
  if (s(b.company_url, 300)) return out({ ok: true }); // honeypot: pretend success

  const r = {
    name: s(b.name, 120), email: s(b.email, 200).toLowerCase(), business: s(b.business, 160), website: s(b.website, 300),
    business_type: s(b.business_type, 80), details: s(b.details, 5000), plan: s(b.plan, 40), budget: s(b.budget, 40),
    timeline: s(b.timeline, 40), heard: s(b.heard, 200),
    wants: Array.isArray(b.wants) ? b.wants.filter((w) => typeof w === "string").slice(0, 10).map((w) => (w as string).slice(0, 60)) : [],
  };
  if (!r.name || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(r.email) || r.details.length < 10) return out({ error: "missing fields" }, 400);

  const ip = (req.headers.get("x-forwarded-for") ?? "").split(",")[0].trim();
  const ip_hash = ip ? await sha(ip) : null;
  if (ip_hash) {
    const since = new Date(Date.now() - 3600_000).toISOString();
    const { count } = await db.from("developist_requests").select("id", { count: "exact", head: true }).eq("ip_hash", ip_hash).gte("created_at", since);
    if ((count ?? 0) >= 5) return out({ error: "too many requests, try again later" }, 429);
  }

  const { data, error } = await db.from("developist_requests").insert({ ...r, ip_hash }).select("id").single();
  if (error) { console.error(error); return out({ error: "save failed" }, 500); }

  const rk = Deno.env.get("RESEND_API_KEY");
  if (rk) {
    const rows: [string, string][] = [["Name", r.name], ["Email", r.email], ["Business", r.business], ["Website", r.website],
      ["Type", r.business_type], ["Wants", r.wants.join(", ")], ["Plan", r.plan], ["Budget", r.budget], ["Timeline", r.timeline], ["Heard from", r.heard]];
    const html = `<div style="font-family:Inter,Arial,sans-serif;color:#0B0B0B;background:#F4F0E8;padding:24px">
      <h2 style="font-family:Georgia,serif;font-weight:400;margin:0 0 14px">New app request</h2>
      <table style="border-collapse:collapse;font-size:14px">${rows.filter(([, v]) => v).map(([k, v]) =>
        `<tr><td style="padding:5px 16px 5px 0;color:#6E675E">${k}</td><td style="padding:5px 0">${esc(v)}</td></tr>`).join("")}</table>
      <p style="white-space:pre-wrap;font-size:14px;background:#fff;border:1px solid #E2DACD;border-radius:12px;padding:14px;margin-top:16px">${esc(r.details)}</p>
      <p style="font-size:13px;color:#6E675E">Review it in the requests app: https://thedevelopist.com/admin.html#${data.id}</p></div>`;
    const res = await fetch("https://api.resend.com/emails", {
      method: "POST", headers: { Authorization: `Bearer ${rk}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        from: Deno.env.get("NOTIFY_FROM") ?? "The Developist <hello@furelisepets.com>",
        to: [Deno.env.get("NOTIFY_TO") ?? "info@thedevelopist.com"], reply_to: r.email,
        subject: `New app request: ${r.business || r.name}`, html,
      }),
    });
    if (!res.ok) console.error("resend", res.status, await res.text());
  }
  return out({ ok: true });
});
