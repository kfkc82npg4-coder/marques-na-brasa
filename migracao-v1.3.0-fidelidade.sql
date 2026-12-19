-- Marques Na Brasa v1.3.0 — cartão fidelidade por telefone
-- Rodar no SQL Editor ANTES de publicar o index.html v1.3.0.
-- Regra: 10 visitas (comanda fechada com telefone, 1 carimbo por dia) = 1 espeto grátis.

alter table public.orders add column if not exists customer_phone text not null default '';
alter table public.table_requests add column if not exists customer_phone text not null default '';

create table if not exists public.loyalty_redemptions (
  id uuid primary key default gen_random_uuid(),
  customer_phone text not null,
  customer_name text not null default '',
  redeemed_by_name text not null default '',
  created_at timestamptz not null default now()
);
alter table public.loyalty_redemptions enable row level security;
drop policy if exists loyalty_house on public.loyalty_redemptions;
create policy loyalty_house on public.loyalty_redemptions for all
  using (public.has_tab('caixa')) with check (public.has_tab('caixa'));
grant select, insert, update, delete on public.loyalty_redemptions to authenticated;

-- Nova assinatura com p_phone. A antiga fica durante a transição (pedido não quebra
-- entre rodar o SQL e publicar o site); depois de publicar a v1.3.0, pode remover:
-- drop function if exists public.submit_table_request(int,text,text,text,jsonb);
create or replace function public.submit_table_request(
  p_table int, p_code text, p_name text, p_phone text, p_type text, p_items jsonb
) returns uuid language plpgsql security definer set search_path = public as $$
declare v_id uuid; v_phone text;
begin
  if p_type not in ('pedido','garcom','conta') then raise exception 'tipo inválido'; end if;
  if p_type = 'pedido' and (p_name is null or btrim(p_name) = '') then raise exception 'informe seu nome'; end if;
  v_phone := regexp_replace(coalesce(p_phone,''), '\D', '', 'g');
  if length(v_phone) > 11 and left(v_phone,2) = '55' then v_phone := substr(v_phone,3); end if;
  if v_phone <> '' and length(v_phone) not in (10,11) then raise exception 'telefone incompleto'; end if;
  if not exists (select 1 from public.table_codes where table_no = p_table and code = p_code) then
    raise exception 'QR inválido para esta mesa';
  end if;
  insert into public.table_requests(table_no, customer_name, customer_phone, type, items)
  values (p_table, coalesce(btrim(p_name),''), v_phone, p_type, coalesce(p_items,'[]'::jsonb))
  returning id into v_id;
  return v_id;
end $$;
revoke all on function public.submit_table_request(int,text,text,text,text,jsonb) from public;
grant execute on function public.submit_table_request(int,text,text,text,text,jsonb) to anon, authenticated;
