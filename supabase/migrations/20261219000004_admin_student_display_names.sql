-- Let administrators resolve pending retake-request IDs to account names without
-- exposing auth.users metadata to students or granting direct table access.
create or replace function public.cgpu_admin_student_names()
returns table(user_id uuid, full_name text)
language sql
stable
security definer
set search_path = public, auth
as $$
  select u.id,
         coalesce(nullif(trim(u.raw_user_meta_data->>'full_name'), ''), nullif(split_part(u.email, '@', 1), ''))
  from auth.users u
  where public.cgpu_is_admin();
$$;
revoke all on function public.cgpu_admin_student_names() from public;
grant execute on function public.cgpu_admin_student_names() to authenticated;
