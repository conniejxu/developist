-- The Developist: client teams and "how do you like to talk" (Dec 6, 2026). Run after portal-v2.sql. Safe to run twice.
-- 1. A project can have teammates (owner or staff). The project's client_email is always an owner.
--    Owners approve checkpoints and prices, sign, change or cancel the plan, and invite people.
--    Staff can see everything, message, upload files, tick their checklist, request features, and book calls.
-- 2. Requests and projects remember whether the client prefers messages only, calls, or either.

create table if not exists public.developist_members (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references public.developist_projects(id) on delete cascade,
  email text not null check (email ~ '^[^\s@]+@[^\s@]+\.[^\s@]+$' and char_length(email) <= 200),
  name text check (char_length(name) <= 120),
  role text not null default 'staff' check (role in ('owner','staff')),
  invited_by text,
  created_at timestamptz not null default now()
);
create unique index if not exists developist_members_unique on public.developist_members (project_id, lower(email));
create index if not exists developist_members_email on public.developist_members (lower(email));
alter table public.developist_members enable row level security;

alter table public.developist_requests add column if not exists talk text;
alter table public.developist_projects add column if not exists talk text;
do $$ begin
  alter table public.developist_requests add constraint developist_requests_talk check (talk is null or talk in ('messages','calls','either'));
exception when duplicate_object then null; end $$;
do $$ begin
  alter table public.developist_projects add constraint developist_projects_talk check (talk is null or talk in ('messages','calls','either'));
exception when duplicate_object then null; end $$;

-- Who can see a project: the main client or any teammate.
create or replace function public.developist_owns(p uuid) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.developist_projects where id = p and lower(client_email) = public.developist_my_email())
      or exists (select 1 from public.developist_members where project_id = p and lower(email) = public.developist_my_email());
$$;

-- Who can approve, sign, and change the plan: the main client or an owner teammate.
create or replace function public.developist_is_owner(p uuid) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.developist_projects where id = p and lower(client_email) = public.developist_my_email())
      or exists (select 1 from public.developist_members where project_id = p and lower(email) = public.developist_my_email() and role = 'owner');
$$;

drop policy if exists "admin all" on public.developist_members;
create policy "admin all" on public.developist_members for all to authenticated using (public.is_developist_admin()) with check (public.is_developist_admin());
drop policy if exists "team read" on public.developist_members;
create policy "team read" on public.developist_members for select to authenticated using (public.developist_owns(project_id));
grant select, insert, update, delete on public.developist_members to authenticated;

drop policy if exists "client read" on public.developist_projects;
create policy "client read" on public.developist_projects for select to authenticated using (public.developist_owns(id));
drop policy if exists "client read" on public.developist_meetings;
create policy "client read" on public.developist_meetings for select to authenticated
  using (lower(client_email) = public.developist_my_email() or (project_id is not null and public.developist_owns(project_id)));

-- Team management (owners only)
create or replace function public.developist_invite_member(p uuid, e text, n text default null, r text default 'staff') returns void
language plpgsql security definer set search_path = public as $$
declare cnt int;
begin
  if not public.developist_is_owner(p) then raise exception 'Only an owner can invite people'; end if;
  if r not in ('owner','staff') then raise exception 'Pick owner or staff'; end if;
  if coalesce(trim(e), '') !~ '^[^\s@]+@[^\s@]+\.[^\s@]+$' then raise exception 'Enter an email address'; end if;
  select count(*) into cnt from public.developist_members where project_id = p;
  if cnt >= 10 then raise exception 'A project can have up to 10 teammates'; end if;
  if exists (select 1 from public.developist_projects where id = p and lower(client_email) = lower(trim(e))) then raise exception 'They already own this project'; end if;
  insert into public.developist_members (project_id, email, name, role, invited_by)
  values (p, lower(trim(e)), nullif(left(trim(coalesce(n, '')), 120), ''), r, public.developist_my_email())
  on conflict (project_id, lower(email)) do update set role = excluded.role, name = coalesce(excluded.name, developist_members.name);
end $$;

create or replace function public.developist_remove_member(p uuid, e text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not (public.developist_is_owner(p) or lower(trim(e)) = public.developist_my_email()) then raise exception 'Only an owner can remove people'; end if;
  delete from public.developist_members where project_id = p and lower(email) = lower(trim(e));
end $$;

create or replace function public.developist_set_talk(p uuid, t text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.developist_owns(p) then raise exception 'Not your project'; end if;
  if t not in ('messages','calls','either') then raise exception 'Pick messages, calls, or either'; end if;
  update public.developist_projects set talk = t where id = p;
end $$;

-- Owner-only versions of the approval actions (same as portal.sql / portal-v2.sql, with the owner check).
create or replace function public.developist_sign_agreement(p uuid, signed_name text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.developist_is_owner(p) then raise exception 'Only an owner can sign'; end if;
  if char_length(trim(signed_name)) < 2 then raise exception 'type your full name'; end if;
  update public.developist_projects
     set agreement_signed_name = trim(signed_name), agreement_signed_at = now(),
         stage = case when stage in ('proposal','agreement') then 'deposit' else stage end
   where id = p and agreement_signed_at is null and agreement_text is not null;
end $$;

create or replace function public.developist_decide_checkpoint(c uuid, approve boolean, note text default null) returns void
language plpgsql security definer set search_path = public as $$
declare cp public.developist_checkpoints;
begin
  select * into cp from public.developist_checkpoints where id = c;
  if cp.id is null or not public.developist_owns(cp.project_id) then raise exception 'Not your project'; end if;
  if not public.developist_is_owner(cp.project_id) then raise exception 'Only an owner can approve. Ask an owner on your team.'; end if;
  if cp.status <> 'needs_review' then raise exception 'This checkpoint isn''t waiting for review'; end if;
  if not approve and coalesce(trim(note), '') = '' then raise exception 'Tell us what to change'; end if;
  update public.developist_checkpoints
     set status = case when approve then 'approved' else 'changes' end, decided_at = now(),
         decided_by = public.developist_my_email(), client_note = nullif(left(trim(coalesce(note, '')), 4000), '')
   where id = c;
end $$;

create or replace function public.developist_decide_change(c uuid, approve boolean) returns void
language plpgsql security definer set search_path = public as $$
declare ch public.developist_changes;
begin
  select * into ch from public.developist_changes where id = c;
  if ch.id is null or not public.developist_owns(ch.project_id) then raise exception 'Not your project'; end if;
  if not public.developist_is_owner(ch.project_id) then raise exception 'Only an owner can approve a price. Ask an owner on your team.'; end if;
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

create or replace function public.developist_keep_plan(p uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.developist_is_owner(p) then raise exception 'Only an owner can change the plan'; end if;
  update public.developist_projects set plan_status = 'active', plan_ends_on = null where id = p and plan_status = 'cancel_requested';
  update public.developist_changes set status = 'withdrawn', decided_at = now() where project_id = p and kind = 'cancel' and status = 'approved';
end $$;

create or replace function public.developist_request_change(p uuid, k text, t text, d text default null, plan text default null) returns uuid
language plpgsql security definer set search_path = public as $$
declare pr public.developist_projects; new_id uuid; open_count int; next_bill date; ends date;
begin
  select * into pr from public.developist_projects where id = p;
  if pr.id is null or not public.developist_owns(p) then raise exception 'Not your project'; end if;
  if k in ('plan','cancel') and not public.developist_is_owner(p) then raise exception 'Only an owner can change or cancel the plan'; end if;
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

-- Emails to notify for a project: the main client and every teammate (edge function only).
create or replace function public.developist_team_emails(p uuid) returns setof text
language sql stable security definer set search_path = public as $$
  select lower(client_email) from public.developist_projects where id = p
  union select lower(email) from public.developist_members where project_id = p;
$$;

revoke all on function public.developist_is_owner(uuid), public.developist_invite_member(uuid, text, text, text),
  public.developist_remove_member(uuid, text), public.developist_set_talk(uuid, text), public.developist_team_emails(uuid) from public, anon;
grant execute on function public.developist_is_owner(uuid), public.developist_invite_member(uuid, text, text, text),
  public.developist_remove_member(uuid, text), public.developist_set_talk(uuid, text) to authenticated;
revoke all on function public.developist_team_emails(uuid) from authenticated;
grant execute on function public.developist_team_emails(uuid) to service_role;
