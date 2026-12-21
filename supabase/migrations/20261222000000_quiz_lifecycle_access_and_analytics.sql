-- Explicit quiz lifecycle, one-time admin retake approvals, and server-enforced attempt access.
alter table public.cgpu_tests add column if not exists stopped_at timestamptz;

create or replace function public.cgpu_mark_quiz_closed()
returns trigger language plpgsql set search_path=public
as $$
begin
  if old.active and not new.active and new.stopped_at is null then
    new.stopped_at := clock_timestamp();
  end if;
  return new;
end;
$$;
drop trigger if exists cgpu_mark_quiz_closed on public.cgpu_tests;
create trigger cgpu_mark_quiz_closed before update of active on public.cgpu_tests
for each row execute function public.cgpu_mark_quiz_closed();

create table if not exists public.cgpu_test_access_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  test_id uuid not null references public.cgpu_tests(id) on delete cascade,
  state text not null default 'pending' check (state in ('pending','approved','denied','used')),
  requested_at timestamptz not null default now(),
  resolved_at timestamptz,
  resolved_by uuid references auth.users(id) on delete set null
);
create index if not exists cgpu_test_access_requests_user_test_idx on public.cgpu_test_access_requests(user_id,test_id);
create index if not exists cgpu_test_access_requests_pending_idx on public.cgpu_test_access_requests(state,requested_at desc);
create unique index if not exists cgpu_test_access_requests_one_open_idx on public.cgpu_test_access_requests(user_id,test_id) where state in ('pending','approved');
alter table public.cgpu_test_access_requests enable row level security;
drop policy if exists cgpu_access_requests_read on public.cgpu_test_access_requests;
create policy cgpu_access_requests_read on public.cgpu_test_access_requests for select to authenticated
using (user_id=auth.uid() or public.cgpu_is_admin());
drop policy if exists cgpu_access_requests_request_self on public.cgpu_test_access_requests;
create policy cgpu_access_requests_request_self on public.cgpu_test_access_requests for insert to authenticated
with check (user_id=auth.uid() and state='pending' and resolved_at is null and resolved_by is null
  and (exists(select 1 from public.cgpu_tests t where t.id=cgpu_test_access_requests.test_id and not t.active)
    or exists(select 1 from public.cgpu_submissions s where s.user_id=auth.uid() and s.test_id=cgpu_test_access_requests.test_id)));

create or replace function public.cgpu_admin_stop_quiz(p_test_id uuid)
returns void language plpgsql security definer set search_path=public
as $$
begin
  if not public.cgpu_is_admin() then raise exception 'Only a CGPU administrator can stop a quiz'; end if;
  update public.cgpu_tests set active=false where id=p_test_id and active=true;
  if not found then raise exception 'Quiz is not currently live'; end if;
end;
$$;
revoke all on function public.cgpu_admin_stop_quiz(uuid) from public,anon;
grant execute on function public.cgpu_admin_stop_quiz(uuid) to authenticated;

create or replace function public.cgpu_admin_review_test_access(p_request_id uuid,p_approve boolean)
returns void language plpgsql security definer set search_path=public
as $$
begin
  if not public.cgpu_is_admin() then raise exception 'Only a CGPU administrator can review retake requests'; end if;
  if p_approve is null then raise exception 'Approval decision is required'; end if;
  update public.cgpu_test_access_requests
    set state=case when p_approve then 'approved' else 'denied' end,
        resolved_at=clock_timestamp(),resolved_by=auth.uid()
    where id=p_request_id and state='pending';
  if not found then raise exception 'Request is no longer pending'; end if;
end;
$$;
revoke all on function public.cgpu_admin_review_test_access(uuid,boolean) from public,anon;
grant execute on function public.cgpu_admin_review_test_access(uuid,boolean) to authenticated;

create or replace function public.cgpu_enforce_test_attempt_access()
returns trigger language plpgsql security definer set search_path=public
as $$
declare quiz_is_active boolean; has_prior_attempt boolean; approved_request uuid;
begin
  if new.user_id is null then raise exception 'A signed-in student is required'; end if;
  if auth.uid() is not null and auth.uid()<>new.user_id and not public.cgpu_is_admin() then
    raise exception 'Submission owner does not match the signed-in student';
  end if;
  select active into quiz_is_active from public.cgpu_tests where id=new.test_id;
  if quiz_is_active is null then raise exception 'Quiz not found'; end if;
  select exists(select 1 from public.cgpu_submissions where user_id=new.user_id and test_id=new.test_id) into has_prior_attempt;
  select id into approved_request from public.cgpu_test_access_requests
    where user_id=new.user_id and test_id=new.test_id and state='approved'
    order by resolved_at asc limit 1 for update;
  if quiz_is_active and not has_prior_attempt then
    if approved_request is not null then
      update public.cgpu_test_access_requests set state='used' where id=approved_request;
    end if;
    return new;
  end if;
  if approved_request is null then
    raise exception 'This quiz is closed or already attempted. Ask the CGPU administrator for permission to try again.';
  end if;
  update public.cgpu_test_access_requests set state='used' where id=approved_request;
  return new;
end;
$$;
drop trigger if exists cgpu_submission_access_guard on public.cgpu_submissions;
create trigger cgpu_submission_access_guard before insert on public.cgpu_submissions
for each row execute function public.cgpu_enforce_test_attempt_access();
