-- Week 5 — Technician application: work update enum support.
--
-- The work_updates table already exists in db/schema.sql, so no table migration is
-- needed. EF Core maps WorkUpdateType through a string value converter, which needs
-- an implicit text -> enum cast just like the other enum columns.

create table if not exists schema_migrations (
  name text primary key, applied_at timestamptz not null default now()
);

do $$
begin
  if not exists (
    select 1
    from pg_cast
    where castsource = 'text'::regtype
      and casttarget = 'work_update_type'::regtype
  ) then
    create cast (text as work_update_type) with inout as implicit;
  end if;
end $$;

insert into schema_migrations (name) values ('006_work_update_type_cast.sql')
on conflict (name) do nothing;
