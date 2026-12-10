-- 010_report_duplicates.sql
-- Link duplicate reports to a canonical master report. Duplicates remain as audit
-- records (rejected with reason) but reporters/followers receive master updates.

alter table reports
  add column if not exists duplicate_of_report_id uuid;

do $$
begin
  if not exists (
    select 1 from pg_constraint where conname = 'fk_reports_duplicate_of'
  ) then
    alter table reports
      add constraint fk_reports_duplicate_of
      foreign key (duplicate_of_report_id, university_id)
      references reports (id, university_id)
      on delete restrict;
  end if;
end $$;

do $$
begin
  if not exists (
    select 1 from pg_constraint where conname = 'ck_reports_duplicate_not_self'
  ) then
    alter table reports
      add constraint ck_reports_duplicate_not_self
      check (duplicate_of_report_id is null or duplicate_of_report_id <> id);
  end if;
end $$;

create index if not exists ix_reports_duplicate_of
  on reports (duplicate_of_report_id)
  where duplicate_of_report_id is not null;

comment on column reports.duplicate_of_report_id is
  'Canonical report this report was merged into as a duplicate; same-university FK enforced.';
