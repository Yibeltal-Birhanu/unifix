-- Week 4 — Technician department membership.
--
-- The assignment panel should only offer technicians that belong to the selected
-- department. This adds the membership column, gives the seeded technicians their
-- departments and adds more technicians so each department has at least two.
begin;

-- The API creates this table before replaying migrations; create it here too so the
-- documented manual psql sequence works on a fresh database.
create table if not exists schema_migrations (
  name text primary key, applied_at timestamptz not null default now()
);

alter table users add column if not exists department_id uuid;

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'fk_users_department'
      and conrelid = 'users'::regclass
  ) then
    alter table users
      add constraint fk_users_department
        foreign key (department_id, university_id)
        references departments (id, university_id)
        on delete set null (department_id);
  end if;
end $$;

create index if not exists ix_users_department
  on users (department_id) where department_id is not null;

-- Original technicians: match the departments already used by the demo reports.
update users set department_id = '00000000-0000-0000-0000-000000000201'
  where id = '00000000-0000-0000-0000-000000000102' and department_id is null;
update users set department_id = '00000000-0000-0000-0000-000000000202'
  where id = '00000000-0000-0000-0000-000000000103' and department_id is null;
update users set department_id = '00000000-0000-0000-0000-000000000203'
  where id = '00000000-0000-0000-0000-000000000104' and department_id is null;

insert into users (id, university_id, department_id, full_name, email, phone, password_hash) values
  ('00000000-0000-0000-0000-000000000110', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000201', 'Abel Tsegaye',      'abel.tech@wsu.edu.et',       '+251911000110', crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000111', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000201', 'Firehiwot Mengiste','firehiwot.tech@wsu.edu.et', '+251911000111', crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000112', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000202', 'Kaleb Abay',        'kaleb.tech@wsu.edu.et',      '+251911000112', crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000113', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000202', 'Samrawit Fikru',    'samrawit.tech@wsu.edu.et',   '+251911000113', crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000114', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000203', 'Biniam Haile',      'biniam.tech@wsu.edu.et',     '+251911000114', crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000115', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000203', 'Ruth Amare',        'ruth.tech@wsu.edu.et',       '+251911000115', crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000116', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000204', 'Netsanet Kassa',    'netsanet.tech@wsu.edu.et',   '+251911000116', crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000117', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000205', 'Elias Teshome',     'elias.tech@wsu.edu.et',      '+251911000117', crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000118', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000204', 'Tigist Bayu',      'tigist.tech@wsu.edu.et',     '+251911000118', crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000119', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000204', 'Amanuel Zewdu',    'amanuel.tech@wsu.edu.et',    '+251911000119', crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000120', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000205', 'Senayit Gebre',    'senayit.tech@wsu.edu.et',    '+251911000120', crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000121', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000205', 'Daniel Worku',     'daniel.tech@wsu.edu.et',     '+251911000121', crypt('Passw0rd!', gen_salt('bf', 11)))
on conflict (id) do nothing;

insert into user_roles (user_id, role_id) values
  ('00000000-0000-0000-0000-000000000110', 2),
  ('00000000-0000-0000-0000-000000000111', 2),
  ('00000000-0000-0000-0000-000000000112', 2),
  ('00000000-0000-0000-0000-000000000113', 2),
  ('00000000-0000-0000-0000-000000000114', 2),
  ('00000000-0000-0000-0000-000000000115', 2),
  ('00000000-0000-0000-0000-000000000116', 2),
  ('00000000-0000-0000-0000-000000000117', 2),
  ('00000000-0000-0000-0000-000000000118', 2),
  ('00000000-0000-0000-0000-000000000119', 2),
  ('00000000-0000-0000-0000-000000000120', 2),
  ('00000000-0000-0000-0000-000000000121', 2)
on conflict do nothing;

insert into schema_migrations (name) values ('005_technician_departments.sql')
on conflict (name) do nothing;

commit;
