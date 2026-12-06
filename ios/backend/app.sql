-- The Developist iPhone app: push devices and account deletion. Run after developist.sql and portal.sql.
-- Additive only: nothing existing is changed.

create table if not exists public.developist_devices (
  token text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  email text,
  env text not null default 'production' check (env in ('development','production')),
  updated_at timestamptz not null default now()
);
alter table public.developist_devices enable row level security;
drop policy if exists "own devices" on public.developist_devices;
create policy "own devices" on public.developist_devices for select to authenticated using (user_id = auth.uid());

create or replace function public.developist_register_device(p_token text, p_env text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null or p_token !~ '^[0-9a-f]{64,200}$' then raise exception 'bad token'; end if;
  insert into public.developist_devices (token, user_id, email, env, updated_at)
  values (p_token, auth.uid(), public.developist_my_email(), case when p_env = 'development' then 'development' else 'production' end, now())
  on conflict (token) do update set user_id = excluded.user_id, email = excluded.email, env = excluded.env, updated_at = now();
end $$;
grant execute on function public.developist_register_device(text, text) to authenticated;

-- Account deletion (App Store guideline 5.1.1(v)), same pattern as recipist_delete_me: the sign-in is shared by all
-- Connie Apps, so this deletes what this person holds in The Developist, not the shared sign-in.
-- Devices go. Projects that never started (proposal) or are closed are detached from the email so the account
-- no longer opens them. Active projects stay as business records (signed agreement, payments), as the app explains.
create or replace function public.developist_delete_me() returns text
language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); mail text := public.developist_my_email();
begin
  if me is null then raise exception 'sign in first'; end if;
  delete from public.developist_devices where user_id = me;
  update public.developist_projects set client_email = 'deleted+' || left(id::text, 8) || '@thedevelopist.com'
   where lower(client_email) = mail and stage in ('proposal', 'closed');
  return 'ok';
end $$;
revoke all on function public.developist_delete_me() from public, anon;
revoke all on function public.developist_register_device(text, text) from public, anon;
grant execute on function public.developist_delete_me() to authenticated;
