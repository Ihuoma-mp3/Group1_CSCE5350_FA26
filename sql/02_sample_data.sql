-- =====================================================================
-- File: 02_sample_data.sql -- sample data for the Help-Desk Ticket System
-- Run AFTER 01_schema.sql.
--
-- Data is loaded the same way the real system works: every ticket is
-- inserted as Open, then moved through In Progress -> Resolved -> Closed,
-- so the triggers generate the status_history audit trail automatically.
-- =====================================================================

-- 6 users (4 employees, 2 customers). Farid intentionally has no tickets.
INSERT INTO users (user_id, full_name, email, user_type, department) VALUES
(1, 'Alice Johnson', 'alice.johnson@example.com', 'Employee', 'Finance'),
(2, 'Brian Lee',     'brian.lee@example.com',     'Employee', 'Human Resources'),
(3, 'Carla Gomez',   'carla.gomez@example.com',   'Customer', NULL),
(4, 'Daniel Kim',    'daniel.kim@example.com',    'Employee', 'Engineering'),
(5, 'Evelyn Brooks', 'evelyn.brooks@example.com', 'Customer', NULL),
(6, 'Farid Hassan',  'farid.hassan@example.com',  'Employee', 'Marketing');

-- 4 technicians (Alex is deactivated at the end of this script).
INSERT INTO technicians (technician_id, full_name, email, specialty, is_active) VALUES
(1, 'Maria Santos', 'maria.santos@helpdesk.example', 'Hardware', TRUE),
(2, 'Raj Patel',    'raj.patel@helpdesk.example',    'Network',  TRUE),
(3, 'Chen Wu',      'chen.wu@helpdesk.example',      'Software', TRUE),
(4, 'Alex Rivera',  'alex.rivera@helpdesk.example',  'Software', TRUE);

-- 6 assets (MON-5001 intentionally has no tickets).
INSERT INTO assets (asset_id, asset_tag, asset_type, description) VALUES
(1, 'LAP-1001', 'Laptop',           'Dell Latitude 7440'),
(2, 'LAP-1002', 'Laptop',           'Lenovo ThinkPad T14'),
(3, 'PRN-2001', 'Printer',          'HP LaserJet Pro, 2nd floor'),
(4, 'NET-3001', 'Network Device',   'Conference room access point'),
(5, 'SW-4001',  'Software License', 'Design software license'),
(6, 'MON-5001', 'Monitor',          'Dell 27-inch monitor');

-- 12 tickets, all inserted as Open (the column default).
INSERT INTO tickets (ticket_id, user_id, asset_id, title, description, priority, created_at) VALUES
(1,  1, 1,    'Laptop will not boot',              'Black screen after the logo.',                   'High',     '2026-11-02 09:15'),
(2,  2, 3,    'Printer jams on every page',        'Paper jams in the rear tray.',                   'Medium',   '2026-11-02 10:40'),
(3,  3, NULL, 'Cannot reset account password',     'Reset email never arrives.',                     'Medium',   '2026-11-03 08:05'),
(4,  4, 1,    'Laptop battery drains fast',        'Battery lasts under one hour.',                  'Low',      '2026-11-03 13:30'),
(5,  1, 4,    'Wi-Fi drops in conference room',    'Connection drops during meetings.',              'High',     '2026-11-04 11:00'),
(6,  5, NULL, 'Billing portal login error',        'Error 500 after entering credentials.',          'Critical', '2026-11-04 15:20'),
(7,  4, 5,    'Software license expired',          'Design software reports an expired license.',    'Medium',   '2026-11-05 09:00'),
(8,  2, 3,    'Printer shows out-of-toner message','Toner message appears on a new cartridge.',      'Low',      '2026-11-06 14:10'),
(9,  3, NULL, 'Request access to shared drive',    'Needs read access to the Projects drive.',       'Low',      '2026-11-09 10:00'),
(10, 4, 2,    'Laptop screen flickering',          'Screen flickers when on battery power.',         'Medium',   '2026-11-10 16:45'),
(11, 1, 1,    'Laptop overheating',                'Fan runs loudly and the case gets hot.',         'Medium',   '2026-11-12 09:30'),
(12, 5, NULL, 'Cannot download invoices',          'Invoice PDF download returns an error.',         'High',     '2026-11-16 12:00');

-- Assignments. Rows with unassigned_at are past assignments; NULL = current.
-- Ticket 5 was reassigned from Alex to Raj. Tickets 9 and 11 are unassigned.
INSERT INTO assignments (ticket_id, technician_id, assigned_at, unassigned_at) VALUES
(1,  1, '2026-11-02 09:45', '2026-11-03 16:00'),
(2,  1, '2026-11-02 11:00', '2026-11-04 11:30'),
(3,  3, '2026-11-03 08:20', '2026-11-03 11:20'),
(4,  1, '2026-11-03 14:00', NULL),
(5,  4, '2026-11-04 11:30', '2026-11-05 09:00'),
(5,  2, '2026-11-05 09:00', '2026-11-06 17:00'),
(6,  3, '2026-11-04 15:30', NULL),
(7,  3, '2026-11-05 09:30', NULL),
(8,  2, '2026-11-06 14:30', '2026-11-06 16:40'),
(10, 2, '2026-11-10 17:00', NULL),
(12, 3, '2026-11-16 12:30', NULL);

-- Move assigned tickets forward through the workflow.
UPDATE tickets SET status = 'In Progress' WHERE ticket_id IN (1, 2, 3, 4, 5, 6, 7, 8, 10, 12);
UPDATE tickets SET status = 'Resolved'    WHERE ticket_id IN (1, 2, 3, 5, 7, 8);

-- Resolutions (ticket 7 is Resolved but not yet Closed).
INSERT INTO resolutions (ticket_id, resolution_summary, resolved_at) VALUES
(1, 'Replaced failed SSD and reinstalled the operating system.', '2026-11-03 15:50'),
(2, 'Cleared the paper path and replaced the pickup roller.',     '2026-11-04 11:20'),
(3, 'Reset the password and re-enrolled multi-factor sign-in.',  '2026-11-03 11:10'),
(5, 'Replaced the access point and updated its firmware.',       '2026-11-06 16:50'),
(7, 'Renewed the license key and re-activated the software.',    '2026-11-06 10:00'),
(8, 'Replaced the toner cartridge and reset the counter.',       '2026-11-06 16:30');

-- Close the tickets that are fully finished. The business-rule trigger
-- lets these through because each one now has a resolution.
UPDATE tickets t
   SET status = 'Closed', closed_at = v.closed_at
  FROM (VALUES (1, TIMESTAMP '2026-11-03 16:00'),
               (2, TIMESTAMP '2026-11-04 11:30'),
               (3, TIMESTAMP '2026-11-03 11:20'),
               (5, TIMESTAMP '2026-11-06 17:00'),
               (8, TIMESTAMP '2026-11-06 16:40')) AS v(ticket_id, closed_at)
 WHERE t.ticket_id = v.ticket_id;

-- Alex has left the help desk: no more new assignments for him.
UPDATE technicians SET is_active = FALSE WHERE technician_id = 4;

-- Rows were inserted with explicit IDs, so move each identity counter past
-- the largest ID. Without this, the next insert would reuse ID 1 and fail.
SELECT setval(pg_get_serial_sequence('users',          'user_id'),       (SELECT MAX(user_id)       FROM users));
SELECT setval(pg_get_serial_sequence('technicians',    'technician_id'), (SELECT MAX(technician_id) FROM technicians));
SELECT setval(pg_get_serial_sequence('assets',         'asset_id'),      (SELECT MAX(asset_id)      FROM assets));
SELECT setval(pg_get_serial_sequence('tickets',        'ticket_id'),     (SELECT MAX(ticket_id)     FROM tickets));
SELECT setval(pg_get_serial_sequence('assignments',    'assignment_id'), (SELECT MAX(assignment_id) FROM assignments));
SELECT setval(pg_get_serial_sequence('resolutions',    'resolution_id'), (SELECT MAX(resolution_id) FROM resolutions));
SELECT setval(pg_get_serial_sequence('status_history', 'history_id'),    (SELECT MAX(history_id)    FROM status_history));
