-- Marques Na Brasa — banco oficial (Supabase)
-- Rodar inteiro no SQL Editor do projeto. Pode rodar de novo sem duplicar o cardápio.

create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  name text not null,
  approved boolean not null default false,
  is_support boolean not null default false,
  tabs text[] not null default '{}',
  created_at timestamptz not null default now()
);

create table if not exists public.menu_items (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  category text not null,
  price numeric(10,2) not null check (price >= 0),
  active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.table_codes (
  table_no int primary key check (table_no between 1 and 50),
  code text not null,
  updated_at timestamptz not null default now()
);

create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  table_no int not null,
  customer_name text not null default '',
  status text not null default 'aberta' check (status in ('aberta','fechada')),
  items jsonb not null default '[]',
  total numeric(10,2) not null default 0,
  payment_method text,
  created_at timestamptz not null default now(),
  closed_at timestamptz
);

create table if not exists public.table_requests (
  id uuid primary key default gen_random_uuid(),
  table_no int not null,
  customer_name text not null default '',
  type text not null check (type in ('pedido','garcom','conta')),
  items jsonb not null default '[]',
  status text not null default 'aguardando' check (status in ('aguardando','aceito','recusado','atendido')),
  created_at timestamptz not null default now()
);

create table if not exists public.expenses (
  id uuid primary key default gen_random_uuid(),
  description text not null,
  amount numeric(10,2) not null check (amount >= 0),
  category text not null default 'Outros',
  expense_date date not null default current_date,
  created_at timestamptz not null default now()
);

-- Quem pode usar cada aba (suporte pode tudo)
create or replace function public.has_tab(tab text)
returns boolean language sql security definer stable set search_path = public as $$
  select exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.approved
      and (p.is_support or tab = any(p.tabs))
  );
$$;

create or replace function public.is_support()
returns boolean language sql security definer stable set search_path = public as $$
  select exists (select 1 from public.profiles p where p.id = auth.uid() and p.approved and p.is_support);
$$;

alter table public.profiles enable row level security;
alter table public.menu_items enable row level security;
alter table public.table_codes enable row level security;
alter table public.orders enable row level security;
alter table public.table_requests enable row level security;
alter table public.expenses enable row level security;

drop policy if exists profiles_select on public.profiles;
create policy profiles_select on public.profiles for select
  using (id = auth.uid() or public.is_support());
drop policy if exists profiles_insert_own on public.profiles;
create policy profiles_insert_own on public.profiles for insert
  with check (id = auth.uid() and approved = false and is_support = false);
drop policy if exists profiles_update_support on public.profiles;
create policy profiles_update_support on public.profiles for update
  using (public.is_support()) with check (public.is_support());

drop policy if exists menu_public_read on public.menu_items;
create policy menu_public_read on public.menu_items for select using (active or public.has_tab('itens'));
drop policy if exists menu_write on public.menu_items;
create policy menu_write on public.menu_items for all
  using (public.has_tab('itens')) with check (public.has_tab('itens'));

drop policy if exists codes_house on public.table_codes;
create policy codes_house on public.table_codes for all
  using (public.has_tab('mesas')) with check (public.has_tab('mesas'));

drop policy if exists orders_house on public.orders;
create policy orders_house on public.orders for all
  using (public.has_tab('comandas')) with check (public.has_tab('comandas'));

drop policy if exists requests_house on public.table_requests;
create policy requests_house on public.table_requests for all
  using (public.has_tab('comandas')) with check (public.has_tab('comandas'));

drop policy if exists expenses_house on public.expenses;
create policy expenses_house on public.expenses for all
  using (public.has_tab('caixa')) with check (public.has_tab('caixa'));

-- Cliente (sem login) só entra por esta função: valida o código secreto da plaquinha.
-- Mudar o número da mesa no link sem o código certo = pedido recusado.
create or replace function public.submit_table_request(
  p_table int, p_code text, p_name text, p_type text, p_items jsonb
) returns uuid language plpgsql security definer set search_path = public as $$
declare v_id uuid;
begin
  if p_type not in ('pedido','garcom','conta') then raise exception 'tipo inválido'; end if;
  if p_type = 'pedido' and (p_name is null or btrim(p_name) = '') then raise exception 'informe seu nome'; end if;
  if not exists (select 1 from public.table_codes where table_no = p_table and code = p_code) then
    raise exception 'QR inválido para esta mesa';
  end if;
  insert into public.table_requests(table_no, customer_name, type, items)
  values (p_table, coalesce(btrim(p_name),''), p_type, coalesce(p_items,'[]'::jsonb))
  returning id into v_id;
  return v_id;
end $$;
revoke all on function public.submit_table_request(int,text,text,text,jsonb) from public;
grant execute on function public.submit_table_request(int,text,text,text,jsonb) to anon, authenticated;

-- Sincronização em tempo real (o app também confere a cada 3s)
do $$
declare t text;
begin
  foreach t in array array['orders','table_requests','menu_items','expenses','profiles'] loop
    begin
      execute format('alter publication supabase_realtime add table public.%I', t);
    exception when duplicate_object then null;
    end;
  end loop;
end $$;

-- Cardápio oficial (34 itens)
insert into public.menu_items(name, category, price) values
('Fraldinha com queijo','Espetos Premium',15),('Medalhão de frango','Espetos Premium',13),
('Medalhão de batata com catupiry','Espetos Premium',13),('Medalhão de queijo coalho','Espetos Premium',15),
('Medalhão de tilápia','Espetos Premium',15),('Medalhão de coração de frango','Espetos Premium',15),
('Linguiça gourmet','Espetos Premium',12),('Picanha Angus','Espetos Premium',18),
('Kafta com queijo','Espetos Premium',13),('Carne com legumes','Espetos Premium',12),
('Panceta c/ abacaxi','Espetos Premium',13),('Tulipa','Espetos Premium',13),
('Carne','Espetos Comuns',10),('Frango','Espetos Comuns',9),('Linguiça toscana','Espetos Comuns',10),
('Kafta','Espetos Comuns',10),('Panceta','Espetos Comuns',10),('Coração de frango','Espetos Comuns',12),
('Medalhão de batata','Espetos Comuns',10),
('Pão de alho','Variedades',8),('Queijo coalho','Variedades',8),('Romeu e Julieta','Variedades',12),
('Queijo coalho c/ doce de leite','Variedades',12),
('Coca-Cola 350ml','Bebidas',7.50),('Guaraná Antarctica 350ml','Bebidas',6),('Del Valle 310ml','Bebidas',6.50),
('Água s/ gás','Bebidas',4.50),('Água c/ gás','Bebidas',5),
('Heineken long neck','Bebidas Alcoólicas',12),('Original lata','Bebidas Alcoólicas',7.50),
('Skol lata','Bebidas Alcoólicas',6),('Ice','Bebidas Alcoólicas',10),
('Vodka com energético','Drinks',25),('Campari c/ suco de laranja','Drinks',15)
on conflict (name) do nothing;  -- Rastreabilidade do Caixa (v1.2.0): quem registrou gasto, aceitou pedido e fechou a mesa alter table public.expenses add column if not exists created_by uuid references auth.users(id) on delete set null; alter table public.expenses add column if not exists created_by_name text; alter table public.orders add column if not exists created_by_name text; alter table public.orders add column if not exists closed_by uuid references auth.users(id) on delete set null; alter table public.orders add column if not exists closed_by_name text; alter table public.table_requests add column if not exists accepted_by_name text;  -- Fidelidade v1.3.0: ver migracao-v1.3.0-fidelidade.sql -- Estoque v1.5.0: stock nulo = ilimitado, 0 = indisponível automático, inicial 10 por item alter table public.menu_items add column if not exists stock int; update public.menu_items set stock = 10 where stock is null; create or replace function public.adjust_stock(p_items jsonb, p_delta int) returns void language plpgsql security definer set search_path = public as $$ declare i jsonb; begin if not (public.has_tab('comandas') or public.has_tab('estoque') or public.has_tab('itens')) then raise exception 'sem acesso ao estoque'; end if; for i in select * from jsonb_array_elements(coalesce(p_items,'[]'::jsonb)) loop update public.menu_items set stock = greatest(0, stock + p_delta * coalesce((i->>'qty')::int,0)) where name = i->>'name' and stock is not null; end loop; end $$; revoke all on function public.adjust_stock(jsonb,int) from public; grant execute on function public.adjust_stock(jsonb,int) to authenticated;
