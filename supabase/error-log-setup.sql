-- Monitoramento leve de erros do ÁVORA (sem serviço pago).
-- Rode este SQL uma vez no Supabase (SQL Editor) para ativar o registro.
-- Enquanto a tabela não existir, o site funciona normalmente e o
-- registro de erros simplesmente não grava nada.
-- Guarda só: tipo, mensagem curta, página, navegador resumido e data.
-- Sem dados pessoais. Qualquer visitante pode inserir (com limites de
-- tamanho); só admin (app_metadata.role = 'admin') pode ler.

create table if not exists public.client_errors (
  id bigint generated always as identity primary key,
  kind text not null check (char_length(kind) <= 40),
  message text not null check (char_length(message) <= 300),
  page text not null check (char_length(page) <= 120),
  user_agent text check (char_length(user_agent) <= 160),
  created_at timestamptz not null default now()
);

alter table public.client_errors enable row level security;

drop policy if exists "client_errors_insert_public" on public.client_errors;
create policy "client_errors_insert_public"
  on public.client_errors
  for insert
  to anon, authenticated
  with check (
    char_length(kind) <= 40
    and char_length(message) <= 300
    and char_length(page) <= 120
    and (user_agent is null or char_length(user_agent) <= 160)
  );

drop policy if exists "client_errors_select_admin" on public.client_errors;
create policy "client_errors_select_admin"
  on public.client_errors
  for select
  to authenticated
  using ((select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

drop policy if exists "client_errors_delete_admin" on public.client_errors;
create policy "client_errors_delete_admin"
  on public.client_errors
  for delete
  to authenticated
  using ((select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

-- Limpeza opcional (rodar de vez em quando no SQL Editor):
-- delete from public.client_errors where created_at < now() - interval '90 days';
