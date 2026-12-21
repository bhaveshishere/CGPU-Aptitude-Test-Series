-- One private, one-time missed-week grace shield per calendar semester.
create table if not exists public.cgpu_streak_shields (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  test_id uuid not null references public.cgpu_tests(id) on delete cascade,
  semester_key text not null,
  used_at timestamptz not null default now(),
  unique(user_id, semester_key),
  unique(user_id, test_id)
);
alter table public.cgpu_streak_shields enable row level security;
drop policy if exists streak_shields_read_self on public.cgpu_streak_shields;
create policy streak_shields_read_self on public.cgpu_streak_shields for select to authenticated using (user_id=auth.uid());

create or replace function public.cgpu_use_streak_shield(p_test_id uuid)
returns void language plpgsql security definer set search_path=public
as $$
declare quiz_week integer; quiz_is_active boolean; quiz_created timestamptz; semester text;
begin
  if auth.uid() is null then raise exception 'Sign in to use a streak shield'; end if;
  select week,active,created_at into quiz_week,quiz_is_active,quiz_created
    from public.cgpu_tests where id=p_test_id for share;
  if not found or quiz_is_active then raise exception 'A grace shield can only cover a closed quiz week'; end if;
  if exists(select 1 from public.cgpu_submissions where user_id=auth.uid() and test_id=p_test_id) then
    raise exception 'You submitted this week already; no shield is needed';
  end if;
  semester := to_char(quiz_created,'YYYY') || case when extract(month from quiz_created)<7 then '-S1' else '-S2' end;
  insert into public.cgpu_streak_shields(user_id,test_id,semester_key)
    values(auth.uid(),p_test_id,semester);
exception when unique_violation then
  raise exception 'Your one streak shield for % has already been used', semester;
end;
$$;
revoke all on function public.cgpu_use_streak_shield(uuid) from public,anon;
grant execute on function public.cgpu_use_streak_shield(uuid) to authenticated;
