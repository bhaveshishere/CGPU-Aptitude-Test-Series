alter table public.cgpu_submissions
  add column if not exists leaderboard_opt_in boolean not null default false;

create table if not exists public.cgpu_ranklists (
  week integer not null check (week > 0),
  rank_position integer not null check (rank_position > 0),
  display_name text not null,
  score integer not null check (score between 0 and 25),
  published_at timestamptz not null default now(),
  primary key (week, rank_position)
);
alter table public.cgpu_ranklists enable row level security;
drop policy if exists ranklists_public_read on public.cgpu_ranklists;
create policy ranklists_public_read on public.cgpu_ranklists for select to anon, authenticated using (true);

create or replace function public.cgpu_publish_week_ranklist(p_week integer)
returns integer
language plpgsql security definer set search_path=public
as $$
declare published_count integer;
begin
  if not public.cgpu_is_admin() then
    raise exception 'Only the CGPU administrator can publish a ranklist';
  end if;
  if p_week is null or p_week < 1 then
    raise exception 'Week must be a positive number';
  end if;

  delete from public.cgpu_ranklists where week=p_week;
  insert into public.cgpu_ranklists(week,rank_position,display_name,score)
  select p_week,
         row_number() over(order by best.score desc, best.submitted_at asc)::integer,
         case
           when nullif(trim(best.full_name),'') is null then 'Student'
           when position(' ' in trim(best.full_name)) > 0 then
             split_part(trim(best.full_name),' ',1) || ' ' || left(split_part(trim(best.full_name),' ',array_length(string_to_array(trim(best.full_name),' '),1)),1) || '.'
           else left(trim(best.full_name),1) || '•••'
         end,
         best.score
  from (
    select distinct on (s.user_id) s.user_id,s.full_name,s.score,s.submitted_at
    from public.cgpu_submissions s
    join public.cgpu_tests t on t.id=s.test_id
    where t.week=p_week and s.leaderboard_opt_in=true and s.user_id is not null
    order by s.user_id,s.score desc,s.submitted_at asc
  ) best
  order by best.score desc,best.submitted_at asc;
  get diagnostics published_count = row_count;
  return published_count;
end;
$$;
revoke all on function public.cgpu_publish_week_ranklist(integer) from public, anon;
grant execute on function public.cgpu_publish_week_ranklist(integer) to authenticated;
