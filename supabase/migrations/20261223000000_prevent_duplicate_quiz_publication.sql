-- Prevent a second live quiz for the same week and block concurrent duplicate publishes.
create unique index if not exists cgpu_tests_one_active_idx
  on public.cgpu_tests(active) where active;

create or replace function public.cgpu_publish_test(
  p_week integer,
  p_duration_minutes integer,
  p_title text,
  p_questions jsonb
)
returns uuid
language plpgsql
security definer
set search_path=public
as $$
declare new_test_id uuid;
begin
  if not public.cgpu_is_admin() then raise exception 'Only the CGPU administrator can publish tests'; end if;
  if p_week is null or p_week < 1 then raise exception 'Week must be a positive number'; end if;
  if p_duration_minutes is null or p_duration_minutes < 1 or p_duration_minutes > 240 then raise exception 'Duration must be between 1 and 240 minutes'; end if;
  if jsonb_typeof(p_questions) <> 'array' or jsonb_array_length(p_questions) < 1 or jsonb_array_length(p_questions) > 100 then raise exception 'A quiz must contain between 1 and 100 questions'; end if;
  if exists(select 1 from public.cgpu_tests where active=true and week=p_week) then
    raise exception 'Week % already has a live quiz. Stop the current quiz before replacing it.',p_week;
  end if;
  update public.cgpu_tests set active=false where active=true;
  insert into public.cgpu_tests(week,title,duration_minutes,questions,active)
  values(p_week,coalesce(nullif(trim(p_title),''),format('Weekly CGPU Aptitude Test – Week %s',p_week)),p_duration_minutes,p_questions,true)
  returning id into new_test_id;
  return new_test_id;
end;
$$;
revoke all on function public.cgpu_publish_test(integer,integer,text,jsonb) from public,anon;
grant execute on function public.cgpu_publish_test(integer,integer,text,jsonb) to authenticated;
