-- CC Contracheque: só quem está em cc_users enxerga e mexe na folha.
-- Rodar no Supabase (projeto lzqhjutknqeuhscfxald) > SQL Editor, de uma vez.
-- Antes: trocar a chave do n8n (Workflow 2) para a service_role/secret, senão o envio de e-mails para.
-- A service_role ignora RLS, então n8n e funções de servidor continuam funcionando com ela.

-- 1) Lista de quem é do CC (separada do admin da escola)
create table if not exists public.cc_users (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);
alter table public.cc_users enable row level security;
-- sem políticas: ninguém lê/escreve essa tabela pela chave pública

create or replace function public.is_cc_user()
returns boolean
language sql stable security definer set search_path = public
as $$ select exists (select 1 from public.cc_users where user_id = auth.uid()) $$;
revoke all on function public.is_cc_user() from public;
grant execute on function public.is_cc_user() to anon, authenticated;

-- 2) Apaga TODAS as políticas atuais das tabelas do CC e deixa só a do CC
do $$
declare
  t text;
  p record;
begin
  foreach t in array array['collaborators','payroll_periods','paychecks','adjustments',
                           'collaborator_presets','processing_logs','email_logs'] loop
    for p in select policyname from pg_policies where schemaname = 'public' and tablename = t loop
      execute format('drop policy %I on public.%I', p.policyname, t);
    end loop;
    execute format('alter table public.%I enable row level security', t);
    execute format('create policy "So o CC" on public.%I for all to authenticated using (public.is_cc_user()) with check (public.is_cc_user())', t);
  end loop;
end $$;

-- 3) Envio do PDF (bucket paychecks): só o CC sobe/substitui arquivos
--    (o bucket ainda é público para leitura: fechar isso é o passo seguinte)
do $$
declare p record;
begin
  for p in select policyname from pg_policies where schemaname = 'storage' and tablename = 'objects'
           and (qual ilike '%paychecks%' or with_check ilike '%paychecks%') loop
    execute format('drop policy %I on storage.objects', p.policyname);
  end loop;
end $$;
create policy "CC envia PDF" on storage.objects for insert to authenticated
  with check (bucket_id = 'paychecks' and public.is_cc_user());
create policy "CC substitui PDF" on storage.objects for update to authenticated
  using (bucket_id = 'paychecks' and public.is_cc_user());
create policy "CC le PDF" on storage.objects for select to authenticated
  using (bucket_id = 'paychecks' and public.is_cc_user());

-- 4) Liberar o login da mãe (criar antes o usuário em Authentication > Users, com senha própria):
insert into public.cc_users (user_id) select id from auth.users where email = 'pedrolog.app.cc@gmail.com'
on conflict do nothing;

-- Conferência: deve listar só "So o CC" em cada tabela
-- select tablename, policyname, roles from pg_policies where tablename in
--   ('collaborators','payroll_periods','paychecks','adjustments','collaborator_presets','processing_logs','email_logs','cc_users');
