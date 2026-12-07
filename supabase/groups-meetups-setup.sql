-- ÁVORA: membros de grupos + treinos/encontros com confirmação de presença
-- Rode este arquivo inteiro no SQL Editor do Supabase (uma vez).

create table if not exists public.group_members (
  group_id uuid not null references public.activity_groups(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (group_id, user_id)
);
alter table public.group_members enable row level security;
grant select on public.group_members to anon, authenticated;
grant insert, delete on public.group_members to authenticated;
drop policy if exists "Public can read group members" on public.group_members;
drop policy if exists "Users can join groups" on public.group_members;
drop policy if exists "Users can leave groups" on public.group_members;
create policy "Public can read group members" on public.group_members
  for select to anon, authenticated using (true);
create policy "Users can join groups" on public.group_members
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "Users can leave groups" on public.group_members
  for delete to authenticated using ((select auth.uid()) = user_id);

create table if not exists public.meetups (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  group_id uuid references public.activity_groups(id) on delete set null,
  title text not null check (char_length(title) between 3 and 80),
  modality text not null check (modality in ('corrida','caminhada','ciclismo')),
  city text not null default '' check (char_length(city) <= 60),
  place text not null default '' check (char_length(place) <= 120),
  starts_at timestamptz not null,
  description text not null default '' check (char_length(description) <= 500),
  created_at timestamptz not null default now()
);
alter table public.meetups enable row level security;
grant select on public.meetups to anon, authenticated;
grant insert, update, delete on public.meetups to authenticated;
drop policy if exists "Public can read meetups" on public.meetups;
drop policy if exists "Users can create meetups" on public.meetups;
drop policy if exists "Owners can update meetups" on public.meetups;
drop policy if exists "Owners can delete meetups" on public.meetups;
create policy "Public can read meetups" on public.meetups
  for select to anon, authenticated using (true);
create policy "Users can create meetups" on public.meetups
  for insert to authenticated with check ((select auth.uid()) = owner_id);
create policy "Owners can update meetups" on public.meetups
  for update to authenticated using ((select auth.uid()) = owner_id)
  with check ((select auth.uid()) = owner_id);
create policy "Owners can delete meetups" on public.meetups
  for delete to authenticated using ((select auth.uid()) = owner_id);

create table if not exists public.meetup_rsvps (
  meetup_id uuid not null references public.meetups(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (meetup_id, user_id)
);
alter table public.meetup_rsvps enable row level security;
grant select on public.meetup_rsvps to anon, authenticated;
grant insert, delete on public.meetup_rsvps to authenticated;
drop policy if exists "Public can read meetup rsvps" on public.meetup_rsvps;
drop policy if exists "Users can rsvp" on public.meetup_rsvps;
drop policy if exists "Users can cancel rsvp" on public.meetup_rsvps;
create policy "Public can read meetup rsvps" on public.meetup_rsvps
  for select to anon, authenticated using (true);
create policy "Users can rsvp" on public.meetup_rsvps
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "Users can cancel rsvp" on public.meetup_rsvps
  for delete to authenticated using ((select auth.uid()) = user_id);

-- ADM: faz tudo que um usuário comum faz e ainda modera o conteúdo dos outros.
-- Usuário comum NÃO tem estas políticas: só mexe no que é dele.
-- Admin é quem tem app_metadata.role = 'admin' no Supabase Auth.

drop policy if exists "Admins can update all groups" on public.activity_groups;
drop policy if exists "Admins can delete all groups" on public.activity_groups;
create policy "Admins can update all groups" on public.activity_groups
  for update to authenticated
  using ((select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin')
  with check ((select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');
create policy "Admins can delete all groups" on public.activity_groups
  for delete to authenticated
  using ((select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

drop policy if exists "Admins can remove group members" on public.group_members;
create policy "Admins can remove group members" on public.group_members
  for delete to authenticated
  using ((select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

drop policy if exists "Admins can update all meetups" on public.meetups;
drop policy if exists "Admins can delete all meetups" on public.meetups;
create policy "Admins can update all meetups" on public.meetups
  for update to authenticated
  using ((select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin')
  with check ((select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');
create policy "Admins can delete all meetups" on public.meetups
  for delete to authenticated
  using ((select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

drop policy if exists "Admins can remove meetup rsvps" on public.meetup_rsvps;
create policy "Admins can remove meetup rsvps" on public.meetup_rsvps
  for delete to authenticated
  using ((select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');
