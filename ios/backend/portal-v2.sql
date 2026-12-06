-- The Developist portal v2 (Dec 6, 2026): checkpoints and approvals, change requests and plan changes,
-- extra charges, calls and meeting notes, studio availability, handoff, and lead chat.
-- Run after developist.sql, portal.sql and app.sql. Safe to run twice.
-- Note: this project's default privileges give signed-in users no table access, so every table below is granted explicitly.

-- 1. Project fields for deadlines, plan and handoff
alter table public.developist_projects
  add column if not exists start_date date,
  add column if not exists due_date date,
  add column if not exists rush boolean not null default false,
  add column if not exists plan_status text not null default 'none',
  add column if not exists plan_ends_on date,
  add column if not exists minimum_until date,
  add column if not exists tweak_minutes integer,
  add column if not exists handoff jsonb not null default '{}'::jsonb,
  add column if not exists handoff_done_at timestamptz,
  add column if not exists warranty_until date;
do $$ begin
  alter table public.developist_projects add constraint developist_projects_plan_status
    check (plan_status in ('none','active','cancel_requested','canceled','paused'));
exception when duplicate_object then null; end $$;

-- 2. Checkpoints: milestones the client sees, with images or a test build, and Approve / Request changes
create table if not exists public.developist_checkpoints (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references public.developist_projects(id) on delete cascade,
  created_at timestamptz not null default now(),
  sort integer not null default 0,
  kind text not null default 'other' check (kind in ('design','build','testflight','review','launch','other')),
  title text not null check (char_length(title) between 1 and 160),
  detail text check (char_length(detail) <= 4000),
  images text[] not null default '{}',
  build_link text check (build_link is null or build_link ~ '^https://'),
  due_date date,
  status text not null default 'upcoming' check (status in ('upcoming','needs_review','approved','changes','done')),
  sent_at timestamptz,
  decided_at timestamptz,
  decided_by text,
  client_note text check (char_length(client_note) <= 4000)
);
create index if not exists developist_checkpoints_project on public.developist_checkpoints (project_id, sort);

-- 3. Change requests: extra features or screens, plan changes, cancellations
create table if not exists public.developist_changes (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references public.developist_projects(id) on delete cascade,
  created_at timestamptz not null default now(),
  kind text not null default 'feature' check (kind in ('feature','screen','tweak','plan','cancel','other')),
  title text not null check (char_length(title) between 1 and 160),
  detail text check (char_length(detail) <= 4000),
  size text check (size in ('small','medium','large','custom')),
  price integer check (price >= 0),
  monthly integer check (monthly >= 0),
  plan_name text,
  days integer check (days between 0 and 365),
  status text not null default 'requested' check (status in ('requested','quoted','approved','declined','done','withdrawn')),
  requested_by text,
  quoted_at timestamptz,
  decided_at timestamptz
);
create index if not exists developist_changes_project on public.developist_changes (project_id, created_at desc);

-- 4. Extra charges beyond deposit / final / monthly: approved extras, revenue share, other
create table if not exists public.developist_charges (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references public.developist_projects(id) on delete cascade,
  created_at timestamptz not null default now(),
  kind text not null default 'extra' check (kind in ('extra','milestone','share','other')),
  label text not null check (char_length(label) between 1 and 160),
  unlocks text check (char_length(unlocks) <= 300),
  amount integer not null check (amount >= 0),
  due_date date,
  link text check (link is null or link ~ '^https://'),
  paid_at timestamptz,
  change_id uuid references public.developist_changes(id) on delete set null
);
create index if not exists developist_charges_project on public.developist_charges (project_id, created_at);

-- 5. Calls and meeting notes
create table if not exists public.developist_meetings (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  project_id uuid references public.developist_projects(id) on delete cascade,
  request_id uuid references public.developist_requests(id) on delete cascade,
  client_email text not null,
  client_name text,
  starts_at timestamptz not null,
  minutes integer not null default 30 check (minutes between 15 and 120),
  topic text check (char_length(topic) <= 300),
  place text not null default 'facetime' check (place in ('facetime','phone','meet','in_person')),
  link text check (link is null or link ~ '^https://'),
  status text not null default 'confirmed' check (status in ('confirmed','done','canceled')),
  record_ok boolean not null default false,
  consent_at timestamptz,
  transcript text check (char_length(transcript) <= 200000),
  summary text check (char_length(summary) <= 8000),
  decisions text check (char_length(decisions) <= 8000),
  actions text check (char_length(actions) <= 8000),
  notes text check (char_length(notes) <= 20000),
  shared_at timestamptz
);
create index if not exists developist_meetings_when on public.developist_meetings (starts_at);
create index if not exists developist_meetings_email on public.developist_meetings (lower(client_email));

-- 6. Studio settings: when clients can book calls
create table if not exists public.developist_settings (
  id integer primary key default 1 check (id = 1),
  availability jsonb not null default '{"days":[2,3,4],"start":"10:00","end":"16:00","slot":30,"tz":"America/New_York","lead_hours":24,"weeks":3}'::jsonb,
  updated_at timestamptz not null default now()
);
insert into public.developist_settings (id) values (1) on conflict do nothing;

-- 7. Lead chat: someone who sent a request can talk with the studio before there's a project
create table if not exists public.developist_lead_messages (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references public.developist_requests(id) on delete cascade,
  created_at timestamptz not null default now(),
  from_studio boolean not null default false,
  sender_email text,
  body text not null check (char_length(body) between 1 and 8000)
);
create index if not exists developist_lead_messages_req on public.developist_lead_messages (request_id, created_at);

create or replace function public.developist_owns_request(r uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.developist_requests where id = r and lower(email) = public.developist_my_email());
$$;

-- RLS
alter table public.developist_checkpoints enable row level security;
alter table public.developist_changes enable row level security;
alter table public.developist_charges enable row level security;
alter table public.developist_meetings enable row level security;
alter table public.developist_settings enable row level security;
alter table public.developist_lead_messages enable row level security;

do $$ declare t text; begin
  foreach t in array array['developist_checkpoints','developist_changes','developist_charges','developist_meetings','developist_settings','developist_lead_messages'] loop
    execute format('drop policy if exists "admin all" on public.%I', t);
    execute format('create policy "admin all" on public.%I for all to authenticated using (public.is_developist_admin()) with check (public.is_developist_admin())', t);
  end loop;
end $$;

drop policy if exists "client read" on public.developist_checkpoints;
create policy "client read" on public.developist_checkpoints for select to authenticated
  using (public.developist_owns(project_id));
drop policy if exists "client read" on public.developist_changes;
create policy "client read" on public.developist_changes for select to authenticated using (public.developist_owns(project_id));
drop policy if exists "client read" on public.developist_charges;
create policy "client read" on public.developist_charges for select to authenticated using (public.developist_owns(project_id));
drop policy if exists "client read" on public.developist_meetings;
create policy "client read" on public.developist_meetings for select to authenticated using (lower(client_email) = public.developist_my_email());
drop policy if exists "anyone signed in reads" on public.developist_settings;
create policy "anyone signed in reads" on public.developist_settings for select to authenticated using (true);
drop policy if exists "client read" on public.developist_lead_messages;
drop policy if exists "client write" on public.developist_lead_messages;
create policy "client read" on public.developist_lead_messages for select to authenticated using (public.developist_owns_request(request_id));
create policy "client write" on public.developist_lead_messages for insert to authenticated
  with check (public.developist_owns_request(request_id) and from_studio = false and lower(sender_email) = public.developist_my_email());

-- People who sent a request can see it (quote included) once signed in with the same email.
drop policy if exists "sender read" on public.developist_requests;
create policy "sender read" on public.developist_requests for select to authenticated using (lower(email) = public.developist_my_email());

grant select, insert, update, delete on public.developist_checkpoints, public.developist_changes, public.developist_charges,
  public.developist_meetings, public.developist_lead_messages to authenticated;
grant select, update on public.developist_settings to authenticated;

-- Client actions (security definer, so clients never edit prices, links or other people's rows)

create or replace function public.developist_decide_checkpoint(c uuid, approve boolean, note text default null) returns void
language plpgsql security definer set search_path = public as $$
declare cp public.developist_checkpoints;
begin
  select * into cp from public.developist_checkpoints where id = c;
  if cp.id is null or not public.developist_owns(cp.project_id) then raise exception 'Not your project'; end if;
  if cp.status <> 'needs_review' then raise exception 'This checkpoint isn''t waiting for review'; end if;
  if not approve and coalesce(trim(note), '') = '' then raise exception 'Tell us what to change'; end if;
  update public.developist_checkpoints
     set status = case when approve then 'approved' else 'changes' end, decided_at = now(),
         decided_by = public.developist_my_email(), client_note = nullif(left(trim(coalesce(note, '')), 4000), '')
   where id = c;
end $$;

create or replace function public.developist_request_change(p uuid, k text, t text, d text default null, plan text default null) returns uuid
language plpgsql security definer set search_path = public as $$
declare pr public.developist_projects; new_id uuid; open_count int; next_bill date; ends date;
begin
  select * into pr from public.developist_projects where id = p;
  if pr.id is null or not public.developist_owns(p) then raise exception 'Not your project'; end if;
  if k not in ('feature','screen','tweak','plan','cancel','other') then raise exception 'Unknown request type'; end if;
  if coalesce(trim(t), '') = '' then raise exception 'Add a short title'; end if;
  select count(*) into open_count from public.developist_changes where project_id = p and status in ('requested','quoted');
  if open_count >= 20 then raise exception 'You have 20 open requests. We''ll get through those first.'; end if;
  if k = 'cancel' then
    if pr.plan_status <> 'active' then raise exception 'There''s no active plan to cancel'; end if;
    next_bill := (date_trunc('month', current_date)::date + (extract(day from coalesce(pr.monthly_started_at, now()))::int - 1));
    if next_bill <= current_date then next_bill := (next_bill + interval '1 month')::date; end if;
    ends := greatest(next_bill, coalesce(pr.minimum_until, current_date));
    update public.developist_projects set plan_status = 'cancel_requested', plan_ends_on = ends where id = p;
  end if;
  insert into public.developist_changes (project_id, kind, title, detail, plan_name, requested_by, status)
  values (p, k, left(trim(t), 160), nullif(left(trim(coalesce(d, '')), 4000), ''), plan, public.developist_my_email(),
          case when k = 'cancel' then 'approved' else 'requested' end)
  returning id into new_id;
  return new_id;
end $$;

create or replace function public.developist_keep_plan(p uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.developist_owns(p) then raise exception 'Not your project'; end if;
  update public.developist_projects set plan_status = 'active', plan_ends_on = null where id = p and plan_status = 'cancel_requested';
  update public.developist_changes set status = 'withdrawn', decided_at = now() where project_id = p and kind = 'cancel' and status = 'approved';
end $$;

create or replace function public.developist_decide_change(c uuid, approve boolean) returns void
language plpgsql security definer set search_path = public as $$
declare ch public.developist_changes;
begin
  select * into ch from public.developist_changes where id = c;
  if ch.id is null or not public.developist_owns(ch.project_id) then raise exception 'Not your project'; end if;
  if ch.status <> 'quoted' then raise exception 'This request has no price to approve yet'; end if;
  update public.developist_changes set status = case when approve then 'approved' else 'declined' end, decided_at = now() where id = c;
  if approve and coalesce(ch.price, 0) > 0 then
    insert into public.developist_charges (project_id, kind, label, unlocks, amount, due_date, change_id)
    values (ch.project_id, 'extra', 'Extra: ' || ch.title, 'Pays for: ' || ch.title, ch.price, current_date + 7, ch.id);
  end if;
  if approve and ch.kind = 'plan' and ch.monthly is not null then
    update public.developist_projects set quote_monthly = ch.monthly, package = coalesce(ch.plan_name, package) where id = ch.project_id;
  end if;
end $$;

-- Busy times only (no names), so clients can see open slots.
create or replace function public.developist_busy(from_ts timestamptz, to_ts timestamptz)
returns table (starts_at timestamptz, minutes integer)
language sql stable security definer set search_path = public as $$
  select m.starts_at, m.minutes from public.developist_meetings m
   where m.status = 'confirmed' and m.starts_at < to_ts and m.starts_at + make_interval(mins => m.minutes) > from_ts
     and auth.uid() is not null;
$$;

create or replace function public.developist_book_call(p uuid, r uuid, starts timestamptz, mins integer, t text, pl text, rec boolean)
returns uuid language plpgsql security definer set search_path = public as $$
declare me text := public.developist_my_email(); who text; new_id uuid; upcoming int; a jsonb;
begin
  if me = '' then raise exception 'Sign in first'; end if;
  if p is not null and not public.developist_owns(p) then raise exception 'Not your project'; end if;
  if r is not null and not public.developist_owns_request(r) then raise exception 'Not your request'; end if;
  if p is null and r is null then raise exception 'Pick a project or request'; end if;
  select availability into a from public.developist_settings where id = 1;
  if starts < now() + make_interval(hours => coalesce((a->>'lead_hours')::int, 24)) then raise exception 'Pick a time a little further out'; end if;
  if starts > now() + make_interval(days => 7 * coalesce((a->>'weeks')::int, 3)) then raise exception 'That''s too far ahead'; end if;
  if mins not in (15, 30, 45, 60) then raise exception 'Pick 15, 30, 45 or 60 minutes'; end if;
  if pl not in ('facetime','phone','meet','in_person') then raise exception 'Pick how to meet'; end if;
  select count(*) into upcoming from public.developist_meetings where lower(client_email) = me and status = 'confirmed' and starts_at > now();
  if upcoming >= 3 then raise exception 'You already have 3 calls booked'; end if;
  if exists (select 1 from public.developist_meetings m where m.status = 'confirmed'
             and m.starts_at < starts + make_interval(mins => mins) and m.starts_at + make_interval(mins => m.minutes) > starts) then
    raise exception 'That time was just taken. Pick another.';
  end if;
  select coalesce((select client_name from public.developist_projects where id = p), (select name from public.developist_requests where id = r)) into who;
  insert into public.developist_meetings (project_id, request_id, client_email, client_name, starts_at, minutes, topic, place, record_ok)
  values (p, r, me, who, starts, mins, nullif(left(trim(coalesce(t, '')), 300), ''), pl, coalesce(rec, false))
  returning id into new_id;
  return new_id;
end $$;

create or replace function public.developist_cancel_call(m uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  update public.developist_meetings set status = 'canceled'
   where id = m and lower(client_email) = public.developist_my_email() and status = 'confirmed' and starts_at > now();
  if not found then raise exception 'Couldn''t cancel that call'; end if;
end $$;

-- Push: device tokens for a list of emails (the edge function only)
create or replace function public.developist_tokens_for(emails text[]) returns table (token text, env text)
language sql stable security definer set search_path = public as $$
  select d.token, d.env from public.developist_devices d where lower(d.email) = any (select lower(e) from unnest(emails) e);
$$;

revoke all on function public.developist_decide_checkpoint(uuid, boolean, text), public.developist_request_change(uuid, text, text, text, text),
  public.developist_keep_plan(uuid), public.developist_decide_change(uuid, boolean), public.developist_busy(timestamptz, timestamptz),
  public.developist_book_call(uuid, uuid, timestamptz, integer, text, text, boolean), public.developist_cancel_call(uuid),
  public.developist_owns_request(uuid), public.developist_tokens_for(text[]) from public, anon;
grant execute on function public.developist_decide_checkpoint(uuid, boolean, text), public.developist_request_change(uuid, text, text, text, text),
  public.developist_keep_plan(uuid), public.developist_decide_change(uuid, boolean), public.developist_busy(timestamptz, timestamptz),
  public.developist_book_call(uuid, uuid, timestamptz, integer, text, text, boolean), public.developist_cancel_call(uuid),
  public.developist_owns_request(uuid) to authenticated;
revoke all on function public.developist_tokens_for(text[]) from authenticated;
grant execute on function public.developist_tokens_for(text[]) to service_role;
