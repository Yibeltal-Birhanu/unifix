-- ============================================================================
--  001 — Week 1 identity hardening
--
--  Idempotent: safe to apply to a fresh database (after schema.sql) or to an
--  existing prototype database on every boot. Adds lockout columns, password
--  reset tokens, the platform SuperAdmin, and a second tenant for isolation
--  tests. Demo password for the new accounts: Passw0rd!
-- ============================================================================

begin;

alter table users add column if not exists failed_login_count integer not null default 0;
alter table users add column if not exists locked_until timestamptz;

create table if not exists password_reset_tokens (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid        not null references users(id) on delete cascade,
  token_hash  bytea       not null,
  expires_at  timestamptz not null,
  used_at     timestamptz,
  created_at  timestamptz not null default now(),
  constraint ux_password_reset_token_hash unique (token_hash)
);

create unique index if not exists ux_password_reset_token_hash
  on password_reset_tokens (token_hash);
create index if not exists ix_password_reset_user
  on password_reset_tokens (user_id) where used_at is null;

-- Platform operator: no tenant, cannot read any university's report content.
insert into users (id, university_id, full_name, email, password_hash)
values ('00000000-0000-0000-0000-000000000107', null,
        'Platform Operator', 'super@unifix.local',
        crypt('Passw0rd!', gen_salt('bf', 11)))
on conflict (id) do nothing;

insert into user_roles (user_id, role_id)
values ('00000000-0000-0000-0000-000000000107', 4)
on conflict do nothing;

-- Second tenant. It has users but no reports, so an isolation test can assert
-- that its admin sees an empty queue while WSU's admin sees the seeded reports.
insert into universities (id, name, code, timezone)
values ('00000000-0000-0000-0000-000000000002',
        'Dessie University', 'DU', 'Africa/Addis_Ababa')
on conflict (id) do nothing;

insert into users (id, university_id, full_name, email, password_hash)
values
  ('00000000-0000-0000-0000-000000000108', '00000000-0000-0000-0000-000000000002',
   'Dessie Admin', 'admin@du.edu.et', crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000109', '00000000-0000-0000-0000-000000000002',
   'Dessie Student', 'student@du.edu.et', crypt('Passw0rd!', gen_salt('bf', 11)))
on conflict (id) do nothing;

insert into user_roles (user_id, role_id) values
  ('00000000-0000-0000-0000-000000000108', 3),
  ('00000000-0000-0000-0000-000000000109', 1)
on conflict do nothing;

commit;
