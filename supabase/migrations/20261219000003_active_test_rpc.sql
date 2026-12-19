create or replace function public.cgpu_get_active_test()
returns table(id uuid,week integer,duration_minutes integer,title text,questions jsonb,created_at timestamptz)
language sql stable security definer set search_path=public
as $$
  select t.id,t.week,t.duration_minutes,t.title,t.questions,t.created_at
  from public.cgpu_tests t
  where t.active=true
  order by t.week desc,t.created_at desc
  limit 1;
$$;
revoke all on function public.cgpu_get_active_test() from public,anon;
grant execute on function public.cgpu_get_active_test() to authenticated;
