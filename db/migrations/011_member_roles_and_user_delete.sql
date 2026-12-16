-- 011_member_roles_and_user_delete.sql
-- University-member reporting roles. The reporting app is for anyone with a
-- university ID (student, teacher, community worker), not students only.
-- Also backs the admin account delete action (soft delete via users.deleted_at,
-- because reports.reporter_id is on delete restrict and history is preserved).

alter type user_role add value if not exists 'Teacher';
alter type user_role add value if not exists 'CommunityWorker';

insert into roles (id, name, description) values
  (5, 'Teacher',         'University teacher, reports problems'),
  (6, 'CommunityWorker', 'University community worker, reports problems')
on conflict (id) do nothing;
