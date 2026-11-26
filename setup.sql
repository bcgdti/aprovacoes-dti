-- ════════════════════════════════════════════════════════════════
-- dti · Aprovações de conteúdo — setup do banco no Supabase
-- Cole este arquivo inteiro no SQL Editor do Supabase e clique em Run.
-- ════════════════════════════════════════════════════════════════

-- 1. Tabela da equipe (adicione pessoas aqui sem mexer no código)
create table if not exists equipe (
  id serial primary key,
  nome text not null unique,
  email text,
  ativo boolean default true,
  ordem integer default 0
);

insert into equipe (nome, email, ordem) values
  ('Alice',    'alice.goncalves@dtidigital.com.br',  1),
  ('Aline',    'aline.mendes@dtidigital.com.br',     2),
  ('Bruna',    'bruna.alvim@dtidigital.com.br',      3),
  ('Luís',     'luis.soares@dtidigital.com.br',      4),
  ('Pedro',    'pedro.martino@dtidigital.com.br',    5),
  ('Henrique', 'henrique.abinajm@dtidigital.com.br', 6),
  ('Marcela',  'marcela.assis@dtidigital.com.br',    7);

-- 2. Tabela de configuração (URL do Teams, etc.)
create table if not exists config (
  chave text primary key,
  valor text default ''
);

insert into config (chave, valor) values
  ('apps_script_notify_url', 'https://script.google.com/macros/s/AKfycbwvUFBgcb6xw3AI9-pZ5NqImh4rPh7Xls4NujtbnpO7XmaK-cg5Jw2V8N5OdCo_UzNAPA/exec');

-- 3. Tabela principal de conteúdos
create table if not exists conteudos (
  id                   text primary key,
  data_envio           text,
  autor                text,
  canal                text,
  tipo_aprovacao       text,
  titulo               text,
  conteudo             text,
  link_midia           text    default '',
  status               text    default 'Aguardando aprovação',
  check_ia             boolean default false,
  aprovador            text,
  data_postagem        text    default '',
  comentarios          text    default '',
  data_decisao         text    default '',
  notas                jsonb   default '[]'::jsonb,
  versao_corrigida     text    default '',
  aprovador_secundario text    default '',
  parecer_secundario   text    default '',
  comentario_secundario text   default '',
  precisa_externa      boolean default false,
  contato_externo      text    default '',
  status_externo       text    default '',
  comentario_externo   text    default '',
  data_externa         text    default '',
  created_at           timestamptz default now()
);

-- 4. Segurança (RLS)
-- O acesso real é controlado pelo Cloudflare Access (login por e-mail).
-- Dentro do app, todos os usuários autenticados têm as mesmas permissões.
alter table conteudos enable row level security;
alter table equipe     enable row level security;
alter table config     enable row level security;

create policy "conteudos_select" on conteudos for select to anon using (true);
create policy "conteudos_insert" on conteudos for insert to anon with check (true);
create policy "conteudos_update" on conteudos for update to anon using (true) with check (true);
create policy "conteudos_delete" on conteudos for delete to anon using (true);

create policy "equipe_select"    on equipe  for select to anon using (true);
create policy "config_select"    on config  for select to anon using (true);

-- 5. Cancelamento de conteúdo (2026-10-27)
-- Guarda motivo, card substituto, comentário, quem cancelou, data e status anterior.
-- Status "Cancelado" usa a coluna status (text) que já existe.
alter table conteudos add column if not exists cancelamento jsonb default null;

-- 6. Histórico de edições de comentários e texto (2026-10-27)
-- Lista de { campo, anterior, por, data }. Campos: comentarios, comentarioSecundario,
-- comentarioExterno, conteudo, versaoCorrigida.
alter table conteudos add column if not exists edicoes jsonb default '[]'::jsonb;

-- 7. Links úteis do time (2026-10-27)
-- Editados pela página "Links úteis" (botões visíveis só para admins e perfis master).
create table if not exists links (
  id         bigint generated always as identity primary key,
  titulo     text not null,
  url        text not null,
  descricao  text default '',
  categoria  text default 'Geral',
  ordem      int  default 0,
  created_at timestamptz default now()
);
alter table links enable row level security;
create policy "links_select" on links for select to anon using (true);
create policy "links_insert" on links for insert to anon with check (true);
create policy "links_update" on links for update to anon using (true) with check (true);
create policy "links_delete" on links for delete to anon using (true);

-- 8. Categorias dos links úteis (2026-10-27): nome, cor e ordem, geridas pela página.
create table if not exists links_categorias (
  id     bigint generated always as identity primary key,
  nome   text not null unique,
  cor    text default '#3038D5',
  ordem  int  default 0
);
alter table links_categorias enable row level security;
create policy "links_cat_select" on links_categorias for select to anon using (true);
create policy "links_cat_insert" on links_categorias for insert to anon with check (true);
create policy "links_cat_update" on links_categorias for update to anon using (true) with check (true);
create policy "links_cat_delete" on links_categorias for delete to anon using (true);
insert into links_categorias (nome, cor, ordem) values
  ('Calendário e planejamento', '#3038D5', 0),
  ('Marca e templates',         '#D94E0E', 1),
  ('Ferramentas',               '#0D9FB5', 2),
  ('Pastas e arquivos',         '#000050', 3),
  ('Métricas e relatórios',     '#FF7800', 4),
  ('Geral',                     '#6A290A', 5)
on conflict (nome) do nothing;

-- 9. Tempo real da tabela de conteúdos (2026-11-04)
-- Sem isso o Supabase não avisa o sistema quando alguém envia ou muda um conteúdo.
-- Se a tabela já estiver na publicação, o comando dá erro "already member" (pode ignorar).
alter publication supabase_realtime add table conteudos;

-- 10. Colunas e permissões que já existem em produção, mas faltavam neste arquivo (2026-11-18)
-- Necessário numa instalação do zero. Em produção não precisa rodar: lá isso já funciona (criado direto no painel).
alter table conteudos add column if not exists historico_ajustes jsonb default '[]'::jsonb; -- uma entrada por versão substituída
alter table conteudos add column if not exists imagens_ajuste    jsonb default '[]'::jsonb; -- URLs das imagens do pedido de ajuste
alter table conteudos add column if not exists anexos_aprovacao  jsonb default '[]'::jsonb;
alter table conteudos add column if not exists notion_id         text  default '';

-- Equipe editável pela tela de configuração (admins): adicionar pessoa, ativar/desativar, e-mail.
drop policy if exists "equipe_insert" on equipe;
drop policy if exists "equipe_update" on equipe;
create policy "equipe_insert" on equipe for insert to anon with check (true);
create policy "equipe_update" on equipe for update to anon using (true) with check (true);

-- Token do Notion (o valor é preenchido direto no Supabase, nunca neste arquivo).
insert into config (chave, valor) values ('notion_token', '') on conflict (chave) do nothing;

-- Storage: bucket público das imagens dos pedidos de ajuste.
insert into storage.buckets (id, name, public) values ('imagens-ajuste', 'imagens-ajuste', true)
on conflict (id) do nothing;
drop policy if exists "imagens_ajuste_insert" on storage.objects;
drop policy if exists "imagens_ajuste_update" on storage.objects;
drop policy if exists "imagens_ajuste_select" on storage.objects;
create policy "imagens_ajuste_insert" on storage.objects for insert to anon with check (bucket_id = 'imagens-ajuste');
create policy "imagens_ajuste_update" on storage.objects for update to anon using (bucket_id = 'imagens-ajuste');
create policy "imagens_ajuste_select" on storage.objects for select to anon using (bucket_id = 'imagens-ajuste');

-- 11. Texto sugerido por quem aprova (2026-11-26)
-- No "Solicitar ajustes", quem aprova pode mandar o texto pronto: { texto, por, data }.
-- O autor aceita (o conteúdo fica aprovado), ajusta a partir dele ou mantém a própria versão. Limpo a cada reenvio.
alter table conteudos add column if not exists sugestao jsonb default null;
