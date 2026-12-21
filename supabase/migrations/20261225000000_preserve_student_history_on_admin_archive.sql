-- Admin archives disappear from live admin activity, but remain visible to their owners as private history.
alter table public.cgpu_submissions add column if not exists archived_at timestamptz;
create index if not exists cgpu_submissions_active_test_idx
  on public.cgpu_submissions(test_id,submitted_at desc) where archived_at is null;

create or replace function public.cgpu_admin_archive_quiz_and_clear_activity(
  p_test_id uuid,
  p_storage_path text,
  p_total_questions integer,
  p_total_students integer,
  p_submission_count integer,
  p_overall_percent numeric
)
returns uuid language plpgsql security definer set search_path=public
as $$
declare quiz_week integer; is_live boolean; archive_id uuid; current_submissions integer;
begin
  if not public.cgpu_is_admin() then raise exception 'Only a CGPU administrator can archive quiz activity'; end if;
  select week,active into quiz_week,is_live from public.cgpu_tests where id=p_test_id for update;
  if not found then raise exception 'Quiz not found'; end if;
  if is_live then raise exception 'Stop the quiz before archiving its activity'; end if;
  if p_test_id is null or p_storage_path is null or p_total_questions < 0 or p_total_students < 0 or p_submission_count < 0 or p_overall_percent < 0 or p_overall_percent > 100 then
    raise exception 'Report metadata is invalid';
  end if;
  if not exists(select 1 from storage.objects where bucket_id='cgpu-quiz-reports' and name=p_storage_path) then
    raise exception 'The report PDF must be uploaded before clearing quiz activity';
  end if;
  select count(*) into current_submissions from public.cgpu_submissions where test_id=p_test_id and archived_at is null;
  if current_submissions<>p_submission_count then raise exception 'New submissions arrived while the report was being prepared. Generate the report again before clearing activity'; end if;
  insert into public.cgpu_quiz_report_archives(test_id,storage_path,total_questions,total_students,overall_percent)
  values(p_test_id,p_storage_path,p_total_questions,p_total_students,p_overall_percent)
  returning id into archive_id;
  update public.cgpu_tests set archived_at=clock_timestamp() where id=p_test_id;
  delete from public.cgpu_test_access_requests where test_id=p_test_id;
  update public.cgpu_submissions set archived_at=clock_timestamp() where test_id=p_test_id and archived_at is null;
  delete from public.cgpu_ranklists where week=quiz_week;
  return archive_id;
end;
$$;
revoke all on function public.cgpu_admin_archive_quiz_and_clear_activity(uuid,text,integer,integer,integer,numeric) from public,anon;
grant execute on function public.cgpu_admin_archive_quiz_and_clear_activity(uuid,text,integer,integer,integer,numeric) to authenticated;

-- Rebuilding a board must not reintroduce scores from previously archived admin activity.
create or replace function public.cgpu_publish_week_ranklist(p_week integer)
returns integer
language plpgsql security definer set search_path=public
as $$
declare published_count integer;
begin
  if not public.cgpu_is_admin() then raise exception 'Only the CGPU administrator can publish a ranklist'; end if;
  if p_week is null or p_week < 1 then raise exception 'Week must be a positive number'; end if;
  delete from public.cgpu_ranklists where week=p_week;
  insert into public.cgpu_ranklists(week,rank_position,display_name,score)
  select p_week,
         row_number() over(order by best.score desc,best.submitted_at asc)::integer,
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
    where t.week=p_week and s.leaderboard_opt_in=true and s.user_id is not null and s.archived_at is null
    order by s.user_id,s.score desc,s.submitted_at asc
  ) best
  order by best.score desc,best.submitted_at asc;
  get diagnostics published_count = row_count;
  return published_count;
end;
$$;
revoke all on function public.cgpu_publish_week_ranklist(integer) from public,anon;
grant execute on function public.cgpu_publish_week_ranklist(integer) to authenticated;
