-- CC Contracheque: 13º salário (1ª e 2ª parcela) ligado ao contracheque normal do mês.
-- Cada parcela vem de um PDF próprio do contador; a IA lê e liga ao contracheque do colaborador.
-- Rodar no Supabase (projeto lzqhjutknqeuhscfxald) > SQL Editor. Pode rodar mais de uma vez.

alter table public.paychecks
  add column if not exists d13_1_pdf_path text,      -- caminho do PDF da 1ª parcela no Storage
  add column if not exists d13_1_pages integer[],    -- páginas do colaborador nesse PDF
  add column if not exists d13_1_net numeric(12,2),  -- valor líquido da 1ª parcela
  add column if not exists d13_2_pdf_path text,
  add column if not exists d13_2_pages integer[],
  add column if not exists d13_2_net numeric(12,2);
