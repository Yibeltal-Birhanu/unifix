-- OS push (FCM) per-device token registration. In-app `notifications` and
-- `notification_outbox(channel='Push')` already provide persistent inbox +
-- delivery queue; this migration only adds destination tokens.

create table if not exists schema_migrations (
  name text primary key, applied_at timestamptz not null default now()
);

do $$
begin
  if not exists (
    select 1 from pg_cast
    where castsource = 'text'::regtype and casttarget = 'outbox_channel'::regtype
  ) then
    create cast (text as outbox_channel) with inout as implicit;
  end if;
  if not exists (
    select 1 from pg_cast
    where castsource = 'text'::regtype and casttarget = 'outbox_status'::regtype
  ) then
    create cast (text as outbox_status) with inout as implicit;
  end if;
end $$;

create table if not exists device_tokens (
  id            uuid primary key default gen_random_uuid(),
  university_id uuid not null,
  user_id       uuid not null,
  platform      text not null check (platform in ('android', 'ios', 'web')),
  token         text not null unique check (char_length(token) between 1 and 4096),
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  last_seen_at  timestamptz not null default now(),
  revoked_at    timestamptz,
  constraint fk_device_tokens_user
    foreign key (user_id, university_id)
    references users (id, university_id) on delete cascade
);

create index if not exists ix_device_tokens_user
  on device_tokens (user_id) where revoked_at is null;

do $$
begin
  if not exists (select 1 from pg_trigger where tgname = 'trg_device_tokens_updated') then
    create trigger trg_device_tokens_updated
      before update on device_tokens
      for each row execute function set_updated_at();
  end if;
end $$;

insert into schema_migrations (name) values ('009_push_devices.sql')
on conflict (name) do nothing;
