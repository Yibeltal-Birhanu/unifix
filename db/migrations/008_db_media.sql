-- Store processed uploaded images in Postgres instead of requiring local disk.
-- Existing report_media rows are unchanged; previously missing files cannot be
-- reconstructed. New uploads write bytes into media_content.

create table if not exists schema_migrations (
  name text primary key, applied_at timestamptz not null default now()
);

create table if not exists media_content (
  storage_key  text primary key,
  content      bytea not null check (octet_length(content) > 0),
  content_type text not null check (content_type in ('image/jpeg', 'image/png', 'image/webp')),
  created_at   timestamptz not null default now()
);

insert into schema_migrations (name) values ('008_db_media.sql')
on conflict (name) do nothing;
