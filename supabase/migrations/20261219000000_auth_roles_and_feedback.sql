-- CGPU access control migration. The initial admin is promoted by verified account email.
create table if not exists public.cgpu_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  email text not null,
  role text not null default 'student' check (role in ('admin','student')),
  created_at timestamptz not null default now()
);

create or replace function public.cgpu_is_admin()
returns boolean language sql stable security definer set search_path=public
as $$ select exists(select 1 from public.cgpu_profiles where user_id=auth.uid() and role='admin'); $$;

create or replace function public.cgpu_new_profile()
returns trigger language plpgsql security definer set search_path=public
as $$
begin
  insert into public.cgpu_profiles(user_id,email,role)
  values(new.id, lower(new.email), case when lower(new.email)='bhaxvex11@gmail.com' then 'admin' else 'student' end)
  on conflict(user_id) do update set email=excluded.email;
  return new;
end;
$$;
drop trigger if exists cgpu_auth_profile on auth.users;
create trigger cgpu_auth_profile after insert on auth.users for each row execute function public.cgpu_new_profile();
insert into public.cgpu_profiles(user_id,email,role)
select id,lower(email),case when lower(email)='bhaxvex11@gmail.com' then 'admin' else 'student' end
from auth.users where email is not null on conflict(user_id) do update set email=excluded.email,
role=case when excluded.email='bhaxvex11@gmail.com' then 'admin' else public.cgpu_profiles.role end;

alter table public.cgpu_profiles enable row level security;
drop policy if exists profiles_read_self_admin on public.cgpu_profiles;
create policy profiles_read_self_admin on public.cgpu_profiles for select to authenticated
using (user_id=auth.uid() or public.cgpu_is_admin());

alter table public.cgpu_submissions add column if not exists user_id uuid references auth.users(id) on delete cascade;
alter table public.cgpu_submissions add column if not exists feedback text;
alter table public.cgpu_submissions alter column squad drop not null;
alter table public.cgpu_submissions enable row level security;
drop policy if exists submissions_read on public.cgpu_submissions;
drop policy if exists submissions_insert on public.cgpu_submissions;
drop policy if exists submissions_select_owner_or_admin on public.cgpu_submissions;
drop policy if exists submissions_insert_owner on public.cgpu_submissions;
drop policy if exists submissions_feedback_admin on public.cgpu_submissions;
create policy submissions_select_owner_or_admin on public.cgpu_submissions for select to authenticated
using (user_id=auth.uid() or public.cgpu_is_admin());
create policy submissions_insert_owner on public.cgpu_submissions for insert to authenticated
with check (user_id=auth.uid());
create policy submissions_feedback_admin on public.cgpu_submissions for update to authenticated
using (public.cgpu_is_admin()) with check (public.cgpu_is_admin());

alter table public.cgpu_tests enable row level security;
drop policy if exists tests_read on public.cgpu_tests;
drop policy if exists tests_insert on public.cgpu_tests;
drop policy if exists tests_update on public.cgpu_tests;
drop policy if exists tests_read_authenticated on public.cgpu_tests;
drop policy if exists tests_insert_admin on public.cgpu_tests;
drop policy if exists tests_update_admin on public.cgpu_tests;
create policy tests_read_authenticated on public.cgpu_tests for select to authenticated using (true);
create policy tests_insert_admin on public.cgpu_tests for insert to authenticated with check (public.cgpu_is_admin());
create policy tests_update_admin on public.cgpu_tests for update to authenticated
using (public.cgpu_is_admin()) with check (public.cgpu_is_admin());
