-- PREPARADO, NAO EXECUTADO. Rodar no Supabase so com aprovacao do Alexsandro.
-- Procedure: funcao pronta no banco (contagem publica segura via RPC).
create or replace function public.avora_public_stats()
returns table (grupos_publicos bigint, historias_publicadas bigint)
language sql security definer set search_path = public as $$
  select (select count(*) from activity_groups where is_public),
         (select count(*) from community_posts where status='approved' and is_published);
$$;
revoke all on function public.avora_public_stats() from public;
grant execute on function public.avora_public_stats() to anon, authenticated;

-- Cron job (pg_cron): limpeza semanal de visitas/erros antigos (90 dias).
-- Exige habilitar extensao pg_cron no painel (Database > Extensions) antes.
-- create extension if not exists pg_cron;
-- select cron.schedule('avora-limpeza-semanal','0 4 * * 0', $$
--   delete from public.page_views where created_at < now() - interval '90 days';
--   delete from public.client_errors where created_at < now() - interval '90 days';
-- $$);

-- Backup: plano gratis do Supabase nao tem backup automatico restauravel.
-- Caminho: painel Database > Backups (conferir plano) OU export manual
-- periodico (pg_dump) guardado fora do Supabase. Nao executar sem aprovacao.
