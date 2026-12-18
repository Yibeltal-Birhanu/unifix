-- 011_member_roles_and_user_delete.sql
-- University-member reporting roles. The reporting app is for anyone with a
-- university ID (student, teacher, community worker), not students only.
-- Also backs the admin account delete action (soft delete via users.deleted_at,
-- because reports.reporter_id is on delete restrict and history is preserved).
--
-- Deliberately NOT wrapped in a transaction: PostgreSQL rejects "unsafe use of
-- new value" when an enum value added by ALTER TYPE is used in the same
-- transaction, which these role inserts do.

-- The API creates this table before replaying migrations; create it here too so the
-- documented manual psql sequence works on a fresh database.
create table if not exists schema_migrations (
  name text primary key, applied_at timestamptz not null default now()
);

alter type user_role add value if not exists 'Teacher';
alter type user_role add value if not exists 'CommunityWorker';

insert into roles (id, name, description) values
  (5, 'Teacher',         'University teacher, reports problems'),
  (6, 'CommunityWorker', 'University community worker, reports problems')
on conflict (id) do nothing;

insert into schema_migrations (name) values ('011_member_roles_and_user_delete.sql')
on conflict (name) do nothing;
