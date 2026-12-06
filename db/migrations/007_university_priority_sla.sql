-- Admin-configurable per-university priority SLA hours.
-- Existing rows receive the documented defaults (4, 24, 72, 168).

create table if not exists schema_migrations (
  name text primary key, applied_at timestamptz not null default now()
);

alter table universities
  add column if not exists urgent_sla_hours integer not null default 4,
  add column if not exists high_sla_hours   integer not null default 24,
  add column if not exists normal_sla_hours integer not null default 72,
  add column if not exists low_sla_hours    integer not null default 168;

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'ck_universities_urgent_sla') then
    alter table universities add constraint ck_universities_urgent_sla check (urgent_sla_hours between 1 and 8760);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'ck_universities_high_sla') then
    alter table universities add constraint ck_universities_high_sla check (high_sla_hours between 1 and 8760);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'ck_universities_normal_sla') then
    alter table universities add constraint ck_universities_normal_sla check (normal_sla_hours between 1 and 8760);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'ck_universities_low_sla') then
    alter table universities add constraint ck_universities_low_sla check (low_sla_hours between 1 and 8760);
  end if;
end $$;

insert into schema_migrations (name) values ('007_university_priority_sla.sql')
on conflict (name) do nothing;
