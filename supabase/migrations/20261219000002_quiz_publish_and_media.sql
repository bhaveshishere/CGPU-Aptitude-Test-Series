insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values ('cgpu-quiz-media','cgpu-quiz-media',true,5242880,array['image/png','image/jpeg','image/webp','image/gif'])
on conflict (id) do update set public=true,file_size_limit=excluded.file_size_limit,allowed_mime_types=excluded.allowed_mime_types;

drop policy if exists cgpu_admin_upload_quiz_media on storage.objects;
create policy cgpu_admin_upload_quiz_media on storage.objects for insert to authenticated
with check (bucket_id='cgpu-quiz-media' and public.cgpu_is_admin());
drop policy if exists cgpu_admin_update_quiz_media on storage.objects;
create policy cgpu_admin_update_quiz_media on storage.objects for update to authenticated
using (bucket_id='cgpu-quiz-media' and public.cgpu_is_admin())
with check (bucket_id='cgpu-quiz-media' and public.cgpu_is_admin());

create or replace function public.cgpu_publish_test(p_week integer,p_duration_minutes integer,p_title text,p_questions jsonb)
returns uuid language plpgsql security definer set search_path=public
as $$
declare new_test_id uuid;
begin
  if not public.cgpu_is_admin() then raise exception 'Only the CGPU administrator can publish tests'; end if;
  if p_week is null or p_week < 1 then raise exception 'Week must be a positive number'; end if;
  if p_duration_minutes is null or p_duration_minutes < 1 or p_duration_minutes > 240 then raise exception 'Duration must be between 1 and 240 minutes'; end if;
  if jsonb_typeof(p_questions) <> 'array' or jsonb_array_length(p_questions) <> 25 then raise exception 'A weekly batch must contain exactly 25 questions'; end if;
  update public.cgpu_tests set active=false where active=true;
  insert into public.cgpu_tests(week,title,duration_minutes,questions,active)
  values(p_week,coalesce(nullif(trim(p_title),''),format('Weekly CGPU Aptitude Test – Week %s',p_week)),p_duration_minutes,p_questions,true)
  returning id into new_test_id;
  return new_test_id;
end;
$$;
revoke all on function public.cgpu_publish_test(integer,integer,text,jsonb) from public,anon;
grant execute on function public.cgpu_publish_test(integer,integer,text,jsonb) to authenticated;
