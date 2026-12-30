-- MoRisparmio v35: Casa, saldi condivisi, spese ripartite e rimborsi.
-- Migrazione additiva: non modifica né elimina movimenti o tabelle esistenti.
create extension if not exists pgcrypto;

create table if not exists public.household_ledger (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references public.households(id) on delete cascade,
  created_by uuid not null references auth.users(id) on delete cascade,
  debtor_id uuid not null references auth.users(id) on delete cascade,
  creditor_id uuid not null references auth.users(id) on delete cascade,
  amount numeric(14,2) not null check (amount > 0),
  entry_type text not null check (entry_type in ('expense','settlement')),
  description text not null default '',
  occurred_on date not null default current_date,
  expense_group_id uuid null,
  created_at timestamptz not null default now(),
  constraint household_ledger_distinct_people check (debtor_id <> creditor_id)
);

create index if not exists idx_household_ledger_household_date
  on public.household_ledger(household_id, occurred_on desc, created_at desc);
create index if not exists idx_household_ledger_people
  on public.household_ledger(household_id, debtor_id, creditor_id);

alter table public.household_ledger enable row level security;
drop policy if exists household_ledger_member_select on public.household_ledger;
create policy household_ledger_member_select
on public.household_ledger for select to authenticated
using (exists (
  select 1 from public.household_members hm
  where hm.household_id = household_ledger.household_id
    and hm.user_id = auth.uid()
));
revoke all on public.household_ledger from anon, authenticated;
grant select on public.household_ledger to authenticated;

-- Elenco membri senza esporre email o altri dati dell'account.
create or replace function public.morisparmio_household_member_list(p_household_id uuid)
returns table(user_id uuid, display_name text)
language plpgsql stable security definer set search_path = public, auth as $$
begin
  if not exists (select 1 from public.household_members hm where hm.household_id=p_household_id and hm.user_id=auth.uid()) then
    raise exception 'Non sei membro di questo spazio Casa';
  end if;
  return query
    select u.id,
      coalesce(nullif(u.raw_user_meta_data->>'display_name',''), nullif(u.raw_user_meta_data->>'name',''), 'Membro '||substr(u.id::text,1,4))
    from public.household_members hm
    join auth.users u on u.id=hm.user_id
    where hm.household_id=p_household_id
    order by case when hm.user_id=auth.uid() then 0 else 1 end, u.created_at;
end;
$$;
revoke all on function public.morisparmio_household_member_list(uuid) from public;
grant execute on function public.morisparmio_household_member_list(uuid) to authenticated;

-- Crea la spesa condivisa e le quote di debito in un'unica transazione.
-- La spesa completa viene inserita una sola volta in transactions con visibility='shared'.
create or replace function public.morisparmio_add_shared_expense(
  p_household_id uuid,
  p_payer_id uuid,
  p_amount numeric,
  p_description text,
  p_category text,
  p_occurred_on date,
  p_shares jsonb
) returns uuid
language plpgsql security definer set search_path = public, auth as $$
declare
  v_group uuid := gen_random_uuid();
  v_sum numeric(14,2);
  v_count integer;
begin
  if auth.uid() is null or not exists(select 1 from public.household_members hm where hm.household_id=p_household_id and hm.user_id=auth.uid()) then
    raise exception 'Spazio Casa non valido o accesso negato';
  end if;
  if not exists(select 1 from public.household_members hm where hm.household_id=p_household_id and hm.user_id=p_payer_id) then
    raise exception 'Chi ha pagato non appartiene allo spazio Casa';
  end if;
  if p_amount is null or p_amount <= 0 or length(trim(coalesce(p_description,'')))=0 then
    raise exception 'Descrizione e importo validi sono obbligatori';
  end if;
  if jsonb_typeof(p_shares) <> 'array' or jsonb_array_length(p_shares)=0 then
    raise exception 'Inserisci le quote di tutti i membri';
  end if;
  select coalesce(sum(x.amount),0), count(*) into v_sum,v_count
  from jsonb_to_recordset(p_shares) as x(user_id uuid, amount numeric);
  if v_count <> (select count(distinct x.user_id) from jsonb_to_recordset(p_shares) as x(user_id uuid, amount numeric)) then
    raise exception 'Sono presenti quote duplicate';
  end if;
  if abs(v_sum-p_amount) > 0.009 then
    raise exception 'La somma delle quote deve corrispondere all''importo totale';
  end if;
  if exists (
    select 1 from jsonb_to_recordset(p_shares) as x(user_id uuid, amount numeric)
    where x.amount < 0 or not exists(select 1 from public.household_members hm where hm.household_id=p_household_id and hm.user_id=x.user_id)
  ) then raise exception 'Una quota è negativa o appartiene a un utente esterno a Casa'; end if;
  if (select count(*) from public.household_members hm where hm.household_id=p_household_id)
     <> (select count(distinct x.user_id) from jsonb_to_recordset(p_shares) as x(user_id uuid, amount numeric)) then
    raise exception 'Devi indicare una quota per ogni membro dello spazio Casa';
  end if;

  insert into public.transactions (household_id, created_by, visibility, movement_type, amount, description, category, occurred_on)
  values (p_household_id, auth.uid(), 'shared', 'expense', p_amount, trim(p_description), coalesce(nullif(trim(p_category),''),'Altro'), coalesce(p_occurred_on,current_date));

  insert into public.household_ledger (household_id, created_by, debtor_id, creditor_id, amount, entry_type, description, occurred_on, expense_group_id)
  select p_household_id, auth.uid(), x.user_id, p_payer_id, x.amount, 'expense', trim(p_description), coalesce(p_occurred_on,current_date), v_group
  from jsonb_to_recordset(p_shares) as x(user_id uuid, amount numeric)
  where x.user_id <> p_payer_id and x.amount > 0;

  return v_group;
end;
$$;
revoke all on function public.morisparmio_add_shared_expense(uuid,uuid,numeric,text,text,date,jsonb) from public;
grant execute on function public.morisparmio_add_shared_expense(uuid,uuid,numeric,text,text,date,jsonb) to authenticated;

-- Registra un rimborso, anche tra persone diverse dal rapporto originario, se i saldi netti lo consentono.
create or replace function public.morisparmio_add_household_settlement(
  p_household_id uuid,
  p_debtor_id uuid,
  p_creditor_id uuid,
  p_amount numeric,
  p_occurred_on date,
  p_description text
) returns uuid
language plpgsql security definer set search_path = public, auth as $$
declare
  v_debtor_balance numeric(14,2);
  v_creditor_balance numeric(14,2);
  v_id uuid;
begin
  if auth.uid() is null or not exists(select 1 from public.household_members hm where hm.household_id=p_household_id and hm.user_id=auth.uid()) then
    raise exception 'Spazio Casa non valido o accesso negato';
  end if;
  if p_debtor_id=p_creditor_id or p_amount is null or p_amount<=0 then
    raise exception 'Persone e importo del rimborso non validi';
  end if;
  if not exists(select 1 from public.household_members hm where hm.household_id=p_household_id and hm.user_id=p_debtor_id)
     or not exists(select 1 from public.household_members hm where hm.household_id=p_household_id and hm.user_id=p_creditor_id) then
    raise exception 'Entrambe le persone devono appartenere allo spazio Casa';
  end if;
  select coalesce(sum(case when creditor_id=p_debtor_id then (case when entry_type='expense' then amount else -amount end)
                           when debtor_id=p_debtor_id then -(case when entry_type='expense' then amount else -amount end) else 0 end),0)
    into v_debtor_balance from public.household_ledger where household_id=p_household_id;
  select coalesce(sum(case when creditor_id=p_creditor_id then (case when entry_type='expense' then amount else -amount end)
                           when debtor_id=p_creditor_id then -(case when entry_type='expense' then amount else -amount end) else 0 end),0)
    into v_creditor_balance from public.household_ledger where household_id=p_household_id;
  if v_debtor_balance > -p_amount + 0.009 or v_creditor_balance < p_amount - 0.009 then
    raise exception 'Il rimborso supera il debito o il credito netto disponibile';
  end if;
  insert into public.household_ledger (household_id, created_by, debtor_id, creditor_id, amount, entry_type, description, occurred_on)
  values (p_household_id, auth.uid(), p_debtor_id, p_creditor_id, p_amount, 'settlement', coalesce(nullif(trim(p_description),''),'Rimborso'), coalesce(p_occurred_on,current_date))
  returning id into v_id;
  return v_id;
end;
$$;
revoke all on function public.morisparmio_add_household_settlement(uuid,uuid,uuid,numeric,date,text) from public;
grant execute on function public.morisparmio_add_household_settlement(uuid,uuid,uuid,numeric,date,text) to authenticated;
