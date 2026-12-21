alter table public.cgpu_push_subscriptions
  add column if not exists notify_broadcast boolean not null default true,
  add column if not exists notify_retakes boolean not null default true;

alter table public.cgpu_test_access_requests
  add column if not exists notification_sent_at timestamptz;
