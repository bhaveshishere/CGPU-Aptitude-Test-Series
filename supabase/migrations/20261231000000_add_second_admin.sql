-- Grant the existing CGPU account admin access and preserve it for future profile creation.
-- This changes authorization only; it does not modify any account password.

create or replace function public.cgpu_new_profile()
returns trigger language plpgsql security definer set search_path=public
as $$
begin
  insert into public.cgpu_profiles(user_id,email,role)
  values(
    new.id,
    lower(new.email),
    case
      when lower(new.email) in ('bhaxvex11@gmail.com','krishnapriya9101@gmail.com') then 'admin'
      else 'student'
    end
  )
  on conflict(user_id) do update
    set email=excluded.email,
        role=case when excluded.email in ('bhaxvex11@gmail.com','krishnapriya9101@gmail.com')
          then 'admin' else public.cgpu_profiles.role end;
  return new;
end;
$$;

do $$
begin
  if not exists (
    select 1 from auth.users where lower(email)='krishnapriya9101@gmail.com'
  ) then
    raise exception 'Cannot grant admin access: krishnapriya9101@gmail.com was not found in auth.users';
  end if;
end;
$$;

insert into public.cgpu_profiles(user_id,email,role)
select id, lower(email), 'admin'
from auth.users
where lower(email)='krishnapriya9101@gmail.com'
on conflict(user_id) do update
  set email=excluded.email,
      role='admin';
