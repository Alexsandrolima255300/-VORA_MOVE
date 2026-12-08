-- Medição de visitas do ÁVORA (sem serviço pago, sem dados pessoais).
-- Rode este SQL uma vez no Supabase (SQL Editor) para ativar.
-- Enquanto a tabela não existir, o site funciona normalmente e o
-- registro de visitas simplesmente não grava nada.
-- Guarda só: página, origem (domínio de onde veio ou utm_source),
-- utm_medium/utm_campaign resumidos, tipo de dispositivo e data.
-- Sem IP, sem cookie, sem identificador de pessoa.
-- Qualquer visitante pode inserir (com limites e valores fechados);
-- só admin (app_metadata.role = 'admin') pode ler ou apagar.

create table if not exists public.page_views (
  id bigint generated always as identity primary key,
  page text not null check (page in ('/', '/eventos', '/comunidade', '/perfil', '/evolucao')),
  source text not null default 'direto' check (char_length(source) <= 80),
  utm_medium text check (char_length(utm_medium) <= 60),
  utm_campaign text check (char_length(utm_campaign) <= 80),
  device text not null default 'desktop' check (device in ('celular', 'tablet', 'desktop')),
  created_at timestamptz not null default now()
);

create index if not exists page_views_created_at_idx
  on public.page_views (created_at desc);

alter table public.page_views enable row level security;

drop policy if exists "page_views_insert_public" on public.page_views;
create policy "page_views_insert_public"
  on public.page_views
  for insert
  to anon, authenticated
  with check (
    page in ('/', '/eventos', '/comunidade', '/perfil', '/evolucao')
    and char_length(source) <= 80
    and (utm_medium is null or char_length(utm_medium) <= 60)
    and (utm_campaign is null or char_length(utm_campaign) <= 80)
    and device in ('celular', 'tablet', 'desktop')
  );

drop policy if exists "page_views_select_admin" on public.page_views;
create policy "page_views_select_admin"
  on public.page_views
  for select
  to authenticated
  using ((select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

drop policy if exists "page_views_delete_admin" on public.page_views;
create policy "page_views_delete_admin"
  on public.page_views
  for delete
  to authenticated
  using ((select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

-- Limpeza opcional (rodar de vez em quando no SQL Editor):
-- delete from public.page_views where created_at < now() - interval '180 days';
