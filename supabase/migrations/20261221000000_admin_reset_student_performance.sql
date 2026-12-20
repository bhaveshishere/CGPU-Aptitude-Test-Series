-- Admin-only performance reset. Reset marker also invalidates any saved local attempt on next sign-in.
alter table public.cgpu_profiles
  add column if not exists performance_reset_at timestamptz;

create or replace function public.cgpu_admin_reset_student(p_user_id uuid)
returns integer
language plpgsql
security definer
set search_path=public
as $$
declare
  deleted_count integer;
  affected_week integer;
  affected_weeks integer[];
begin
  if not public.cgpu_is_admin() then
    raise exception 'Only a CGPU administrator can reset student performance';
  end if;
  if p_user_id is null or not exists(select 1 from public.cgpu_profiles where user_id=p_user_id and role='student') then
    raise exception 'Student account not found';
  end if;

  select array_agg(distinct t.week)
    into affected_weeks
    from public.cgpu_submissions s
    join public.cgpu_tests t on t.id=s.test_id
    where s.user_id=p_user_id;

  delete from public.cgpu_submissions where user_id=p_user_id;
  get diagnostics deleted_count = row_count;

  update public.cgpu_profiles
    set performance_reset_at=clock_timestamp()
    where user_id=p_user_id;

  for affected_week in select unnest(coalesce(affected_weeks,array[]::integer[])) loop
    if exists(select 1 from public.cgpu_ranklists where week=affected_week) then
      perform public.cgpu_publish_week_ranklist(affected_week);
    end if;
  end loop;

  return deleted_count;
end;
$$;
revoke all on function public.cgpu_admin_reset_student(uuid) from public, anon;
grant execute on function public.cgpu_admin_reset_student(uuid) to authenticated;
