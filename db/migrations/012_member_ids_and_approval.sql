-- 012_member_ids_and_approval.sql
-- Self-service admission for university members.
--
--  * users.student_id becomes users.university_id_number: the value is a
--    university-issued membership number (UGR-<code>-<serial> for students,
--    TEA-<code>-<serial> for teachers) and is what members sign in with.
--    The format and the prefix-to-role binding are validated in the application
--    (MemberIdRules) because roles live in another table, so no CHECK here.
--  * users.approval_status is the admission gate: every self-registered account
--    is 'Pending' and cannot obtain a token until a university admin approves it.
--    Admin-created accounts stay 'Approved' (the admin already vouched).
--  * universities.join_code is the shared sign-up code a community member must
--    present. Null means community sign-up is closed at that university.
begin;

-- The API creates this table before replaying migrations; create it here too so the
-- documented manual psql sequence works on a fresh database.
create table if not exists schema_migrations (
  name text primary key, applied_at timestamptz not null default now()
);

do $$
begin
  if exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'users' and column_name = 'student_id'
  ) and not exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'users' and column_name = 'university_id_number'
  ) then
    alter table users rename column student_id to university_id_number;
  end if;
end $$;

-- Normalise the documented legacy student-id shape (WSU/1234/15) to the new
-- membership-number shape (UGR-WSU-1234). The old column was student-only, so
-- every legacy value belongs to a student, hence the UGR prefix. Values that do
-- not match the pattern are left alone: they simply cannot be used to sign in
-- and stay usable through the email address.
update users
set university_id_number = 'UGR-' || split_part(university_id_number, '/', 1)
                                 || '-' || split_part(university_id_number, '/', 2)
where university_id_number ~ '^[A-Z]{3}/[0-9]+/[0-9]+$';

alter table users
  add column if not exists approval_status text not null default 'Approved',
  add column if not exists approved_by uuid references users(id),
  add column if not exists approved_at timestamptz;

alter table users drop constraint if exists ck_users_approval_status;
alter table users
  add constraint ck_users_approval_status
  check (approval_status in ('Approved', 'Pending', 'Rejected'));

create unique index if not exists ux_users_university_id_number
  on users (university_id, university_id_number)
  where deleted_at is null and university_id_number is not null;

alter table universities add column if not exists join_code text;
alter table universities drop constraint if exists ck_universities_join_code;
alter table universities
  add constraint ck_universities_join_code
  check (join_code is null or join_code ~ '^[A-Z0-9]{6,32}$');

insert into schema_migrations (name) values ('012_member_ids_and_approval.sql')
on conflict (name) do nothing;

commit;
