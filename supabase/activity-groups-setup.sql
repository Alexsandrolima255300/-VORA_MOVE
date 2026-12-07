-- ÁVORA: grupos de atividade (corrida, caminhada e ciclismo)
-- Reflete a tabela usada pelo site; rode no SQL Editor do Supabase se
-- a criação de grupos retornar erro de permissão.

create table if not exists public.activity_groups (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  name text not null check (char_length(name) between 3 and 80),
  modality text not null check (modality in ('corrida','caminhada','ciclismo')),
  city text not null default '' check (char_length(city) <= 60),
  description text not null default '' check (char_length(description) <= 800),
  is_public boolean not null default true,
  created_at timestamptz not null default now()
);

alter table public.activity_groups enable row level security;
grant select on public.activity_groups to anon, authenticated;
grant insert, update, delete on public.activity_groups to authenticated;

drop policy if exists "Public can read public groups" on public.activity_groups;
drop policy if exists "Owners can read their groups" on public.activity_groups;
drop policy if exists "Users can create their own groups" on public.activity_groups;
drop policy if exists "Owners can update their groups" on public.activity_groups;
drop policy if exists "Owners can delete their groups" on public.activity_groups;
drop policy if exists "Admins can read all groups" on public.activity_groups;

create policy "Public can read public groups"
on public.activity_groups for select to anon, authenticated
using (is_public = true);

create policy "Owners can read their groups"
on public.activity_groups for select to authenticated
using ((select auth.uid()) = owner_id);

create policy "Users can create their own groups"
on public.activity_groups for insert to authenticated
with check ((select auth.uid()) = owner_id);

create policy "Owners can update their groups"
on public.activity_groups for update to authenticated
using ((select auth.uid()) = owner_id)
with check ((select auth.uid()) = owner_id);

create policy "Owners can delete their groups"
on public.activity_groups for delete to authenticated
using ((select auth.uid()) = owner_id);

create policy "Admins can read all groups"
on public.activity_groups for select to authenticated
using ((select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');
