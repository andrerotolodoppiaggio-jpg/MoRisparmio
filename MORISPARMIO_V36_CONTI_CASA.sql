-- MoRisparmio v36: integrazione saldi Casa e conti condivisi.
-- Additivo: non modifica o cancella movimenti esistenti.
-- Le nuove funzioni v36 creano movimenti collegati ai conti condivisi.

create or replace function public.morisparmio_v36_add_shared_expense(
 p_household_id uuid,
 p_payer_id uuid,
 p_amount numeric,
 p_description text,
 p_category text,
 p_occurred_on date,
 p_shares jsonb,
 p_account_id uuid
) returns uuid
language plpgsql security definer set search_path=public,auth as $$
declare
 v_group uuid:=gen_random_uuid();
 v_sum numeric(14,2);
 v_count integer;
begin
 if auth.uid() is null or not exists(select 1 from public.household_members hm where hm.household_id=p_household_id and hm.user_id=auth.uid()) then raise exception 'Spazio Casa non valido o accesso negato'; end if;
 if not exists(select 1 from public.household_members hm where hm.household_id=p_household_id and hm.user_id=p_payer_id) then raise exception 'Chi ha pagato non appartiene allo spazio Casa'; end if;
 if not exists(select 1 from public.financial_accounts a where a.id=p_account_id and a.scope='shared' and a.household_id=p_household_id) then raise exception 'Seleziona un conto condiviso appartenente a questo spazio Casa'; end if;
 if p_amount is null or p_amount<=0 or length(trim(coalesce(p_description,'')))=0 then raise exception 'Descrizione e importo validi sono obbligatori'; end if;
 if jsonb_typeof(p_shares)<>'array' or jsonb_array_length(p_shares)=0 then raise exception 'Inserisci le quote di tutti i membri'; end if;
 select coalesce(sum(x.amount),0),count(*) into v_sum,v_count from jsonb_to_recordset(p_shares) as x(user_id uuid,amount numeric);
 if v_count<>(select count(distinct x.user_id) from jsonb_to_recordset(p_shares) as x(user_id uuid,amount numeric)) then raise exception 'Sono presenti quote duplicate'; end if;
 if abs(v_sum-p_amount)>0.009 then raise exception 'La somma delle quote deve corrispondere all''importo totale'; end if;
 if exists(select 1 from jsonb_to_recordset(p_shares) as x(user_id uuid,amount numeric) where x.amount<0 or not exists(select 1 from public.household_members hm where hm.household_id=p_household_id and hm.user_id=x.user_id)) then raise exception 'Una quota è negativa o appartiene a un utente esterno a Casa'; end if;
 if (select count(*) from public.household_members hm where hm.household_id=p_household_id)<>(select count(distinct x.user_id) from jsonb_to_recordset(p_shares) as x(user_id uuid,amount numeric)) then raise exception 'Devi indicare una quota per ogni membro dello spazio Casa'; end if;
 insert into public.transactions(household_id,created_by,visibility,movement_type,amount,description,category,occurred_on,account_id)
 values(p_household_id,auth.uid(),'shared','expense',p_amount,trim(p_description),coalesce(nullif(trim(p_category),''),'Altro'),coalesce(p_occurred_on,current_date),p_account_id);
 insert into public.household_ledger(household_id,created_by,debtor_id,creditor_id,amount,entry_type,description,occurred_on,expense_group_id)
 select p_household_id,auth.uid(),x.user_id,p_payer_id,x.amount,'expense',trim(p_description),coalesce(p_occurred_on,current_date),v_group
 from jsonb_to_recordset(p_shares) as x(user_id uuid,amount numeric) where x.user_id<>p_payer_id and x.amount>0;
 return v_group;
end;
$$;
revoke all on function public.morisparmio_v36_add_shared_expense(uuid,uuid,numeric,text,text,date,jsonb,uuid) from public;
grant execute on function public.morisparmio_v36_add_shared_expense(uuid,uuid,numeric,text,text,date,jsonb,uuid) to authenticated;

create or replace function public.morisparmio_v36_add_household_settlement(
 p_household_id uuid,
 p_debtor_id uuid,
 p_creditor_id uuid,
 p_amount numeric,
 p_occurred_on date,
 p_description text,
 p_from_account_id uuid,
 p_to_account_id uuid
) returns uuid
language plpgsql security definer set search_path=public,auth as $$
declare
 v_debtor_balance numeric(14,2);
 v_creditor_balance numeric(14,2);
 v_id uuid;
 v_note text:=coalesce(nullif(trim(p_description),''),'Rimborso');
begin
 if auth.uid() is null or not exists(select 1 from public.household_members hm where hm.household_id=p_household_id and hm.user_id=auth.uid()) then raise exception 'Spazio Casa non valido o accesso negato'; end if;
 if p_debtor_id<>auth.uid() then raise exception 'Il rimborso deve essere registrato dall''account di chi paga'; end if;
 if p_debtor_id=p_creditor_id or p_amount is null or p_amount<=0 then raise exception 'Persone e importo del rimborso non validi'; end if;
 if not exists(select 1 from public.household_members hm where hm.household_id=p_household_id and hm.user_id=p_debtor_id) or not exists(select 1 from public.household_members hm where hm.household_id=p_household_id and hm.user_id=p_creditor_id) then raise exception 'Entrambe le persone devono appartenere allo spazio Casa'; end if;
 if p_from_account_id=p_to_account_id or not exists(select 1 from public.financial_accounts a where a.id=p_from_account_id and a.scope='shared' and a.household_id=p_household_id) or not exists(select 1 from public.financial_accounts a where a.id=p_to_account_id and a.scope='shared' and a.household_id=p_household_id) then raise exception 'Seleziona due conti condivisi distinti dello stesso spazio Casa'; end if;
 select coalesce(sum(case when creditor_id=p_debtor_id then (case when entry_type='expense' then amount else -amount end) when debtor_id=p_debtor_id then -(case when entry_type='expense' then amount else -amount end) else 0 end),0) into v_debtor_balance from public.household_ledger where household_id=p_household_id;
 select coalesce(sum(case when creditor_id=p_creditor_id then (case when entry_type='expense' then amount else -amount end) when debtor_id=p_creditor_id then -(case when entry_type='expense' then amount else -amount end) else 0 end),0) into v_creditor_balance from public.household_ledger where household_id=p_household_id;
 if v_debtor_balance > -p_amount+0.009 or v_creditor_balance < p_amount-0.009 then raise exception 'Il rimborso supera il debito o il credito netto disponibile'; end if;
 insert into public.household_ledger(household_id,created_by,debtor_id,creditor_id,amount,entry_type,description,occurred_on)
 values(p_household_id,auth.uid(),p_debtor_id,p_creditor_id,p_amount,'settlement',v_note,coalesce(p_occurred_on,current_date)) returning id into v_id;
 insert into public.transactions(household_id,created_by,visibility,movement_type,amount,description,category,occurred_on,account_id)
 values(p_household_id,auth.uid(),'shared','expense',p_amount,v_note||' · versamento a '||p_creditor_id::text,'Trasferimenti',coalesce(p_occurred_on,current_date),p_from_account_id);
 insert into public.transactions(household_id,created_by,visibility,movement_type,amount,description,category,occurred_on,account_id)
 values(p_household_id,auth.uid(),'shared','income',p_amount,v_note||' · ricevuto da '||p_debtor_id::text,'Trasferimenti',coalesce(p_occurred_on,current_date),p_to_account_id);
 return v_id;
end;
$$;
revoke all on function public.morisparmio_v36_add_household_settlement(uuid,uuid,uuid,numeric,date,text,uuid,uuid) from public;
grant execute on function public.morisparmio_v36_add_household_settlement(uuid,uuid,uuid,numeric,date,text,uuid,uuid) to authenticated;
