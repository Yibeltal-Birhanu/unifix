-- Week 2 — Facilities and QR: printable A6 labels.
--
-- The raw token is never persisted. The rendered PDF is stored instead so an admin can
-- reprint a label without a second token being issued. Seeded/demo codes have no PDF and
-- return 404 label_not_found until they are rotated.
alter table facility_qr_codes
  add column if not exists label_pdf bytea;

comment on column facility_qr_codes.label_pdf is
  'A6 label rendered at issuance; admin/tenant scoped';

-- Align the support-hint comment with the generator (last five characters).
comment on column facility_qr_codes.token_hint is
  'last 5 characters of the printed token, for support calls';
