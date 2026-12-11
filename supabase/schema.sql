-- Family Calendar schema (Supabase SQL Editor)
-- Safe to run again: policies/functions are recreated explicitly.

create extension if not exists pgcrypto;

create table if not exists public.families (
  id uuid primary key default gen_random_uuid(),
  name text not null default '우리 가족',
  created_by uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists public.family_members (
  family_id uuid not null references public.families(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  display_name text not null,
  role text not null default 'member' check (role in ('admin','member')),
  color text not null default '#3478db',
  created_at timestamptz not null default now(),
  primary key (family_id,user_id)
);

create table if not exists public.events (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.families(id) on delete cascade,
  created_by uuid not null references auth.users(id) on delete cascade,
  member_user_id uuid references auth.users(id) on delete set null,
  title text not null,
  description text,
  location text,
  starts_at timestamptz not null,
  ends_at timestamptz,
  all_day boolean not null default false,
  source text not null default 'app' check (source in ('app','google')),
  google_event_id text,
  google_calendar_id text,
  sync_status text not null default 'pending' check (sync_status in ('pending','synced','error','local_only')),
  updated_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  constraint events_google_identity_unique unique (family_id, google_calendar_id, google_event_id)
);

create table if not exists public.google_calendar_connections (
  user_id uuid primary key references auth.users(id) on delete cascade,
  google_email text,
  calendar_id text not null default 'primary',
  encrypted_refresh_token text,
  sync_token text,
  last_synced_at timestamptz,
  sync_error text,
  updated_at timestamptz not null default now()
);

-- SECURITY DEFINER helpers avoid recursive RLS checks on family_members.
create or replace function public.is_family_member(target_family uuid)
returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1 from public.family_members fm
    where fm.family_id = target_family and fm.user_id = auth.uid()
  );
$$;

create or replace function public.is_family_admin(target_family uuid)
returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1 from public.family_members fm
    where fm.family_id = target_family and fm.user_id = auth.uid() and fm.role = 'admin'
  );
$$;

-- Create a family and its first admin membership atomically.
create or replace function public.create_family(family_name text default '우리 가족', member_name text default '가족 관리자')
returns uuid
language plpgsql security definer
set search_path = public
as $$
declare new_family_id uuid;
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;
  insert into public.families(name, created_by)
  values (coalesce(nullif(trim(family_name), ''), '우리 가족'), auth.uid())
  returning id into new_family_id;

  insert into public.family_members(family_id, user_id, display_name, role)
  values (new_family_id, auth.uid(), coalesce(nullif(trim(member_name), ''), '가족 관리자'), 'admin');

  return new_family_id;
end;
$$;

grant execute on function public.create_family(text,text) to authenticated;

alter table public.families enable row level security;
alter table public.family_members enable row level security;
alter table public.events enable row level security;
alter table public.google_calendar_connections enable row level security;

drop policy if exists "members can read their families" on public.families;
drop policy if exists "authenticated users can create a family" on public.families;
drop policy if exists "members can read family membership" on public.family_members;
drop policy if exists "family admins can manage members" on public.family_members;
drop policy if exists "members can read events" on public.events;
drop policy if exists "members can create events" on public.events;
drop policy if exists "members can update events" on public.events;
drop policy if exists "members can delete events" on public.events;
drop policy if exists "users manage own Google connection" on public.google_calendar_connections;

create policy "members can read their families"
on public.families for select
using (public.is_family_member(id));

create policy "members can read family membership"
on public.family_members for select
using (public.is_family_member(family_id));

create policy "admins can add family members"
on public.family_members for insert
with check (public.is_family_admin(family_id));

create policy "admins can update family members"
on public.family_members for update
using (public.is_family_admin(family_id))
with check (public.is_family_admin(family_id));

create policy "admins can remove family members"
on public.family_members for delete
using (public.is_family_admin(family_id));

create policy "members can read events"
on public.events for select
using (public.is_family_member(family_id));

create policy "members can create events"
on public.events for insert
with check (public.is_family_member(family_id) and auth.uid() = created_by);

create policy "members can update events"
on public.events for update
using (public.is_family_member(family_id))
with check (public.is_family_member(family_id));

create policy "members can delete events"
on public.events for delete
using (public.is_family_member(family_id));

create policy "users manage own Google connection"
on public.google_calendar_connections for all
using (auth.uid() = user_id)
with check (auth.uid() = user_id);

-- Realtime: add events only if the publication exists and the table is not already included.
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (
       select 1 from pg_publication_tables
       where pubname = 'supabase_realtime'
         and schemaname = 'public'
         and tablename = 'events'
     ) then
    alter publication supabase_realtime add table public.events;
  end if;
end
$$;
