-- The Developist for other studios (Dec 6, 2026). Run after teams.sql. Safe to run twice. NOT LIVE until Connie OKs it.
-- Every studio has its own branding, packages, prices, agreement, booking hours, staff and clients.
-- Today's data becomes "The Developist" house studio, so current clients and Connie see no change.
-- Studio staff only ever see their own studio's requests and projects. Clients see what's theirs, as before.

-- 1. Studios and their staff
create table if not exists public.developist_studios (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique check (slug ~ '^[a-z0-9][a-z0-9-]{2,39}$'),
  name text not null check (char_length(name) between 2 and 80),
  tagline text check (char_length(tagline) <= 160),
  accent text not null default '#0B0B0B' check (accent ~ '^#[0-9A-Fa-f]{6}$'),
  logo_path text check (char_length(logo_path) <= 300),
  reply_email text check (reply_email is null or reply_email ~ '^[^\s@]+@[^\s@]+\.[^\s@]+$'),
  website text check (char_length(website) <= 200),
  packages jsonb,          -- [{name, setup, monthly, from, timeline, blurb, includes[]}]; null = The Developist's defaults
  addons jsonb,            -- [{id, label, note, pct?, monthly?}]
  hourly integer check (hourly between 0 and 1000),
  agreement text check (char_length(agreement) <= 40000),
  availability jsonb,
  plan text not null default 'starter' check (plan in ('starter','studio','agency','house')),
  fee_bps integer not null default 200 check (fee_bps between 0 and 1000),   -- platform fee on client payments, in 1/100 of a percent
  stripe_account text,     -- Stripe Connect account id, set by the payments function only
  created_by text,
  created_at timestamptz not null default now()
);
alter table public.developist_studios enable row level security;

create table if not exists public.developist_studio_staff (
  id uuid primary key default gen_random_uuid(),
  studio_id uuid not null references public.developist_studios(id) on delete cascade,
  email text not null check (email ~ '^[^\s@]+@[^\s@]+\.[^\s@]+$'),
  name text check (char_length(name) <= 120),
  role text not null default 'developer' check (role in ('owner','developer')),
  created_at timestamptz not null default now()
);
create unique index if not exists developist_studio_staff_unique on public.developist_studio_staff (studio_id, lower(email));
create index if not exists developist_studio_staff_email on public.developist_studio_staff (lower(email));
alter table public.developist_studio_staff enable row level security;

-- The house studio (fixed id), staffed by today's admins.
insert into public.developist_studios (id, slug, name, tagline, reply_email, website, plan, fee_bps, created_by)
values ('00000000-0000-4000-8000-000000000001', 'thedevelopist', 'The Developist', 'Custom apps for small businesses',
        'info@thedevelopist.com', 'https://thedevelopist.com', 'house', 0, 'info@thedevelopist.com')
on conflict (id) do nothing;
insert into public.developist_studio_staff (studio_id, email, role)
select '00000000-0000-4000-8000-000000000001', lower(email), 'owner' from public.developist_admins
on conflict do nothing;
update public.developist_studios s set availability = st.availability
  from public.developist_settings st where st.id = 1 and s.id = '00000000-0000-4000-8000-000000000001' and s.availability is null;

-- 2. Every row belongs to a studio. Child rows take their project's or request's studio automatically.
do $$ declare t text; begin
  foreach t in array array['developist_requests','developist_projects','developist_tasks','developist_messages','developist_checkpoints',
                           'developist_changes','developist_charges','developist_meetings','developist_lead_messages','developist_members'] loop
    execute format('alter table public.%I add column if not exists studio_id uuid not null default ''00000000-0000-4000-8000-000000000001'' references public.developist_studios(id)', t);
    execute format('create index if not exists %I on public.%I (studio_id)', t || '_studio', t);
  end loop;
end $$;

create or replace function public.developist_fill_studio() returns trigger
language plpgsql security definer set search_path = public as $$
declare j jsonb := to_jsonb(new); s uuid;
begin
  if j ? 'project_id' and j->>'project_id' is not null then
    select studio_id into s from public.developist_projects where id = (j->>'project_id')::uuid;
  end if;
  if s is null and j ? 'request_id' and j->>'request_id' is not null then
    select studio_id into s from public.developist_requests where id = (j->>'request_id')::uuid;
  end if;
  if s is not null then new.studio_id := s; end if;
  return new;
end $$;

do $$ declare t text; begin
  foreach t in array array['developist_projects','developist_tasks','developist_messages','developist_checkpoints','developist_changes',
                           'developist_charges','developist_meetings','developist_lead_messages','developist_members'] loop
    execute format('drop trigger if exists developist_fill_studio on public.%I', t);
    execute format('create trigger developist_fill_studio before insert on public.%I for each row execute function public.developist_fill_studio()', t);
  end loop;
end $$;

-- 3. Who is who
create or replace function public.developist_is_staff(s uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.developist_studio_staff where studio_id = s and lower(email) = public.developist_my_email());
$$;
create or replace function public.developist_is_studio_owner(s uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.developist_studio_staff where studio_id = s and lower(email) = public.developist_my_email() and role = 'owner');
$$;
-- Kept for older app builds: "am I on The Developist's own team".
create or replace function public.is_developist_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select public.developist_is_staff('00000000-0000-4000-8000-000000000001')
      or exists (select 1 from public.developist_admins where lower(email) = lower(auth.jwt() ->> 'email'));
$$;

-- 4. Staff policies: each studio sees only its own rows (replaces the old all-or-nothing admin policies)
drop policy if exists "admins read" on public.developist_requests;
drop policy if exists "admins update" on public.developist_requests;
drop policy if exists "admins delete" on public.developist_requests;
do $$ declare t text; begin
  foreach t in array array['developist_requests','developist_projects','developist_tasks','developist_messages','developist_checkpoints',
                           'developist_changes','developist_charges','developist_meetings','developist_lead_messages','developist_members'] loop
    execute format('drop policy if exists "admin all" on public.%I', t);
    execute format('drop policy if exists "studio staff" on public.%I', t);
    execute format('create policy "studio staff" on public.%I for all to authenticated using (public.developist_is_staff(studio_id)) with check (public.developist_is_staff(studio_id))', t);
  end loop;
end $$;

-- Studios: staff read theirs, owners edit branding/prices (not plan, fee or Stripe), clients read the studios they work with.
drop policy if exists "staff read" on public.developist_studios;
create policy "staff read" on public.developist_studios for select to authenticated using (public.developist_is_staff(id));
drop policy if exists "client read" on public.developist_studios;
create policy "client read" on public.developist_studios for select to authenticated using (
  exists (select 1 from public.developist_projects p where p.studio_id = developist_studios.id and public.developist_owns(p.id))
  or exists (select 1 from public.developist_requests r where r.studio_id = developist_studios.id and lower(r.email) = public.developist_my_email()));
drop policy if exists "owner update" on public.developist_studios;
create policy "owner update" on public.developist_studios for update to authenticated
  using (public.developist_is_studio_owner(id)) with check (public.developist_is_studio_owner(id));
grant select, update (name, tagline, accent, logo_path, reply_email, website, packages, addons, hourly, agreement, availability)
  on public.developist_studios to authenticated;

drop policy if exists "staff read" on public.developist_studio_staff;
create policy "staff read" on public.developist_studio_staff for select to authenticated using (public.developist_is_staff(studio_id));
grant select on public.developist_studio_staff to authenticated;
revoke truncate, references, trigger on public.developist_studios, public.developist_studio_staff from authenticated, anon;
revoke all on public.developist_studios, public.developist_studio_staff from anon;

-- Files: studio staff see their own projects' files
drop policy if exists "developist files read" on storage.objects;
drop policy if exists "developist files write" on storage.objects;
create or replace function public.developist_staff_folder(f text) returns boolean
language plpgsql stable security definer set search_path = public as $$
begin
  if f is null or f !~ '^[0-9a-f-]{36}$' then return false; end if;
  return exists (select 1 from public.developist_projects p where p.id = f::uuid and public.developist_is_staff(p.studio_id));
end $$;
create policy "developist files read" on storage.objects for select to authenticated
  using (bucket_id = 'developist' and (public.developist_staff_folder((storage.foldername(name))[1]) or public.developist_owns_folder((storage.foldername(name))[1])));
create policy "developist files write" on storage.objects for insert to authenticated
  with check (bucket_id = 'developist' and (public.developist_staff_folder((storage.foldername(name))[1]) or public.developist_owns_folder((storage.foldername(name))[1])));

-- 5. Starting and running a studio
create or replace function public.developist_create_studio(n text, sl text) returns uuid
language plpgsql security definer set search_path = public as $$
declare me text := public.developist_my_email(); new_id uuid; owned int;
begin
  if me = '' then raise exception 'Sign in first'; end if;
  select count(*) into owned from public.developist_studio_staff where lower(email) = me and role = 'owner';
  if owned >= 3 then raise exception 'You can own up to 3 studios'; end if;
  if lower(trim(sl)) !~ '^[a-z0-9][a-z0-9-]{2,39}$' then raise exception 'Use 3 to 40 lowercase letters, numbers, or dashes'; end if;
  if exists (select 1 from public.developist_studios where slug = lower(trim(sl))) then raise exception 'That link is taken. Try another.'; end if;
  insert into public.developist_studios (slug, name, created_by) values (lower(trim(sl)), left(trim(n), 80), me) returning id into new_id;
  insert into public.developist_studio_staff (studio_id, email, role) values (new_id, me, 'owner');
  return new_id;
end $$;

create or replace function public.developist_invite_staff(s uuid, e text, n text default null, r text default 'developer') returns void
language plpgsql security definer set search_path = public as $$
declare cnt int; seats int;
begin
  if not public.developist_is_studio_owner(s) then raise exception 'Only a studio owner can add people'; end if;
  if r not in ('owner','developer') then raise exception 'Pick owner or developer'; end if;
  if coalesce(trim(e), '') !~ '^[^\s@]+@[^\s@]+\.[^\s@]+$' then raise exception 'Enter an email address'; end if;
  select case plan when 'starter' then 1 when 'studio' then 3 when 'agency' then 10 else 50 end into seats from public.developist_studios where id = s;
  select count(*) into cnt from public.developist_studio_staff where studio_id = s;
  if cnt >= seats and not exists (select 1 from public.developist_studio_staff where studio_id = s and lower(email) = lower(trim(e))) then
    raise exception 'Your plan has % seat%. Upgrade to add more.', seats, case when seats = 1 then '' else 's' end;
  end if;
  insert into public.developist_studio_staff (studio_id, email, name, role) values (s, lower(trim(e)), nullif(left(trim(coalesce(n, '')), 120), ''), r)
  on conflict (studio_id, lower(email)) do update set role = excluded.role, name = coalesce(excluded.name, developist_studio_staff.name);
end $$;

create or replace function public.developist_remove_staff(s uuid, e text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not (public.developist_is_studio_owner(s) or lower(trim(e)) = public.developist_my_email()) then raise exception 'Only a studio owner can remove people'; end if;
  if (select count(*) from public.developist_studio_staff where studio_id = s and role = 'owner' and lower(email) <> lower(trim(e))) = 0 then
    raise exception 'A studio needs at least one owner';
  end if;
  delete from public.developist_studio_staff where studio_id = s and lower(email) = lower(trim(e));
end $$;

-- The studios I work at (empty for clients).
create or replace function public.developist_my_studios() returns setof public.developist_studios
language sql stable security definer set search_path = public as $$
  select s.* from public.developist_studios s join public.developist_studio_staff t on t.studio_id = s.id
   where lower(t.email) = public.developist_my_email() order by s.created_at;
$$;

-- Public card for a studio's request page and invite link: branding and prices only.
create or replace function public.developist_studio_public(sl text)
returns table (id uuid, slug text, name text, tagline text, accent text, logo_path text, website text, packages jsonb, addons jsonb, hourly integer, plan text)
language sql stable security definer set search_path = public as $$
  select s.id, s.slug, s.name, s.tagline, s.accent, s.logo_path, s.website, s.packages, s.addons, s.hourly, s.plan
    from public.developist_studios s where s.slug = lower(trim(sl));
$$;

-- Starter plan: one active project at a time.
create or replace function public.developist_project_limit() returns trigger
language plpgsql security definer set search_path = public as $$
declare pl text; active int;
begin
  select plan into pl from public.developist_studios where id = new.studio_id;
  if pl = 'starter' then
    select count(*) into active from public.developist_projects where studio_id = new.studio_id and stage not in ('launched','closed');
    if active >= 1 then raise exception 'The free plan has one active project. Upgrade to Studio for unlimited projects.'; end if;
  end if;
  return new;
end $$;
drop trigger if exists developist_project_limit on public.developist_projects;
create trigger developist_project_limit before insert on public.developist_projects for each row execute function public.developist_project_limit();

-- 6. Booking uses the studio's own hours, and only that studio's calls count as busy.
create or replace function public.developist_studio_of(p uuid, r uuid) returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce((select studio_id from public.developist_projects where id = p), (select studio_id from public.developist_requests where id = r),
                  '00000000-0000-4000-8000-000000000001'::uuid);
$$;

create or replace function public.developist_busy_for(s uuid, from_ts timestamptz, to_ts timestamptz)
returns table (starts_at timestamptz, minutes integer)
language sql stable security definer set search_path = public as $$
  select m.starts_at, m.minutes from public.developist_meetings m
   where m.studio_id = s and m.status = 'confirmed' and m.starts_at < to_ts and m.starts_at + make_interval(mins => m.minutes) > from_ts
     and auth.uid() is not null;
$$;

create or replace function public.developist_book_call(p uuid, r uuid, starts timestamptz, mins integer, t text, pl text, rec boolean)
returns uuid language plpgsql security definer set search_path = public as $$
declare me text := public.developist_my_email(); who text; new_id uuid; upcoming int; a jsonb; s uuid;
begin
  if me = '' then raise exception 'Sign in first'; end if;
  if p is not null and not public.developist_owns(p) then raise exception 'Not your project'; end if;
  if r is not null and not public.developist_owns_request(r) then raise exception 'Not your request'; end if;
  if p is null and r is null then raise exception 'Pick a project or request'; end if;
  s := public.developist_studio_of(p, r);
  select coalesce(st.availability, (select availability from public.developist_settings where id = 1)) into a from public.developist_studios st where st.id = s;
  if starts < now() + make_interval(hours => coalesce((a->>'lead_hours')::int, 24)) then raise exception 'Pick a time a little further out'; end if;
  if starts > now() + make_interval(days => 7 * coalesce((a->>'weeks')::int, 3)) then raise exception 'That''s too far ahead'; end if;
  if mins not in (15, 30, 45, 60) then raise exception 'Pick 15, 30, 45 or 60 minutes'; end if;
  if pl not in ('facetime','phone','meet','in_person') then raise exception 'Pick how to meet'; end if;
  select count(*) into upcoming from public.developist_meetings where lower(client_email) = me and status = 'confirmed' and starts_at > now();
  if upcoming >= 3 then raise exception 'You already have 3 calls booked'; end if;
  if exists (select 1 from public.developist_meetings m where m.studio_id = s and m.status = 'confirmed'
             and m.starts_at < starts + make_interval(mins => mins) and m.starts_at + make_interval(mins => m.minutes) > starts) then
    raise exception 'That time was just taken. Pick another.';
  end if;
  select coalesce((select client_name from public.developist_projects where id = p), (select name from public.developist_requests where id = r)) into who;
  insert into public.developist_meetings (project_id, request_id, client_email, client_name, starts_at, minutes, topic, place, record_ok, studio_id)
  values (p, r, me, who, starts, mins, nullif(left(trim(coalesce(t, '')), 300), ''), pl, coalesce(rec, false), s)
  returning id into new_id;
  return new_id;
end $$;

-- Staff emails for a studio (the edge function only).
create or replace function public.developist_staff_emails(s uuid) returns setof text
language sql stable security definer set search_path = public as $$
  select lower(email) from public.developist_studio_staff where studio_id = s;
$$;

-- 7. Grants
revoke all on function public.developist_fill_studio(), public.developist_is_staff(uuid), public.developist_is_studio_owner(uuid),
  public.developist_staff_folder(text), public.developist_create_studio(text, text), public.developist_invite_staff(uuid, text, text, text),
  public.developist_remove_staff(uuid, text), public.developist_my_studios(), public.developist_studio_public(text),
  public.developist_project_limit(), public.developist_studio_of(uuid, uuid), public.developist_busy_for(uuid, timestamptz, timestamptz),
  public.developist_staff_emails(uuid) from public, anon;
grant execute on function public.developist_is_staff(uuid), public.developist_is_studio_owner(uuid), public.developist_create_studio(text, text),
  public.developist_invite_staff(uuid, text, text, text), public.developist_remove_staff(uuid, text), public.developist_my_studios(),
  public.developist_studio_public(text), public.developist_busy_for(uuid, timestamptz, timestamptz) to authenticated;
grant execute on function public.developist_studio_public(text) to anon;
grant execute on function public.developist_staff_emails(uuid) to service_role;

notify pgrst, 'reload schema';
