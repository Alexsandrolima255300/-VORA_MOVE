-- ÁVORA: perfil completo, privacidade por campo e histórico pessoal
-- O SQL abaixo reflete as alterações aplicadas ao projeto Supabase hpkbftyqqagqifcndtcl.

alter table public.profiles
  add column if not exists interests text[] not null default '{}',
  add column if not exists avatar_path text,
  add column if not exists visibility jsonb not null default '{"display_name":"private","bio":"private","city":"private","modalities":"private","interests":"private","avatar":"private","participation":"private","journey":"private"}'::jsonb;

alter table public.profiles
  drop constraint if exists profiles_visibility_object_check,
  add constraint profiles_visibility_object_check check (jsonb_typeof(visibility) = 'object');

update public.profiles
set visibility = visibility || '{"participation":"private","journey":"private"}'::jsonb
where not (visibility ? 'participation') or not (visibility ? 'journey');

drop policy if exists "Public can view profiles" on public.profiles;
drop policy if exists "Users can view their own profile" on public.profiles;
drop policy if exists "Admins can view all profiles" on public.profiles;

create policy "Users can view their own profile"
on public.profiles for select to authenticated
using ((select auth.uid()) = id);

create policy "Admins can view all profiles"
on public.profiles for select to authenticated
using ((select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

create table if not exists public.profile_activities (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  activity_type text not null check (activity_type in ('corrida','caminhada','ciclismo','outro')),
  title text not null check (char_length(title) between 2 and 80),
  activity_date date not null default current_date,
  distance_km numeric(7,2) check (distance_km is null or distance_km between 0 and 9999),
  duration_minutes integer check (duration_minutes is null or duration_minutes between 1 and 10080),
  notes text not null default '' check (char_length(notes) <= 300),
  created_at timestamptz not null default now()
);

alter table public.profile_activities enable row level security;
grant select, insert, update, delete on public.profile_activities to authenticated;

drop policy if exists "Users can view their own activities" on public.profile_activities;
drop policy if exists "Users can create their own activities" on public.profile_activities;
drop policy if exists "Users can update their own activities" on public.profile_activities;
drop policy if exists "Users can delete their own activities" on public.profile_activities;

create policy "Users can view their own activities"
on public.profile_activities for select to authenticated
using ((select auth.uid()) = user_id);
create policy "Users can create their own activities"
on public.profile_activities for insert to authenticated
with check ((select auth.uid()) = user_id);
create policy "Users can update their own activities"
on public.profile_activities for update to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);
create policy "Users can delete their own activities"
on public.profile_activities for delete to authenticated
using ((select auth.uid()) = user_id);

create or replace view public.profile_activity_summary
with (security_invoker = true)
as
select user_id,
       count(*)::integer as activities_count,
       coalesce(sum(distance_km),0)::numeric(10,2) as total_distance_km,
       coalesce(sum(duration_minutes),0)::integer as total_duration_minutes
from public.profile_activities
group by user_id;
grant select on public.profile_activity_summary to authenticated;

-- Projeção pública contém somente campos que o próprio membro decidiu publicar.
-- A tabela é separada do perfil privado para que o RLS não exponha colunas privadas.
create table if not exists public.public_profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  bio text,
  city text,
  modalities text[],
  interests text[],
  avatar_path text,
  public_posts_count integer,
  public_groups_count integer,
  activities_count integer,
  total_distance_km numeric(10,2),
  updated_at timestamptz not null default now()
);
alter table public.public_profiles enable row level security;
grant select on public.public_profiles to anon, authenticated;
grant insert, update, delete on public.public_profiles to authenticated;

drop policy if exists "Public can read published profile fields" on public.public_profiles;
drop policy if exists "Members can publish their own profile fields" on public.public_profiles;
drop policy if exists "Members can update their own public profile fields" on public.public_profiles;
drop policy if exists "Members can remove their own public profile fields" on public.public_profiles;

create policy "Public can read published profile fields"
on public.public_profiles for select to anon, authenticated
using (true);
create policy "Members can publish their own profile fields"
on public.public_profiles for insert to authenticated
with check ((select auth.uid()) = id);
create policy "Members can update their own public profile fields"
on public.public_profiles for update to authenticated
using ((select auth.uid()) = id)
with check ((select auth.uid()) = id);
create policy "Members can remove their own public profile fields"
on public.public_profiles for delete to authenticated
using ((select auth.uid()) = id);

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('avora-avatars', 'avora-avatars', false, 3145728, array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public = false, file_size_limit = 3145728,
allowed_mime_types = array['image/jpeg','image/png','image/webp'];

drop policy if exists "Members can read their own avatar" on storage.objects;
drop policy if exists "Members can read public avatars" on storage.objects;
drop policy if exists "Members can upload their own avatar" on storage.objects;
drop policy if exists "Members can update their own avatar" on storage.objects;
drop policy if exists "Members can delete their own avatar" on storage.objects;

create policy "Members can read their own avatar"
on storage.objects for select to authenticated
using (bucket_id = 'avora-avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "Members can read public avatars"
on storage.objects for select to anon, authenticated
using (bucket_id = 'avora-avatars' and exists (
  select 1 from public.public_profiles p
  where p.id::text = (storage.foldername(name))[1] and p.avatar_path = storage.objects.name
));

create policy "Members can upload their own avatar"
on storage.objects for insert to authenticated
with check (bucket_id = 'avora-avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "Members can update their own avatar"
on storage.objects for update to authenticated
using (bucket_id = 'avora-avatars' and (storage.foldername(name))[1] = (select auth.uid())::text)
with check (bucket_id = 'avora-avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "Members can delete their own avatar"
on storage.objects for delete to authenticated
using (bucket_id = 'avora-avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);
