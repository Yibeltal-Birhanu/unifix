-- ============================================================================
--  UniFix — PostgreSQL schema v1.0
--  Target: PostgreSQL 16+ (uses ON DELETE SET NULL column lists, available since 15)
--
--  Design notes
--  ------------
--  * Every tenant-owned table carries university_id, and composite foreign keys
--    guarantee a child row can never reference a parent in another university.
--  * reports.row_version is not a column: the API uses updated_at as an
--    optimistic-concurrency token (returned as an opaque string to clients).
--  * report_history is append-only, enforced by trigger.
--  * Only one active assignment per report and one active QR code per location,
--    enforced by partial unique indexes.
--  * Run inside a transaction; this file is idempotent only on a fresh database.
-- ============================================================================

begin;

create extension if not exists pgcrypto;   -- gen_random_uuid(), digest(), crypt()
create extension if not exists citext;     -- case-insensitive email

-- ---------------------------------------------------------------------------
-- Enumerated types
-- ---------------------------------------------------------------------------
create type user_role as enum ('Student', 'Technician', 'Admin', 'SuperAdmin', 'Teacher', 'CommunityWorker');

create type report_status as enum (
  'Submitted',          -- student submitted, untouched
  'UnderReview',        -- admin triaging
  'Assigned',           -- department + technician chosen
  'InProgress',         -- technician working
  'OnHold',             -- blocked: parts, access, external dependency
  'PendingVerification',-- technician reports done, admin must verify
  'Resolved',           -- admin verified, closed
  'Rejected',           -- invalid / duplicate / out of scope
  'Reopened',           -- resolved problem came back
  'Withdrawn'           -- student cancelled before work started
);

create type priority_level as enum ('Low', 'Normal', 'High', 'Urgent');

create type location_type as enum ('Building', 'Floor', 'Room', 'Facility');

create type media_kind as enum ('Problem', 'Completion');

-- EF Core maps CLR enums through a string value converter. These implicit casts
-- let PostgreSQL accept the resulting text parameters in enum columns and
-- predicates without littering the application with explicit SQL casts.
create cast (text as user_role) with inout as implicit;
create cast (text as report_status) with inout as implicit;
create cast (text as priority_level) with inout as implicit;
create cast (text as location_type) with inout as implicit;
create cast (text as media_kind) with inout as implicit;

create type work_update_type as enum ('Note', 'StatusChange', 'Hold', 'Resume');
create cast (text as work_update_type) with inout as implicit;

create type notification_type as enum (
  'ReportSubmitted', 'ReportAssigned', 'StatusChanged',
  'ReportResolved', 'ReportRejected', 'NewComment'
);
create cast (text as notification_type) with inout as implicit;

create type outbox_channel as enum ('Push', 'Email');
create cast (text as outbox_channel) with inout as implicit;

create type outbox_status as enum ('Pending', 'Sent', 'Failed', 'Abandoned');
create cast (text as outbox_status) with inout as implicit;

-- ---------------------------------------------------------------------------
-- Shared trigger helpers
-- ---------------------------------------------------------------------------
create function set_updated_at() returns trigger
language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create function forbid_mutation() returns trigger
language plpgsql as $$
begin
  raise exception 'Table % is append-only (% blocked)', tg_table_name, tg_op;
end;
$$;

-- ---------------------------------------------------------------------------
-- Tenancy
-- ---------------------------------------------------------------------------
create table universities (
  id               uuid primary key default gen_random_uuid(),
  name             text        not null,
  code             text        not null,                -- 'WSU' — used in report references
  timezone         text        not null default 'Africa/Addis_Ababa',
  logo_key         text,
  -- Shared sign-up code for community members. Null means community sign-up is
  -- closed at this university; an admin must publish a code to open it.
  join_code        text,
  urgent_sla_hours integer     not null default 4,
  high_sla_hours   integer     not null default 24,
  normal_sla_hours integer     not null default 72,
  low_sla_hours    integer     not null default 168,
  is_active        boolean     not null default true,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  constraint ux_universities_code unique (code),
  constraint ck_universities_code check (code ~ '^[A-Z]{2,8}$'),
  constraint ck_universities_join_code check (join_code is null or join_code ~ '^[A-Z0-9]{6,32}$'),
  constraint ck_universities_urgent_sla check (urgent_sla_hours between 1 and 8760),
  constraint ck_universities_high_sla check (high_sla_hours between 1 and 8760),
  constraint ck_universities_normal_sla check (normal_sla_hours between 1 and 8760),
  constraint ck_universities_low_sla check (low_sla_hours between 1 and 8760)
);

create trigger trg_universities_updated
  before update on universities
  for each row execute function set_updated_at();

-- Per-tenant monotonic counters (report references, future invoice numbers, ...)
create table university_counters (
  university_id uuid   not null references universities(id) on delete cascade,
  counter_name  text   not null,
  value         bigint not null default 0,
  primary key (university_id, counter_name)
);

create function next_report_reference(p_university_id uuid, p_year int)
returns text
language plpgsql as $$
declare
  v_value bigint;
  v_code  text;
begin
  insert into university_counters (university_id, counter_name, value)
  values (p_university_id, 'report:' || p_year, 1)
  on conflict (university_id, counter_name)
  do update set value = university_counters.value + 1
  returning value into v_value;

  select code into v_code from universities where id = p_university_id;
  if v_code is null then
    raise exception 'Unknown university %', p_university_id;
  end if;

  return v_code || '-' || p_year || '-' || lpad(v_value::text, 6, '0');
end;
$$;

-- ---------------------------------------------------------------------------
-- Identity and access
-- ---------------------------------------------------------------------------
create table roles (
  id   smallint primary key,
  name user_role not null unique,
  description text
);

insert into roles (id, name, description) values
  (1, 'Student',        'Reports problems, tracks own reports'),
  (2, 'Technician',     'Works assigned tasks'),
  (3, 'Admin',          'University-scoped administration'),
  (4, 'SuperAdmin',     'Platform operator, provisions universities'),
  (5, 'Teacher',        'University teacher, reports problems'),
  (6, 'CommunityWorker','University community worker, reports problems');

create table users (
  id                  uuid primary key default gen_random_uuid(),
  university_id       uuid references universities(id) on delete restrict,
  department_id       uuid,           -- owning department for technicians
  full_name           text        not null,
  email               citext      not null,
  -- University-issued membership number: UGR-<code>-<serial> for students,
  -- TEA-<code>-<serial> for teachers. Format and prefix are validated in the
  -- application (MemberIdRules) because the prefix binds to a role, which lives
  -- in another table. Null for community workers, technicians and admins.
  university_id_number text,
  phone               text,
  password_hash       text        not null,        -- bcrypt; '!' means locked
  preferred_language  text        not null default 'en',
  is_active           boolean     not null default true,
  -- Admission gate for self-registered accounts. Admin-created accounts are
  -- 'Approved' immediately because an admin already vouched for them; every
  -- self-registration is 'Pending' and cannot sign in until approved.
  approval_status     text        not null default 'Approved',
  approved_by         uuid        references users(id),
  approved_at         timestamptz,
  must_change_password boolean    not null default false,
  failed_login_count  integer     not null default 0,
  locked_until        timestamptz,
  last_login_at       timestamptz,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  deleted_at          timestamptz,
  -- Composite key so children can enforce tenant consistency.
  constraint ux_users_id_university unique (id, university_id),
  constraint ck_users_approval_status check (approval_status in ('Approved', 'Pending', 'Rejected'))
);

-- One email per tenant. SuperAdmins live outside any tenant.
create unique index ux_users_email_per_tenant
  on users (university_id, email) where deleted_at is null;
create unique index ux_users_email_platform
  on users (email) where university_id is null and deleted_at is null;

-- One membership number per tenant, mirroring the email rule.
create unique index ux_users_university_id_number
  on users (university_id, university_id_number)
  where deleted_at is null and university_id_number is not null;

create index ix_users_university on users (university_id) where deleted_at is null;

create trigger trg_users_updated
  before update on users
  for each row execute function set_updated_at();

create table user_roles (
  user_id uuid     not null references users(id) on delete cascade,
  role_id smallint not null references roles(id) on delete restrict,
  granted_at timestamptz not null default now(),
  primary key (user_id, role_id)
);

create table refresh_tokens (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references users(id) on delete cascade,
  token_hash   bytea not null,
  expires_at   timestamptz not null,
  created_at   timestamptz not null default now(),
  revoked_at   timestamptz,
  replaced_by  uuid references refresh_tokens(id) on delete set null,
  user_agent   text,
  ip_address   inet,
  constraint ux_refresh_tokens_hash unique (token_hash)
);

create index ix_refresh_tokens_user on refresh_tokens (user_id) where revoked_at is null;

-- Single-use, hashed password reset tokens. Anonymous forgot-password never
-- reveals whether an account exists; tokens are delivered out of band.
create table password_reset_tokens (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid        not null references users(id) on delete cascade,
  token_hash  bytea       not null,
  expires_at  timestamptz not null,
  used_at     timestamptz,
  created_at  timestamptz not null default now(),
  constraint ux_password_reset_token_hash unique (token_hash)
);

create index ix_password_reset_user on password_reset_tokens (user_id) where used_at is null;

-- ---------------------------------------------------------------------------
-- Organisational structure
-- ---------------------------------------------------------------------------
create table departments (
  id            uuid primary key default gen_random_uuid(),
  university_id uuid not null references universities(id) on delete cascade,
  name          text not null,
  code          text not null,                     -- 'ELEC', 'PLUMB', 'IT'
  email         citext,
  is_active     boolean not null default true,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  constraint ux_departments_code unique (university_id, code),
  constraint ux_departments_id_university unique (id, university_id)
);

create trigger trg_departments_updated
  before update on departments
  for each row execute function set_updated_at();

-- A technician belongs to one department. Students/admins may have none.
alter table users
  add constraint fk_users_department
    foreign key (department_id, university_id)
    references departments (id, university_id)
    on delete set null (department_id);
create index ix_users_department on users (department_id) where department_id is not null;

create table buildings (
  id            uuid primary key default gen_random_uuid(),
  university_id uuid not null references universities(id) on delete cascade,
  name          text not null,                     -- 'Block B'
  code          text not null,                     -- 'B'
  address_note  text,
  is_active     boolean not null default true,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  constraint ux_buildings_code unique (university_id, code),
  constraint ux_buildings_id_university unique (id, university_id)
);

create trigger trg_buildings_updated
  before update on buildings
  for each row execute function set_updated_at();

-- One tree. A "facility" is any location that carries a QR code.
create table locations (
  id                 uuid primary key default gen_random_uuid(),
  university_id      uuid not null,
  building_id        uuid not null,
  parent_location_id uuid,
  name               text not null,                -- 'Room 204'
  code               text not null,                -- 'B-204'
  type               location_type not null default 'Room',
  floor_label        text,                         -- '2' — display only in MVP
  description        text,
  is_active          boolean not null default true,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  constraint fk_locations_building
    foreign key (building_id, university_id)
    references buildings (id, university_id) on delete cascade,
  -- Parent must live in the same building.
  constraint fk_locations_parent
    foreign key (parent_location_id, building_id)
    references locations (id, building_id) on delete restrict,
  constraint ux_locations_building_code unique (building_id, code),
  constraint ux_locations_id_building unique (id, building_id),
  constraint ux_locations_id_university unique (id, university_id),
  constraint ck_locations_no_self_parent check (parent_location_id is distinct from id)
);

create index ix_locations_building on locations (building_id);
create index ix_locations_university on locations (university_id);

create trigger trg_locations_updated
  before update on locations
  for each row execute function set_updated_at();

-- QR tokens: opaque, hashed at rest, revocable, one active per location.
create table facility_qr_codes (
  id          uuid primary key default gen_random_uuid(),
  location_id uuid not null,
  university_id uuid not null,
  token_hash  bytea not null,                      -- sha256 of the printed token
  token_hint  text  not null,                      -- last 5 chars, for support calls
  label       text,                                -- 'Door label, printed 2026-12'
  label_pdf   bytea,                               -- A6 label rendered when issued
  is_active   boolean not null default true,
  created_by  uuid references users(id) on delete set null,
  created_at  timestamptz not null default now(),
  revoked_at  timestamptz,
  revoked_by  uuid references users(id) on delete set null,
  revoke_reason text,
  constraint fk_qr_location
    foreign key (location_id, university_id)
    references locations (id, university_id) on delete cascade,
  constraint ux_qr_token_hash unique (token_hash),
  constraint ck_qr_revoked_consistency check (
    (is_active and revoked_at is null) or (not is_active and revoked_at is not null)
  )
);

create unique index ux_qr_one_active_per_location
  on facility_qr_codes (location_id) where is_active;

create index ix_qr_university on facility_qr_codes (university_id);

-- ---------------------------------------------------------------------------
-- Taxonomy
-- ---------------------------------------------------------------------------
create table categories (
  id               uuid primary key default gen_random_uuid(),
  university_id    uuid not null references universities(id) on delete cascade,
  name             text not null,                  -- 'Electrical'
  code             text not null,                  -- 'ELEC'
  default_priority priority_level not null default 'Normal',
  sla_hours        integer not null default 72,
  sort_order       integer not null default 0,
  is_active        boolean not null default true,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  constraint ux_categories_code unique (university_id, code),
  constraint ux_categories_id_university unique (id, university_id),
  constraint ck_categories_sla check (sla_hours between 1 and 8760)
);

create trigger trg_categories_updated
  before update on categories
  for each row execute function set_updated_at();

-- Which department owns which category by default (drives routing suggestions).
create table category_departments (
  category_id   uuid not null references categories(id) on delete cascade,
  department_id uuid not null references departments(id) on delete cascade,
  is_default    boolean not null default false,
  primary key (category_id, department_id)
);

create unique index ux_category_default_department
  on category_departments (category_id) where is_default;

-- ---------------------------------------------------------------------------
-- Reports
-- ---------------------------------------------------------------------------
create table reports (
  id                    uuid primary key default gen_random_uuid(),
  university_id         uuid not null references universities(id) on delete restrict,
  reference_number      text not null,             -- WSU-2026-000123
  reporter_id           uuid not null,
  location_id           uuid not null,
  category_id           uuid not null,

  title                 text not null,
  description           text not null,
  priority              priority_level not null default 'Normal',
  status                report_status  not null default 'Submitted',

  -- Workflow pointers (maintained by the application, validated by triggers below)
  assigned_department_id uuid,
  current_assignee_id    uuid,

  -- SLA and timing
  due_at                timestamptz,
  submitted_at          timestamptz not null default now(),
  first_response_at     timestamptz,
  resolved_at           timestamptz,
  closed_at             timestamptz,

  -- Outcomes
  rejection_reason      text,
  hold_reason           text,
  reopened_count        integer not null default 0,
  duplicate_of_report_id uuid,

  -- QR provenance: how the location was identified
  reported_via          text not null default 'Manual',   -- 'Manual' | 'Qr'
  qr_code_id            uuid references facility_qr_codes(id) on delete set null,

  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),

  constraint ux_reports_reference unique (university_id, reference_number),
  -- Target for composite tenant-safe foreign keys from assignments / work_updates / media.
  constraint ux_reports_id_university unique (id, university_id),
  constraint fk_reports_reporter
    foreign key (reporter_id, university_id)
    references users (id, university_id) on delete restrict,
  constraint fk_reports_location
    foreign key (location_id, university_id)
    references locations (id, university_id) on delete restrict,
  constraint fk_reports_category
    foreign key (category_id, university_id)
    references categories (id, university_id) on delete restrict,
  constraint fk_reports_department
    foreign key (assigned_department_id, university_id)
    references departments (id, university_id)
    on delete set null (assigned_department_id),
  constraint fk_reports_assignee
    foreign key (current_assignee_id, university_id)
    references users (id, university_id)
    on delete set null (current_assignee_id),
  constraint fk_reports_duplicate_of
    foreign key (duplicate_of_report_id, university_id)
    references reports (id, university_id)
    on delete restrict,
  constraint ck_reports_title_len  check (char_length(title) between 5 and 160),
  constraint ck_reports_desc_len   check (char_length(description) between 10 and 4000),
  constraint ck_reports_duplicate_not_self check (
    duplicate_of_report_id is null or duplicate_of_report_id <> id
  ),
  constraint ck_reports_reported_via check (reported_via in ('Manual', 'Qr')),
  constraint ck_reports_rejected_reason check (
    status <> 'Rejected' or rejection_reason is not null
  ),
  constraint ck_reports_hold_reason check (
    status <> 'OnHold' or hold_reason is not null
  ),
  constraint ck_reports_resolved_at check (
    (status = 'Resolved' and resolved_at is not null)
    or (status <> 'Resolved')
  )
);

create index ix_reports_queue on reports (university_id, status, submitted_at desc);
create index ix_reports_reporter on reports (reporter_id, submitted_at desc);
create index ix_reports_assignee on reports (current_assignee_id, status)
  where current_assignee_id is not null;
create index ix_reports_duplicate_of on reports (duplicate_of_report_id)
  where duplicate_of_report_id is not null;
create index ix_reports_location on reports (location_id, submitted_at desc);
create index ix_reports_category on reports (university_id, category_id);
-- Duplicate hint: open reports at one room for one category, newest first.
create index ix_reports_duplicate_open on reports (university_id, location_id, category_id, submitted_at desc)
  where status in ('Submitted', 'UnderReview', 'Assigned', 'InProgress', 'OnHold', 'PendingVerification', 'Reopened');
create index ix_reports_due on reports (university_id, due_at)
  where status not in ('Resolved', 'Rejected', 'Withdrawn');

create trigger trg_reports_updated
  before update on reports
  for each row execute function set_updated_at();

-- First admin/technician touch is recorded once, automatically.
create function set_first_response() returns trigger
language plpgsql as $$
begin
  if new.first_response_at is null and old.first_response_at is null
     and new.status <> 'Submitted' then
    new.first_response_at = now();
  end if;
  return new;
end;
$$;

create trigger trg_reports_first_response
  before update on reports
  for each row execute function set_first_response();

-- ---------------------------------------------------------------------------
-- Assignments and work log
-- ---------------------------------------------------------------------------
create table assignments (
  id             uuid primary key default gen_random_uuid(),
  university_id  uuid not null,
  report_id      uuid not null,
  department_id  uuid not null,
  technician_id  uuid not null,
  assigned_by_id uuid not null,
  note           text,
  assigned_at    timestamptz not null default now(),
  accepted_at    timestamptz,
  ended_at       timestamptz,
  is_active      boolean not null default true,
  end_reason     text,
  constraint fk_assignments_report
    foreign key (report_id, university_id)
    references reports (id, university_id) on delete cascade,
  constraint fk_assignments_department
    foreign key (department_id, university_id)
    references departments (id, university_id) on delete restrict,
  constraint fk_assignments_technician
    foreign key (technician_id, university_id)
    references users (id, university_id) on delete restrict,
  constraint fk_assignments_assigner
    foreign key (assigned_by_id, university_id)
    references users (id, university_id) on delete restrict,
  constraint ck_assignments_ended check (
    (is_active and ended_at is null) or (not is_active and ended_at is not null)
  ),
  constraint ux_assignments_id_university unique (id, university_id)
);

create unique index ux_assignments_one_active
  on assignments (report_id) where is_active;

create index ix_assignments_technician on assignments (technician_id, is_active);
create index ix_assignments_department on assignments (department_id, is_active);

create table work_updates (
  id            uuid primary key default gen_random_uuid(),
  university_id uuid not null,
  report_id     uuid not null,
  assignment_id uuid not null,
  author_id     uuid not null,
  type          work_update_type not null default 'Note',
  description   text not null,
  status_from   report_status,
  status_to     report_status,
  minutes_spent integer,
  is_internal   boolean not null default true,     -- internal notes hidden from students
  created_at    timestamptz not null default now(),
  constraint fk_work_updates_report
    foreign key (report_id, university_id)
    references reports (id, university_id) on delete cascade,
  constraint fk_work_updates_assignment
    foreign key (assignment_id, university_id)
    references assignments (id, university_id) on delete cascade,
  constraint fk_work_updates_author
    foreign key (author_id, university_id)
    references users (id, university_id) on delete restrict,
  constraint ck_work_updates_desc check (char_length(description) between 1 and 2000),
  constraint ck_work_updates_minutes check (minutes_spent is null or minutes_spent between 1 and 1440)
);

create index ix_work_updates_report on work_updates (report_id, created_at desc);

-- ---------------------------------------------------------------------------
-- Media (binaries live in object storage; this table holds metadata only)
-- ---------------------------------------------------------------------------
create table report_media (
  id            uuid primary key default gen_random_uuid(),
  university_id uuid not null,
  report_id     uuid not null,
  work_update_id uuid references work_updates(id) on delete set null,
  uploaded_by_id uuid not null,
  kind          media_kind not null,
  storage_key   text not null,                     -- 'wsu/2026/11/<uuid>.jpg'
  content_type  text not null,
  byte_size     integer not null,
  width         integer,
  height        integer,
  sha256        bytea not null,
  created_at    timestamptz not null default now(),
  constraint fk_media_report
    foreign key (report_id, university_id)
    references reports (id, university_id) on delete cascade,
  constraint fk_media_uploader
    foreign key (uploaded_by_id, university_id)
    references users (id, university_id) on delete restrict,
  constraint ux_media_storage_key unique (storage_key),
  constraint ck_media_size check (byte_size > 0 and byte_size <= 10485760),
  constraint ck_media_type check (content_type in ('image/jpeg', 'image/png', 'image/webp'))
);

create index ix_media_report on report_media (report_id, created_at);

-- ---------------------------------------------------------------------------
-- Database-backed processed image bytes for pilot deployments without a
-- persistent filesystem. `report_media` remains the authorization + metadata
-- source; `media_content` is only read after that check succeeds.
-- ---------------------------------------------------------------------------
create table media_content (
  storage_key  text primary key,
  content      bytea not null check (octet_length(content) > 0),
  content_type text not null check (content_type in ('image/jpeg', 'image/png', 'image/webp')),
  created_at   timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- History (append-only audit of status transitions)
-- ---------------------------------------------------------------------------
create table report_history (
  id            bigint generated always as identity primary key,
  report_id     uuid not null references reports(id) on delete cascade,
  university_id uuid not null references universities(id) on delete cascade,
  changed_by_id uuid references users(id) on delete set null,
  old_status    report_status,
  new_status    report_status not null,
  note          text,
  created_at    timestamptz not null default now()
);

create index ix_report_history_report on report_history (report_id, created_at);

create trigger trg_report_history_append_only
  before update or delete on report_history
  for each row execute function forbid_mutation();

-- ---------------------------------------------------------------------------
-- Notifications
-- ---------------------------------------------------------------------------
create table notifications (
  id            uuid primary key default gen_random_uuid(),
  university_id uuid not null references universities(id) on delete cascade,
  user_id       uuid not null references users(id) on delete cascade,
  report_id     uuid references reports(id) on delete cascade,
  type          notification_type not null,
  title         text not null,
  body          text not null,
  payload       jsonb,
  is_read       boolean not null default false,
  read_at       timestamptz,
  created_at    timestamptz not null default now()
);

create index ix_notifications_inbox on notifications (user_id, is_read, created_at desc);

create table notification_outbox (
  id              bigint generated always as identity primary key,
  notification_id uuid not null references notifications(id) on delete cascade,
  channel         outbox_channel not null,
  status          outbox_status not null default 'Pending',
  attempts        integer not null default 0,
  next_attempt_at timestamptz not null default now(),
  sent_at         timestamptz,
  last_error      text
);

create index ix_outbox_due on notification_outbox (next_attempt_at)
  where status = 'Pending';

-- ---------------------------------------------------------------------------
-- OS push device registration (FCM; per user/device, tenant-isolated)
-- ---------------------------------------------------------------------------
create table device_tokens (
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

create index ix_device_tokens_user on device_tokens (user_id) where revoked_at is null;
create trigger trg_device_tokens_updated
  before update on device_tokens
  for each row execute function set_updated_at();

-- ---------------------------------------------------------------------------
-- Feedback
-- ---------------------------------------------------------------------------
create table feedback (
  id         uuid primary key default gen_random_uuid(),
  report_id  uuid not null unique references reports(id) on delete cascade,
  student_id uuid not null references users(id) on delete restrict,
  rating     smallint not null,
  comment    text,
  created_at timestamptz not null default now(),
  constraint ck_feedback_rating check (rating between 1 and 5),
  constraint ck_feedback_comment check (comment is null or char_length(comment) <= 1000)
);

-- ---------------------------------------------------------------------------
-- Idempotency: a retried POST /reports with the same key returns the original row
-- ---------------------------------------------------------------------------
create table idempotency_keys (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references users(id) on delete cascade,
  endpoint     text not null,
  key          text not null,
  request_hash bytea not null,
  resource_id  uuid,
  created_at   timestamptz not null default now(),
  constraint ux_idempotency_user_endpoint_key unique (user_id, endpoint, key)
);

create index ix_idempotency_created on idempotency_keys (created_at);

-- ---------------------------------------------------------------------------
-- Convenience view: the admin queue with everything the dashboard needs
-- ---------------------------------------------------------------------------
create view v_report_queue as
select
  r.id,
  r.university_id,
  r.reference_number,
  r.title,
  r.status,
  r.priority,
  r.submitted_at,
  r.due_at,
  r.resolved_at,
  r.first_response_at,
  c.name  as category,
  d.name  as department,
  b.name  as building,
  l.name  as location,
  u.full_name as reporter,
  t.full_name as assignee,
  (r.due_at is not null and r.due_at < now()
    and r.status not in ('Resolved', 'Rejected', 'Withdrawn')) as is_overdue
from reports r
join categories  c on c.id = r.category_id
join locations   l on l.id = r.location_id
join buildings   b on b.id = l.building_id
join users       u on u.id = r.reporter_id
left join departments d on d.id = r.assigned_department_id
left join users       t on t.id = r.current_assignee_id;

commit;
