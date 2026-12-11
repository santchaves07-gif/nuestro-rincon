-- Private per-device subscriptions for pair notifications.
create table if not exists public.push_subscriptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  couple_id uuid not null references public.couples(id) on delete cascade,
  endpoint text not null unique,
  subscription jsonb not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists push_subscriptions_recipient_idx
  on public.push_subscriptions(user_id, couple_id);

alter table public.push_subscriptions enable row level security;
drop policy if exists push_subscription_owner_access on public.push_subscriptions;
create policy push_subscription_owner_access on public.push_subscriptions
  for all to authenticated
  using (user_id = auth.uid() and public.is_couple_member(couple_id))
  with check (user_id = auth.uid() and public.is_couple_member(couple_id));

grant select, insert, update, delete on public.push_subscriptions to authenticated;
