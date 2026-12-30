-- MoRisparmio v20: consente a ciascun utente di modificare/eliminare SOLO i propri messaggi.
-- Eseguire una sola volta nel Supabase SQL Editor.
alter table public.household_messages enable row level security;

drop policy if exists "users can update own household messages" on public.household_messages;
create policy "users can update own household messages"
on public.household_messages for update to authenticated
using (user_id = auth.uid() and exists (
  select 1 from public.household_members hm
  where hm.household_id = household_messages.household_id
    and hm.user_id = auth.uid()
))
with check (user_id = auth.uid() and exists (
  select 1 from public.household_members hm
  where hm.household_id = household_messages.household_id
    and hm.user_id = auth.uid()
));

drop policy if exists "users can delete own household messages" on public.household_messages;
create policy "users can delete own household messages"
on public.household_messages for delete to authenticated
using (user_id = auth.uid() and exists (
  select 1 from public.household_members hm
  where hm.household_id = household_messages.household_id
    and hm.user_id = auth.uid()
));

grant update, delete on public.household_messages to authenticated;
