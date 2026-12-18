-- ============================================================================
--  UniFix — demo seed for Wolaita Sodo University (WSU)
--
--  Safe to re-run: every statement is idempotent (fixed UUIDs + ON CONFLICT).
--  Demo password for every seeded account:  Passw0rd!
--  (bcrypt hashes are generated here by pgcrypto so no plaintext is stored.)
--
--  Apply after schema.sql:
--      psql "$UNIFIX_DB" -f db/schema.sql -f db/seed.sql
-- ============================================================================

begin;

-- ---------------------------------------------------------------------------
-- University
-- ---------------------------------------------------------------------------
insert into universities (id, name, code, timezone, join_code)
values ('00000000-0000-0000-0000-000000000001',
        'Wolaita Sodo University', 'WSU', 'Africa/Addis_Ababa', 'WSUOPEN26')
on conflict (id) do nothing;

-- ---------------------------------------------------------------------------
-- Departments
-- ---------------------------------------------------------------------------
insert into departments (id, university_id, name, code, email) values
  ('00000000-0000-0000-0000-000000000201', '00000000-0000-0000-0000-000000000001', 'Electrical Maintenance', 'ELEC',  'electrical@wsu.edu.et'),
  ('00000000-0000-0000-0000-000000000202', '00000000-0000-0000-0000-000000000001', 'Plumbing',               'PLUMB', 'plumbing@wsu.edu.et'),
  ('00000000-0000-0000-0000-000000000203', '00000000-0000-0000-0000-000000000001', 'IT Services',            'IT',    'it@wsu.edu.et'),
  ('00000000-0000-0000-0000-000000000204', '00000000-0000-0000-0000-000000000001', 'Cleaning and Sanitation','CLEAN', 'cleaning@wsu.edu.et'),
  ('00000000-0000-0000-0000-000000000205', '00000000-0000-0000-0000-000000000001', 'General Maintenance',    'GEN',   'maintenance@wsu.edu.et')
on conflict (id) do nothing;

-- ---------------------------------------------------------------------------
-- Users  (all share the demo password Passw0rd!)
-- ---------------------------------------------------------------------------
insert into users (id, university_id, department_id, full_name, email, university_id_number, phone, password_hash) values
  ('00000000-0000-0000-0000-000000000101', '00000000-0000-0000-0000-000000000001', null,
   'Selamawit Bekele', 'admin@wsu.edu.et', null, '+251911000001',
   crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000102', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000201',
   'Tesfaye Alemu', 'tesfaye.tech@wsu.edu.et', null, '+251911000002',
   crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000103', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000202',
   'Meseret Girma', 'meseret.tech@wsu.edu.et', null, '+251911000003',
   crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000104', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000203',
   'Yohannes Tadesse', 'yohannes.tech@wsu.edu.et', null, '+251911000004',
   crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000105', '00000000-0000-0000-0000-000000000001', null,
   'Hana Mulugeta', 'hana.student@wsu.edu.et', 'UGR-WSU-1234', '+251911000005',
   crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000106', '00000000-0000-0000-0000-000000000001', null,
   'Dawit Assefa', 'dawit.student@wsu.edu.et', 'UGR-WSU-5678', '+251911000006',
   crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000110', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000201',
   'Abel Tsegaye', 'abel.tech@wsu.edu.et', null, '+251911000110',
   crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000111', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000201',
   'Firehiwot Mengiste', 'firehiwot.tech@wsu.edu.et', null, '+251911000111',
   crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000112', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000202',
   'Kaleb Abay', 'kaleb.tech@wsu.edu.et', null, '+251911000112',
   crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000113', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000202',
   'Samrawit Fikru', 'samrawit.tech@wsu.edu.et', null, '+251911000113',
   crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000114', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000203',
   'Biniam Haile', 'biniam.tech@wsu.edu.et', null, '+251911000114',
   crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000115', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000203',
   'Ruth Amare', 'ruth.tech@wsu.edu.et', null, '+251911000115',
   crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000116', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000204',
   'Netsanet Kassa', 'netsanet.tech@wsu.edu.et', null, '+251911000116',
   crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000117', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000205',
   'Elias Teshome', 'elias.tech@wsu.edu.et', null, '+251911000117',
   crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000118', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000204',
   'Tigist Bayu', 'tigist.tech@wsu.edu.et', null, '+251911000118',
   crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000119', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000204',
   'Amanuel Zewdu', 'amanuel.tech@wsu.edu.et', null, '+251911000119',
   crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000120', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000205',
   'Senayit Gebre', 'senayit.tech@wsu.edu.et', null, '+251911000120',
   crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000121', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000205',
   'Daniel Worku', 'daniel.tech@wsu.edu.et', null, '+251911000121',
   crypt('Passw0rd!', gen_salt('bf', 11))),
  -- University members who are not students: a teacher (signs in with TEA-…) and
  -- two community workers (no membership number; they sign in with email).
  ('00000000-0000-0000-0000-000000000130', '00000000-0000-0000-0000-000000000001', null,
   'Kebede Tesfaye', 'kebede.teacher@wsu.edu.et', 'TEA-WSU-0007', '+251911000130',
   crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000131', '00000000-0000-0000-0000-000000000001', null,
   'Mekdes Alemu', 'mekdes.community@wsu.edu.et', null, '+251911000131',
   crypt('Passw0rd!', gen_salt('bf', 11))),
  ('00000000-0000-0000-0000-000000000132', '00000000-0000-0000-0000-000000000001', null,
   'Girma Bekele', 'girma.pending@wsu.edu.et', null, '+251911000132',
   crypt('Passw0rd!', gen_salt('bf', 11)))
on conflict (id) do nothing;

-- Self-registered accounts wait in the admin's join-request queue.
update users set approval_status = 'Pending'
  where id = '00000000-0000-0000-0000-000000000132';

insert into user_roles (user_id, role_id) values
  ('00000000-0000-0000-0000-000000000101', 3),  -- Admin
  ('00000000-0000-0000-0000-000000000102', 2),  -- Technician (Electrical)
  ('00000000-0000-0000-0000-000000000103', 2),  -- Technician (Plumbing)
  ('00000000-0000-0000-0000-000000000104', 2),  -- Technician (IT)
  ('00000000-0000-0000-0000-000000000105', 1),  -- Student
  ('00000000-0000-0000-0000-000000000106', 1),  -- Student
  ('00000000-0000-0000-0000-000000000110', 2),  -- Technician (Electrical)
  ('00000000-0000-0000-0000-000000000111', 2),  -- Technician (Electrical)
  ('00000000-0000-0000-0000-000000000112', 2),  -- Technician (Plumbing)
  ('00000000-0000-0000-0000-000000000113', 2),  -- Technician (Plumbing)
  ('00000000-0000-0000-0000-000000000114', 2),  -- Technician (IT)
  ('00000000-0000-0000-0000-000000000115', 2),  -- Technician (IT)
  ('00000000-0000-0000-0000-000000000116', 2),  -- Technician (Cleaning)
  ('00000000-0000-0000-0000-000000000117', 2),  -- Technician (General)
  ('00000000-0000-0000-0000-000000000118', 2),  -- Technician (Cleaning)
  ('00000000-0000-0000-0000-000000000119', 2),  -- Technician (Cleaning)
  ('00000000-0000-0000-0000-000000000120', 2),  -- Technician (General)
  ('00000000-0000-0000-0000-000000000121', 2),  -- Technician (General)
  ('00000000-0000-0000-0000-000000000130', 5),  -- Teacher
  ('00000000-0000-0000-0000-000000000131', 6),  -- CommunityWorker (approved)
  ('00000000-0000-0000-0000-000000000132', 6)   -- CommunityWorker (pending approval)
on conflict do nothing;

-- ---------------------------------------------------------------------------
-- Buildings
-- ---------------------------------------------------------------------------
insert into buildings (id, university_id, name, code, address_note) values
  ('00000000-0000-0000-0000-000000000301', '00000000-0000-0000-0000-000000000001', 'Block A',        'A',    'Main campus, north side'),
  ('00000000-0000-0000-0000-000000000302', '00000000-0000-0000-0000-000000000001', 'Block B',        'B',    'Main campus, north side'),
  ('00000000-0000-0000-0000-000000000303', '00000000-0000-0000-0000-000000000001', 'Main Library',   'LIB',  'Central campus'),
  ('00000000-0000-0000-0000-000000000304', '00000000-0000-0000-0000-000000000001', 'Dormitory 1',    'DORM1','Student residence, east gate')
on conflict (id) do nothing;

-- ---------------------------------------------------------------------------
-- Locations (rooms / facilities)
-- ---------------------------------------------------------------------------
insert into locations (id, university_id, building_id, name, code, type, floor_label) values
  ('00000000-0000-0000-0000-000000000401', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000301', 'Room 101',      'A-101',  'Room', '1'),
  ('00000000-0000-0000-0000-000000000402', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000301', 'Room 105',      'A-105',  'Room', '1'),
  ('00000000-0000-0000-0000-000000000403', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000301', 'Computer Lab 2','A-LAB2', 'Facility', '2'),
  ('00000000-0000-0000-0000-000000000404', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000302', 'Room 204',      'B-204',  'Room', '2'),
  ('00000000-0000-0000-0000-000000000405', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000302', 'Room 210',      'B-210',  'Room', '2'),
  ('00000000-0000-0000-0000-000000000406', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000302', 'Male Toilet 2F','B-WC2M', 'Facility', '2'),
  ('00000000-0000-0000-0000-000000000407', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000303', 'Reading Hall',  'LIB-RH', 'Facility', '1'),
  ('00000000-0000-0000-0000-000000000408', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000303', 'Computer Corner','LIB-CC','Facility', '1'),
  ('00000000-0000-0000-0000-000000000409', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000304', 'Block C Bathroom','D1-C-WC','Facility','1'),
  ('00000000-0000-0000-0000-000000000410', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000304', 'Room 112',      'D1-112', 'Room', '1')
on conflict (id) do nothing;

-- ---------------------------------------------------------------------------
-- QR codes — one active per location
--   Printed token examples: UF-B204-X7K92, UF-A101-Q3M4P, ...
--   Only the SHA-256 hash is stored.
-- ---------------------------------------------------------------------------
insert into facility_qr_codes (id, location_id, university_id, token_hash, token_hint, label, created_by) values
  ('00000000-0000-0000-0000-000000000501', '00000000-0000-0000-0000-000000000401', '00000000-0000-0000-0000-000000000001', digest('UF-A101-Q3M4P','sha256'), 'M4P',  'Door label A-101',  '00000000-0000-0000-0000-000000000101'),
  ('00000000-0000-0000-0000-000000000502', '00000000-0000-0000-0000-000000000402', '00000000-0000-0000-0000-000000000001', digest('UF-A105-R8T2N','sha256'), 'T2N',  'Door label A-105',  '00000000-0000-0000-0000-000000000101'),
  ('00000000-0000-0000-0000-000000000503', '00000000-0000-0000-0000-000000000403', '00000000-0000-0000-0000-000000000001', digest('UF-ALAB2-K9W5D','sha256'),'W5D',  'Door label A-LAB2', '00000000-0000-0000-0000-000000000101'),
  ('00000000-0000-0000-0000-000000000504', '00000000-0000-0000-0000-000000000404', '00000000-0000-0000-0000-000000000001', digest('UF-B204-X7K92','sha256'), 'K92',  'Door label B-204',  '00000000-0000-0000-0000-000000000101'),
  ('00000000-0000-0000-0000-000000000505', '00000000-0000-0000-0000-000000000405', '00000000-0000-0000-0000-000000000001', digest('UF-B210-H4V6B','sha256'), 'V6B',  'Door label B-210',  '00000000-0000-0000-0000-000000000101'),
  ('00000000-0000-0000-0000-000000000506', '00000000-0000-0000-0000-000000000406', '00000000-0000-0000-0000-000000000001', digest('UF-BWC2M-P2J8S','sha256'),'J8S',  'Door label B-WC2M', '00000000-0000-0000-0000-000000000101'),
  ('00000000-0000-0000-0000-000000000507', '00000000-0000-0000-0000-000000000407', '00000000-0000-0000-0000-000000000001', digest('UF-LIBRH-N5C3F','sha256'),'C3F',  'Door label LIB-RH', '00000000-0000-0000-0000-000000000101'),
  ('00000000-0000-0000-0000-000000000508', '00000000-0000-0000-0000-000000000408', '00000000-0000-0000-0000-000000000001', digest('UF-LIBCC-G7Z1L','sha256'),'Z1L',  'Door label LIB-CC', '00000000-0000-0000-0000-000000000101'),
  ('00000000-0000-0000-0000-000000000509', '00000000-0000-0000-0000-000000000409', '00000000-0000-0000-0000-000000000001', digest('UF-D1WC-M6B9Y','sha256'), 'B9Y',  'Door label D1-C-WC','00000000-0000-0000-0000-000000000101'),
  ('00000000-0000-0000-0000-000000000510', '00000000-0000-0000-0000-000000000410', '00000000-0000-0000-0000-000000000001', digest('UF-D1112-W2R7Q','sha256'),'R7Q',  'Door label D1-112', '00000000-0000-0000-0000-000000000101')
on conflict (id) do nothing;

-- ---------------------------------------------------------------------------
-- Categories (with SLA hours used to compute reports.due_at)
-- ---------------------------------------------------------------------------
insert into categories (id, university_id, name, code, default_priority, sla_hours, sort_order) values
  ('00000000-0000-0000-0000-000000000601', '00000000-0000-0000-0000-000000000001', 'Electrical',            'ELEC',  'High',   24, 1),
  ('00000000-0000-0000-0000-000000000602', '00000000-0000-0000-0000-000000000001', 'Plumbing / Water',      'PLUMB', 'High',   24, 2),
  ('00000000-0000-0000-0000-000000000603', '00000000-0000-0000-0000-000000000001', 'IT and Equipment',      'IT',    'Normal', 48, 3),
  ('00000000-0000-0000-0000-000000000604', '00000000-0000-0000-0000-000000000001', 'Cleaning and Hygiene',  'CLEAN', 'Normal', 48, 4),
  ('00000000-0000-0000-0000-000000000605', '00000000-0000-0000-0000-000000000001', 'Furniture and Doors',   'GEN',   'Low',    120,5),
  ('00000000-0000-0000-0000-000000000606', '00000000-0000-0000-0000-000000000001', 'Safety Hazard',         'SAFE',  'Urgent',  4, 0)
on conflict (id) do nothing;

insert into category_departments (category_id, department_id, is_default) values
  ('00000000-0000-0000-0000-000000000601', '00000000-0000-0000-0000-000000000201', true),
  ('00000000-0000-0000-0000-000000000602', '00000000-0000-0000-0000-000000000202', true),
  ('00000000-0000-0000-0000-000000000603', '00000000-0000-0000-0000-000000000203', true),
  ('00000000-0000-0000-0000-000000000604', '00000000-0000-0000-0000-000000000204', true),
  ('00000000-0000-0000-0000-000000000605', '00000000-0000-0000-0000-000000000205', true),
  ('00000000-0000-0000-0000-000000000606', '00000000-0000-0000-0000-000000000201', true)
on conflict do nothing;

-- ---------------------------------------------------------------------------
-- Demo reports — one per lifecycle stage, so the dashboard looks alive
-- ---------------------------------------------------------------------------

-- 1. In progress (IT, Block B Room 204) -------------------------------------
insert into reports (id, university_id, reference_number, reporter_id, location_id, category_id,
                     title, description, priority, status, assigned_department_id,
                     current_assignee_id, due_at, submitted_at, first_response_at,
                     reported_via, qr_code_id)
values ('00000000-0000-0000-0000-000000000701', '00000000-0000-0000-0000-000000000001',
        next_report_reference('00000000-0000-0000-0000-000000000001', extract(year from now())::int),
        '00000000-0000-0000-0000-000000000105', '00000000-0000-0000-0000-000000000404',
        '00000000-0000-0000-0000-000000000603',
        'Projector does not turn on',
        'The ceiling projector in Room 204 does not power on. The power LED stays red and the remote has no effect. Affects the 10:00 lecture.',
        'High', 'InProgress', '00000000-0000-0000-0000-000000000203', '00000000-0000-0000-0000-000000000104',
        now() - interval '6 hours', now() - interval '2 days', now() - interval '2 days' + interval '35 minutes',
        'Qr', '00000000-0000-0000-0000-000000000504')
on conflict (id) do nothing;

-- 2. Assigned (Plumbing, Dormitory 1) ---------------------------------------
insert into reports (id, university_id, reference_number, reporter_id, location_id, category_id,
                     title, description, priority, status, assigned_department_id,
                     current_assignee_id, due_at, submitted_at, first_response_at, reported_via)
values ('00000000-0000-0000-0000-000000000702', '00000000-0000-0000-0000-000000000001',
        next_report_reference('00000000-0000-0000-0000-000000000001', extract(year from now())::int),
        '00000000-0000-0000-0000-000000000106', '00000000-0000-0000-0000-000000000409',
        '00000000-0000-0000-0000-000000000602',
        'Water leaking from ceiling pipe',
        'Water is dripping steadily from the pipe above the second shower. The floor is flooded and the tiles are slippery.',
        'Urgent', 'Assigned', '00000000-0000-0000-0000-000000000202', '00000000-0000-0000-0000-000000000103',
        now() + interval '10 hours', now() - interval '14 hours', now() - interval '13 hours', 'Manual')
on conflict (id) do nothing;

-- 3. Resolved with feedback (Electrical, Block A) ---------------------------
insert into reports (id, university_id, reference_number, reporter_id, location_id, category_id,
                     title, description, priority, status, assigned_department_id,
                     current_assignee_id, due_at, submitted_at, first_response_at, resolved_at,
                     closed_at, reported_via, qr_code_id)
values ('00000000-0000-0000-0000-000000000703', '00000000-0000-0000-0000-000000000001',
        next_report_reference('00000000-0000-0000-0000-000000000001', extract(year from now())::int),
        '00000000-0000-0000-0000-000000000105', '00000000-0000-0000-0000-000000000401',
        '00000000-0000-0000-0000-000000000601',
        'Two ceiling lights not working',
        'Two of the four fluorescent lights in Room 101 are dead. The room is too dark for afternoon exams.',
        'Normal', 'Resolved', '00000000-0000-0000-0000-000000000201', '00000000-0000-0000-0000-000000000102',
        now() - interval '4 days', now() - interval '9 days', now() - interval '9 days' + interval '2 hours',
        now() - interval '5 days', now() - interval '5 days', 'Qr', '00000000-0000-0000-0000-000000000501')
on conflict (id) do nothing;

-- 4. Submitted, unassigned (IT, Library) ------------------------------------
insert into reports (id, university_id, reference_number, reporter_id, location_id, category_id,
                     title, description, priority, status, due_at, submitted_at, reported_via)
values ('00000000-0000-0000-0000-000000000704', '00000000-0000-0000-0000-000000000001',
        next_report_reference('00000000-0000-0000-0000-000000000001', extract(year from now())::int),
        '00000000-0000-0000-0000-000000000106', '00000000-0000-0000-0000-000000000408',
        '00000000-0000-0000-0000-000000000603',
        'Library computer will not boot',
        'The third computer in the library computer corner shows a black screen after the university logo. Keyboard lights do not respond.',
        'Normal', 'Submitted', now() + interval '2 days', now() - interval '3 hours', 'Qr')
on conflict (id) do nothing;

-- 5. Under review (Cleaning, Block A) ---------------------------------------
insert into reports (id, university_id, reference_number, reporter_id, location_id, category_id,
                     title, description, priority, status, due_at, submitted_at, first_response_at, reported_via)
values ('00000000-0000-0000-0000-000000000705', '00000000-0000-0000-0000-000000000001',
        next_report_reference('00000000-0000-0000-0000-000000000001', extract(year from now())::int),
        '00000000-0000-0000-0000-000000000105', '00000000-0000-0000-0000-000000000402',
        '00000000-0000-0000-0000-000000000604',
        'Classroom not cleaned for three days',
        'Room 105 has not been swept or mopped since Monday. There is dust on the desks and the bin is overflowing.',
        'Normal', 'UnderReview', now() + interval '1 day', now() - interval '1 day', now() - interval '20 hours', 'Manual')
on conflict (id) do nothing;

-- 6. On hold — waiting for parts (Electrical, Block B) ----------------------
insert into reports (id, university_id, reference_number, reporter_id, location_id, category_id,
                     title, description, priority, status, assigned_department_id,
                     current_assignee_id, due_at, submitted_at, first_response_at,
                     hold_reason, reported_via, qr_code_id)
values ('00000000-0000-0000-0000-000000000706', '00000000-0000-0000-0000-000000000001',
        next_report_reference('00000000-0000-0000-0000-000000000001', extract(year from now())::int),
        '00000000-0000-0000-0000-000000000106', '00000000-0000-0000-0000-000000000405',
        '00000000-0000-0000-0000-000000000601',
        'Wall socket sparking when plugged in',
        'The socket next to the whiteboard sparks and smells burnt when a laptop charger is inserted. We have taped it off.',
        'Urgent', 'OnHold', '00000000-0000-0000-0000-000000000201', '00000000-0000-0000-0000-000000000102',
        now() - interval '1 day', now() - interval '3 days', now() - interval '3 days' + interval '15 minutes',
        'Replacement socket and breaker ordered; expected delivery in 3 days.',
        'Qr', '00000000-0000-0000-0000-000000000505')
on conflict (id) do nothing;

-- ---------------------------------------------------------------------------
-- Active assignment for report 1 (InProgress)
-- ---------------------------------------------------------------------------
insert into assignments (id, university_id, report_id, department_id, technician_id,
                         assigned_by_id, note, assigned_at, accepted_at)
values ('00000000-0000-0000-0000-000000000801', '00000000-0000-0000-0000-000000000001',
        '00000000-0000-0000-0000-000000000701', '00000000-0000-0000-0000-000000000203',
        '00000000-0000-0000-0000-000000000104', '00000000-0000-0000-0000-000000000101',
        'Projector is under IT warranty; check HDMI switcher first.',
        now() - interval '2 days' + interval '1 hour', now() - interval '2 days' + interval '2 hours')
on conflict (id) do nothing;

-- Active assignments for reports 2 and 6, plus the closed assignment for report 3.
insert into assignments (id, university_id, report_id, department_id, technician_id,
                         assigned_by_id, note, assigned_at, accepted_at, ended_at, is_active, end_reason)
values
  ('00000000-0000-0000-0000-000000000802', '00000000-0000-0000-0000-000000000001',
   '00000000-0000-0000-0000-000000000702', '00000000-0000-0000-0000-000000000202',
   '00000000-0000-0000-0000-000000000103', '00000000-0000-0000-0000-000000000101',
   'Urgent: bathroom floor is flooded.', now() - interval '13 hours', null, null, true, null),
  ('00000000-0000-0000-0000-000000000803', '00000000-0000-0000-0000-000000000001',
   '00000000-0000-0000-0000-000000000706', '00000000-0000-0000-0000-000000000201',
   '00000000-0000-0000-0000-000000000102', '00000000-0000-0000-0000-000000000101',
   'Socket isolated; waiting for replacement parts.', now() - interval '3 days' + interval '20 minutes',
   now() - interval '3 days' + interval '40 minutes', null, true, null),
  ('00000000-0000-0000-0000-000000000804', '00000000-0000-0000-0000-000000000001',
   '00000000-0000-0000-0000-000000000703', '00000000-0000-0000-0000-000000000201',
   '00000000-0000-0000-0000-000000000102', '00000000-0000-0000-0000-000000000101',
   null, now() - interval '9 days' + interval '2 hours', now() - interval '9 days' + interval '3 hours',
   now() - interval '5 days', false, 'Completed')
on conflict (id) do nothing;
insert into work_updates (id, university_id, report_id, assignment_id, author_id, type,
                          description, status_from, status_to, minutes_spent, is_internal, created_at)
values
  ('00000000-0000-0000-0000-000000000901', '00000000-0000-0000-0000-000000000001',
   '00000000-0000-0000-0000-000000000701', '00000000-0000-0000-0000-000000000801',
   '00000000-0000-0000-0000-000000000104', 'StatusChange',
   'Accepted the task and inspected the room.', 'Assigned', 'InProgress', 10, true,
   now() - interval '2 days' + interval '2 hours'),
  ('00000000-0000-0000-0000-000000000902', '00000000-0000-0000-0000-000000000001',
   '00000000-0000-0000-0000-000000000701', '00000000-0000-0000-0000-000000000801',
   '00000000-0000-0000-0000-000000000104', 'Note',
   'Power cable is fine. Suspect the HDMI switcher; requesting a replacement from the store.',
   null, null, 25, true, now() - interval '1 day')
on conflict (id) do nothing;

-- ---------------------------------------------------------------------------
-- Status history for every demo report
-- ---------------------------------------------------------------------------
insert into report_history (report_id, university_id, changed_by_id, old_status, new_status, note, created_at)
values
  -- Report 1
  ('00000000-0000-0000-0000-000000000701', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000105', null, 'Submitted', 'Reported via QR at B-204', now() - interval '2 days'),
  ('00000000-0000-0000-0000-000000000701', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000101', 'Submitted', 'UnderReview', null, now() - interval '2 days' + interval '30 minutes'),
  ('00000000-0000-0000-0000-000000000701', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000101', 'UnderReview', 'Assigned', 'Assigned to IT Services', now() - interval '2 days' + interval '1 hour'),
  ('00000000-0000-0000-0000-000000000701', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000104', 'Assigned', 'InProgress', null, now() - interval '2 days' + interval '2 hours'),
  -- Report 2
  ('00000000-0000-0000-0000-000000000702', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000106', null, 'Submitted', null, now() - interval '14 hours'),
  ('00000000-0000-0000-0000-000000000702', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000101', 'Submitted', 'UnderReview', null, now() - interval '13 hours' + interval '10 minutes'),
  ('00000000-0000-0000-0000-000000000702', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000101', 'UnderReview', 'Assigned', 'Assigned to Plumbing', now() - interval '13 hours'),
  -- Report 3
  ('00000000-0000-0000-0000-000000000703', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000105', null, 'Submitted', null, now() - interval '9 days'),
  ('00000000-0000-0000-0000-000000000703', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000101', 'Submitted', 'UnderReview', null, now() - interval '9 days' + interval '1 hour'),
  ('00000000-0000-0000-0000-000000000703', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000101', 'UnderReview', 'Assigned', null, now() - interval '9 days' + interval '2 hours'),
  ('00000000-0000-0000-0000-000000000703', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000102', 'Assigned', 'InProgress', null, now() - interval '8 days'),
  ('00000000-0000-0000-0000-000000000703', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000102', 'InProgress', 'PendingVerification', 'Replaced both ballasts', now() - interval '6 days'),
  ('00000000-0000-0000-0000-000000000703', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000101', 'PendingVerification', 'Resolved', 'Verified on site', now() - interval '5 days'),
  -- Report 4
  ('00000000-0000-0000-0000-000000000704', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000106', null, 'Submitted', null, now() - interval '3 hours'),
  -- Report 5
  ('00000000-0000-0000-0000-000000000705', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000105', null, 'Submitted', null, now() - interval '1 day'),
  ('00000000-0000-0000-0000-000000000705', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000101', 'Submitted', 'UnderReview', null, now() - interval '20 hours'),
  -- Report 6
  ('00000000-0000-0000-0000-000000000706', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000106', null, 'Submitted', null, now() - interval '3 days'),
  ('00000000-0000-0000-0000-000000000706', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000101', 'Submitted', 'UnderReview', null, now() - interval '3 days' + interval '10 minutes'),
  ('00000000-0000-0000-0000-000000000706', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000101', 'UnderReview', 'Assigned', null, now() - interval '3 days' + interval '15 minutes'),
  ('00000000-0000-0000-0000-000000000706', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000102', 'Assigned', 'OnHold', 'Replacement parts ordered', now() - interval '2 days');

-- ---------------------------------------------------------------------------
-- Feedback on the resolved report
-- ---------------------------------------------------------------------------
insert into feedback (report_id, student_id, rating, comment)
values ('00000000-0000-0000-0000-000000000703', '00000000-0000-0000-0000-000000000105', 5,
        'Lights were fixed the next morning. Very fast.')
on conflict (report_id) do nothing;

-- ---------------------------------------------------------------------------
-- A few notifications
-- ---------------------------------------------------------------------------
insert into notifications (id, university_id, user_id, report_id, type, title, body, is_read, created_at)
values
  ('00000000-0000-0000-0000-000000001001', '00000000-0000-0000-0000-000000000001',
   '00000000-0000-0000-0000-000000000104', '00000000-0000-0000-0000-000000000701',
   'ReportAssigned', 'New task assigned',
   'WSU-2026-000001 · Projector does not turn on · Block B, Room 204', false, now() - interval '2 days'),
  ('00000000-0000-0000-0000-000000001002', '00000000-0000-0000-0000-000000000001',
   '00000000-0000-0000-0000-000000000105', '00000000-0000-0000-0000-000000000703',
   'ReportResolved', 'Your report was resolved',
   'Two ceiling lights not working · Block A, Room 101', true, now() - interval '5 days')
on conflict (id) do nothing;

commit;

-- Quick sanity check (optional):
--   select reference_number, status, title from v_report_queue order by submitted_at desc;
