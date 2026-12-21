-- Keep a private, durable PDF archive for every activity-clearing cycle.
alter table public.cgpu_tests add column if not exists archived_at timestamptz;

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('cgpu-quiz-reports','cgpu-quiz-reports',false,52428800,array['application/pdf'])
on conflict(id) do update set public=false,allowed_mime_types=array['application/pdf'];

drop policy if exists cgpu_quiz_reports_admin_all on storage.objects;
create policy cgpu_quiz_reports_admin_all on storage.objects
for all to authenticated
using (bucket_id='cgpu-quiz-reports' and public.cgpu_is_admin())
with check (bucket_id='cgpu-quiz-reports' and public.cgpu_is_admin());

create table if not exists public.cgpu_quiz_report_archives (
  id uuid primary key default gen_random_uuid(),
  test_id uuid not null references public.cgpu_tests(id) on delete cascade,
  storage_path text not null unique,
  total_questions integer not null check (total_questions >= 0),
  total_students integer not null check (total_students >= 0),
  overall_percent numeric(5,2) not null check (overall_percent between 0 and 100),
  archived_at timestamptz not null default now()
);
alter table public.cgpu_quiz_report_archives enable row level security;
grant select on public.cgpu_quiz_report_archives to authenticated;
drop policy if exists cgpu_quiz_report_archives_admin_read on public.cgpu_quiz_report_archives;
create policy cgpu_quiz_report_archives_admin_read on public.cgpu_quiz_report_archives
for select to authenticated using (public.cgpu_is_admin());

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
  if p_test_id is null or p_storage_path is null or p_total_questions < 0 or p_total_students < 0 or p_overall_percent < 0 or p_overall_percent > 100 then
    raise exception 'Report metadata is invalid';
  end if;
  if not exists(select 1 from storage.objects where bucket_id='cgpu-quiz-reports' and name=p_storage_path) then
    raise exception 'The report PDF must be uploaded before clearing quiz activity';
  end if;
  select count(*) into current_submissions from public.cgpu_submissions where test_id=p_test_id;
  if current_submissions<>p_submission_count then raise exception 'New submissions arrived while the report was being prepared. Generate the report again before clearing activity'; end if;
  insert into public.cgpu_quiz_report_archives(test_id,storage_path,total_questions,total_students,overall_percent)
  values(p_test_id,p_storage_path,p_total_questions,p_total_students,p_overall_percent)
  returning id into archive_id;
  update public.cgpu_tests set archived_at=clock_timestamp() where id=p_test_id;
  delete from public.cgpu_test_access_requests where test_id=p_test_id;
  delete from public.cgpu_submissions where test_id=p_test_id;
  delete from public.cgpu_ranklists where week=quiz_week;
  return archive_id;
end;
$$;
revoke all on function public.cgpu_admin_archive_quiz_and_clear_activity(uuid,text,integer,integer,integer,numeric) from public,anon;
grant execute on function public.cgpu_admin_archive_quiz_and_clear_activity(uuid,text,integer,integer,integer,numeric) to authenticated;
