alter table public.cgpu_ranklists add column if not exists badges text[] not null default '{}'::text[];
alter table public.cgpu_ranklists add column if not exists total_questions integer not null default 25 check (total_questions between 1 and 100);
alter table public.cgpu_ranklists drop constraint if exists cgpu_ranklists_score_check;
alter table public.cgpu_ranklists add constraint cgpu_ranklists_score_check check (score between 0 and 100);

create or replace function public.cgpu_publish_week_ranklist(p_week integer)
returns integer language plpgsql security definer set search_path=public
as $$
declare published_count integer;
begin
  if not public.cgpu_is_admin() then raise exception 'Only the CGPU administrator can publish a ranklist'; end if;
  if p_week is null or p_week < 1 then raise exception 'Week must be a positive number'; end if;
  delete from public.cgpu_ranklists where week=p_week;
  with best as (
    select distinct on (s.user_id) s.user_id,s.full_name,s.score,s.submitted_at,s.duration_seconds,s.query,t.duration_minutes,
      greatest(jsonb_array_length(t.questions),1) as total
    from public.cgpu_submissions s join public.cgpu_tests t on t.id=s.test_id
    where t.week=p_week and s.leaderboard_opt_in=true and s.user_id is not null
    order by s.user_id,s.score desc,s.submitted_at asc
  ), ranked as (
    select best.*,row_number() over(order by score desc,submitted_at asc)::integer as pos,
      count(*) over()::integer as cohort_size from best
  )
  insert into public.cgpu_ranklists(week,rank_position,display_name,score,total_questions,badges)
  select p_week,pos,
    case when nullif(trim(full_name),'') is null then 'Student'
      when position(' ' in trim(full_name))>0 then split_part(trim(full_name),' ',1)||' '||left(split_part(trim(full_name),' ',array_length(string_to_array(trim(full_name),' '),1)),1)||'.'
      else left(trim(full_name),1)||'•••' end,
    score,total,
    array_remove(array[
      case when duration_seconds<=duration_minutes*60*0.65 and score::numeric/total>=0.70 then 'Speed Demon' end,
      case when nullif(trim(query),'') is null then 'Zero-Query Finisher' end,
      case when pos<=greatest(1,ceil(cohort_size*0.10)::integer) then 'Top Decile' end,
      case when exists(select 1 from public.cgpu_submissions old join public.cgpu_tests prior on prior.id=old.test_id
        where old.user_id=ranked.user_id and prior.week<p_week
          and old.score::numeric/greatest(jsonb_array_length(prior.questions),1)<ranked.score::numeric/ranked.total)
        then 'Comeback Arc' end
    ],null)
  from ranked order by pos;
  get diagnostics published_count=row_count;
  return published_count;
end;
$$;
revoke all on function public.cgpu_publish_week_ranklist(integer) from public,anon;
grant execute on function public.cgpu_publish_week_ranklist(integer) to authenticated;
