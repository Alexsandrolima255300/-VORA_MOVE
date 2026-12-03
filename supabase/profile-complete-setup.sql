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

create or replace view public.public_profiles
with (security_barrier = true)
as
select
  p.id,
  case when p.visibility ->> 'display_name' = 'public' then p.display_name else null end as display_name,
  case when p.visibility ->> 'bio' = 'public' then p.bio else null end as bio,
  case when p.visibility ->> 'city' = 'public' then p.city else null end as city,
  case when p.visibility ->> 'modalities' = 'public' then p.modalities else null end as modalities,
  case when p.visibility ->> 'interests' = 'public' then p.interests else null end as interests,
  case when p.visibility ->> 'avatar' = 'public' then p.avatar_path else null end as avatar_path,
  case when p.visibility ->> 'participation' = 'public' then
    (select count(*)::integer from public.community_posts cp where cp.author_id = p.id and cp.status = 'approved' and cp.is_published = true)
    else null end as public_posts_count,
  case when p.visibility ->> 'participation' = 'public' then
    (select count(*)::integer from public.activity_groups ag where ag.owner_id = p.id and ag.is_public = true)
    else null end as public_groups_count,
  case when p.visibility ->> 'journey' = 'public' then
    (select count(*)::integer from public.profile_activities pa where pa.user_id = p.id)
    else null end as activities_count,
  case when p.visibility ->> 'journey' = 'public' then
    (select coalesce(sum(pa.distance_km),0)::numeric(10,2) from public.profile_activities pa where pa.user_id = p.id)
    else null end as total_distance_km
from public.profiles p
where
  p.visibility ->> 'display_name' = 'public'
  or p.visibility ->> 'bio' = 'public'
  or p.visibility ->> 'city' = 'public'
  or p.visibility ->> 'modalities' = 'public'
  or p.visibility ->> 'interests' = 'public'
  or p.visibility ->> 'avatar' = 'public'
  or p.visibility ->> 'participation' = 'public'
  or p.visibility ->> 'journey' = 'public';

grant select on public.public_profiles to anon, authenticated;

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
