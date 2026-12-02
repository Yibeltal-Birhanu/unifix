-- Week 3 — Reporting: fast duplicate hints.
--
-- The student form warns when an open report already exists at the same location for
-- the same category. The partial index covers exactly the "open" status set used by
-- GET /reports/duplicate-hint and by the mobile Open filter.
create index if not exists ix_reports_duplicate_open
  on reports (university_id, location_id, category_id, submitted_at desc)
  where status in ('Submitted', 'UnderReview', 'Assigned', 'InProgress', 'OnHold', 'PendingVerification', 'Reopened');

comment on index ix_reports_duplicate_open is
  'open reports by room and category, for the duplicate hint';
