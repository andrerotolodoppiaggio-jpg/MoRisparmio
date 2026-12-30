-- MoRisparmio 31 Ultimate: schema aggiuntivo non distruttivo.
-- Non elimina né riscrive le righe v30. Eseguire nel SQL Editor Supabase.
create extension if not exists pgcrypto;

create table if not exists public.financial_accounts (
 id uuid primary key default gen_random_uuid(),
 owner_id uuid not null references auth.users(id) on delete cascade,
 household_id uuid null references public.households(id) on delete cascade,
 scope text not null default 'personal' check (scope in ('personal','shared')),
 name text not null check (char_length(name) between 1 and 120),
 institution text not null default '',
 account_type text not null default 'Conto corrente',
 opening_balance numeric(14,2) not null default 0,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint shared_account_needs_household check (scope <> 'shared' or household_id is not null)
);
alter table public.transactions add column if not exists account_id uuid null references public.financial_accounts(id) on delete set null;

create table if not exists public.financial_budgets (
 id uuid primary key default gen_random_uuid(), owner_id uuid not null references auth.users(id) on delete cascade, household_id uuid null references public.households(id) on delete cascade, scope text not null default 'personal' check(scope in ('personal','shared')), category text not null, monthly_limit numeric(14,2) not null check(monthly_limit>0), month_key text not null default to_char(now(),'YYYY-MM'), created_at timestamptz not null default now(), unique(owner_id,scope,category,month_key)
);
create table if not exists public.financial_goals (
 id uuid primary key default gen_random_uuid(), owner_id uuid not null references auth.users(id) on delete cascade, household_id uuid null references public.households(id) on delete cascade, scope text not null default 'personal' check(scope in ('personal','shared')), name text not null, target_amount numeric(14,2) not null check(target_amount>0), saved_amount numeric(14,2) not null default 0 check(saved_amount>=0), target_date date null, created_at timestamptz not null default now()
);
create table if not exists public.financial_recurring (
 id uuid primary key default gen_random_uuid(), owner_id uuid not null references auth.users(id) on delete cascade, household_id uuid null references public.households(id) on delete cascade, scope text not null default 'personal' check(scope in ('personal','shared')), name text not null, amount numeric(14,2) not null check(amount>0), frequency text not null default 'monthly' check(frequency in ('weekly','monthly','quarterly','yearly')), next_due date null, category text not null default 'Abbonamenti digitali', active boolean not null default true, created_at timestamptz not null default now()
);

-- RLS: record personali accessibili solo al proprietario; record condivisi ai membri dello spazio Casa.
create or replace function public.morisparmio_can_access_financial_record(p_owner uuid,p_scope text,p_household uuid) returns boolean language sql stable security definer set search_path=public as $$ select p_owner=auth.uid() or (p_scope='shared' and p_household is not null and exists(select 1 from public.household_members hm where hm.household_id=p_household and hm.user_id=auth.uid())) $$;

do $$ declare t text; begin foreach t in array array['financial_accounts','financial_budgets','financial_goals','financial_recurring'] loop
 execute format('alter table public.%I enable row level security',t);
 execute format('drop policy if exists %I on public.%I',t||'_select',t);
 execute format('create policy %I on public.%I for select to authenticated using (owner_id=auth.uid() or (scope=''shared'' and household_id is not null and exists(select 1 from public.household_members hm where hm.household_id=%I.household_id and hm.user_id=auth.uid())))',t||'_select',t,t);
 execute format('drop policy if exists %I on public.%I',t||'_insert',t);
 execute format('create policy %I on public.%I for insert to authenticated with check (owner_id=auth.uid() and (scope=''personal'' or (scope=''shared'' and household_id is not null and exists(select 1 from public.household_members hm where hm.household_id=%I.household_id and hm.user_id=auth.uid()))))',t||'_insert',t,t);
 execute format('drop policy if exists %I on public.%I',t||'_update',t);
 execute format('create policy %I on public.%I for update to authenticated using (owner_id=auth.uid()) with check (owner_id=auth.uid())',t||'_update',t);
 execute format('drop policy if exists %I on public.%I',t||'_delete',t);
 execute format('create policy %I on public.%I for delete to authenticated using (owner_id=auth.uid())',t||'_delete',t);
 execute format('grant select,insert,update,delete on public.%I to authenticated',t);
 end loop; end $$;

-- RLS sui conti: le transazioni conservano le policy v30; account_id è facoltativo per i dati storici.
create index if not exists idx_financial_accounts_owner on public.financial_accounts(owner_id);
create index if not exists idx_financial_accounts_household on public.financial_accounts(household_id) where household_id is not null;
create index if not exists idx_transactions_account_id on public.transactions(account_id);


-- ============================================================
-- MORISPARMIO v32 ULTIMATE FREE
-- MIGRAZIONE AGGIUNTIVA: TRASFERIMENTI TRA CONTI
-- Non elimina né modifica lo storico delle transazioni v30/v31.
-- ============================================================

create table if not exists public.financial_transfers (
 id uuid primary key default gen_random_uuid(),
 household_id uuid not null references public.households(id) on delete cascade,
 created_by uuid not null references auth.users(id) on delete cascade,
 from_account_id uuid not null references public.financial_accounts(id) on delete restrict,
 to_account_id uuid not null references public.financial_accounts(id) on delete restrict,
 amount numeric(14,2) not null check (amount > 0),
 transfer_date date not null default current_date,
 note text not null default '',
 created_at timestamptz not null default now(),
 constraint financial_transfers_different_accounts check (from_account_id <> to_account_id)
);

create index if not exists idx_financial_transfers_household_date
 on public.financial_transfers(household_id, transfer_date desc);
create index if not exists idx_financial_transfers_from on public.financial_transfers(from_account_id);
create index if not exists idx_financial_transfers_to on public.financial_transfers(to_account_id);

alter table public.financial_transfers enable row level security;
drop policy if exists financial_transfers_select on public.financial_transfers;
create policy financial_transfers_select on public.financial_transfers
 for select to authenticated using (
  exists (select 1 from public.household_members hm
   where hm.household_id=financial_transfers.household_id and hm.user_id=auth.uid())
 );
drop policy if exists financial_transfers_insert on public.financial_transfers;
create policy financial_transfers_insert on public.financial_transfers
 for insert to authenticated with check (
  created_by=auth.uid()
  and exists (select 1 from public.household_members hm
   where hm.household_id=financial_transfers.household_id and hm.user_id=auth.uid())
  and exists (select 1 from public.financial_accounts a
   where a.id=financial_transfers.from_account_id
     and (a.scope='shared' and a.household_id=financial_transfers.household_id
          or a.scope='personal' and a.owner_id=auth.uid()))
  and exists (select 1 from public.financial_accounts a
   where a.id=financial_transfers.to_account_id
     and (a.scope='shared' and a.household_id=financial_transfers.household_id
          or a.scope='personal' and a.owner_id=auth.uid()))
 );
drop policy if exists financial_transfers_delete on public.financial_transfers;
create policy financial_transfers_delete on public.financial_transfers
 for delete to authenticated using (created_by=auth.uid());
grant select,insert,delete on public.financial_transfers to authenticated;

-- Verifica struttura
select table_name from information_schema.tables
where table_schema='public'
and table_name in ('financial_accounts','financial_budgets','financial_goals','financial_recurring','financial_transfers','transactions')
order by table_name;
