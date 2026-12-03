-- ÁVORA: moderação de histórias da comunidade
-- Aplicado ao projeto Supabase hpkbftyqqagqifcndtcl em 03/12/2026.
-- Administradores precisam receber app_metadata.role = 'admin' por um canal confiável.

alter table public.community_posts
  add column if not exists title text not null default 'Minha história',
  add column if not exists author_name text not null default 'Participante',
  add column if not exists image_path text,
  add column if not exists status text not null default 'pending';

alter table public.community_posts alter column is_published set default false;

update public.community_posts
set status = case when is_published then 'approved' else 'pending' end
where status = 'pending';

alter table public.community_posts
  drop constraint if exists community_posts_title_length,
  add constraint community_posts_title_length check (char_length(title) between 3 and 90),
  drop constraint if exists community_posts_author_name_length,
  add constraint community_posts_author_name_length check (char_length(author_name) between 1 and 80),
  drop constraint if exists community_posts_status_check,
  add constraint community_posts_status_check check (status in ('pending','approved','rejected'));

drop policy if exists "Authors can update their own posts" on public.community_posts;
drop policy if exists "Authors can delete their own posts" on public.community_posts;
drop policy if exists "Public can read published posts" on public.community_posts;
drop policy if exists "Users can create their own posts" on public.community_posts;
drop policy if exists "Story authors can read their own submissions" on public.community_posts;
drop policy if exists "Admins can read all community stories" on public.community_posts;
drop policy if exists "Admins can moderate community stories" on public.community_posts;
drop policy if exists "Public can read approved community stories" on public.community_posts;
drop policy if exists "Admins can delete community stories" on public.community_posts;

create policy "Public can read approved community stories"
on public.community_posts for select to anon, authenticated
using (status = 'approved' and is_published = true);

create policy "Story authors can read their own submissions"
on public.community_posts for select to authenticated
using ((select auth.uid()) = author_id);

create policy "Admins can read all community stories"
on public.community_posts for select to authenticated
using ((select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

create policy "Users can submit stories for review"
on public.community_posts for insert to authenticated
with check (
  (select auth.uid()) = author_id
  and status = 'pending'
  and is_published = false
);

create policy "Admins can moderate community stories"
on public.community_posts for update to authenticated
using ((select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin')
with check ((select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

create policy "Admins can delete community stories"
on public.community_posts for delete to authenticated
using ((select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('avora-stories', 'avora-stories', false, 5242880, array['image/jpeg','image/png','image/webp'])
on conflict (id) do update
set public = false,
    file_size_limit = 5242880,
    allowed_mime_types = array['image/jpeg','image/png','image/webp'];

drop policy if exists "Story owners can upload their photos" on storage.objects;
drop policy if exists "Story photos can be viewed by owners admins and public after approval" on storage.objects;
drop policy if exists "Story owners can delete their own photos" on storage.objects;

create policy "Story owners can upload their photos"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'avora-stories'
  and (storage.foldername(name))[1] = (select auth.uid())::text
  and lower(storage.extension(name)) in ('jpg','jpeg','png','webp')
);

create policy "Story photos can be viewed by owners admins and public after approval"
on storage.objects for select to anon, authenticated
using (
  bucket_id = 'avora-stories'
  and (
    (storage.foldername(name))[1] = (select auth.uid())::text
    or (select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin'
    or exists (
      select 1 from public.community_posts p
      where p.image_path = storage.objects.name
        and p.status = 'approved'
        and p.is_published = true
    )
  )
);

create policy "Story owners can delete their own photos"
on storage.objects for delete to authenticated
using (
  bucket_id = 'avora-stories'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);
