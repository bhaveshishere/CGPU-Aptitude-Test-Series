create table if not exists public.cgpu_user_feedback (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  category text not null check (category in ('content','bug','idea','other')),
  message text not null check (char_length(trim(message)) between 10 and 2000),
  created_at timestamptz not null default now(),
  status text not null default 'new' check (status in ('new','reviewed'))
);
create index if not exists cgpu_user_feedback_created_idx on public.cgpu_user_feedback(created_at desc);
alter table public.cgpu_user_feedback enable row level security;
drop policy if exists user_feedback_insert_owner on public.cgpu_user_feedback;
create policy user_feedback_insert_owner on public.cgpu_user_feedback for insert to authenticated
with check (user_id=auth.uid());
drop policy if exists user_feedback_read_owner_admin on public.cgpu_user_feedback;
create policy user_feedback_read_owner_admin on public.cgpu_user_feedback for select to authenticated
using (user_id=auth.uid() or public.cgpu_is_admin());
drop policy if exists user_feedback_update_admin on public.cgpu_user_feedback;
create policy user_feedback_update_admin on public.cgpu_user_feedback for update to authenticated
using (public.cgpu_is_admin()) with check (public.cgpu_is_admin());
