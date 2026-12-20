-- Per-user Web Push subscriptions and notification preferences.
create table if not exists public.cgpu_push_subscriptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  endpoint text not null unique,
  subscription jsonb not null,
  notify_new_quiz boolean not null default true,
  notify_daily boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint cgpu_push_endpoint_length check (char_length(endpoint) <= 4096)
);
create index if not exists cgpu_push_subscriptions_user_id_idx on public.cgpu_push_subscriptions(user_id);
alter table public.cgpu_push_subscriptions enable row level security;
drop policy if exists cgpu_push_subscriptions_owner_select on public.cgpu_push_subscriptions;
create policy cgpu_push_subscriptions_owner_select on public.cgpu_push_subscriptions for select to authenticated using (user_id=auth.uid());
drop policy if exists cgpu_push_subscriptions_owner_insert on public.cgpu_push_subscriptions;
create policy cgpu_push_subscriptions_owner_insert on public.cgpu_push_subscriptions for insert to authenticated with check (user_id=auth.uid());
drop policy if exists cgpu_push_subscriptions_owner_update on public.cgpu_push_subscriptions;
create policy cgpu_push_subscriptions_owner_update on public.cgpu_push_subscriptions for update to authenticated using (user_id=auth.uid()) with check (user_id=auth.uid());
drop policy if exists cgpu_push_subscriptions_owner_delete on public.cgpu_push_subscriptions;
create policy cgpu_push_subscriptions_owner_delete on public.cgpu_push_subscriptions for delete to authenticated using (user_id=auth.uid());
