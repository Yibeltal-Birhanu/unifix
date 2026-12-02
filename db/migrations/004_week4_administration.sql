-- Week 4 — Administration: assignment notifications.
--
-- EF Core maps CLR enums through a string value converter. Assignment writes a
-- notification_type row; without an implicit cast PostgreSQL rejects the resulting
-- text parameter. The other enum columns already have this cast in schema.sql.
do $$
begin
  if not exists (
    select 1
    from pg_cast
    where castsource = 'text'::regtype
      and casttarget = 'notification_type'::regtype
  ) then
    create cast (text as notification_type) with inout as implicit;
  end if;
end $$;
