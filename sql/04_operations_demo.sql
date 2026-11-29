-- =====================================================================
-- File: 04_operations_demo.sql -- INSERT / UPDATE / DELETE, a multi-step
-- transaction, and what happens when rules are violated.
-- Run AFTER 01-03. This file CHANGES data; re-run 01 and 02 to reset.
-- Do NOT run it with ON_ERROR_STOP: several statements are SUPPOSED to fail.
-- =====================================================================

\echo '--- Op 1 (INSERT): register a new employee'
INSERT INTO users (full_name, email, user_type, department)
VALUES ('Grace Turner', 'grace.turner@example.com', 'Employee', 'Legal')
RETURNING user_id, full_name;

\echo '--- Op 2 (INSERT via function): the new user reports a monitor problem'
SELECT create_ticket((SELECT user_id FROM users WHERE email = 'grace.turner@example.com'),
                     6, 'Monitor has dead pixels', 'Three dead pixels near the center.', 'Low')
       AS new_ticket_id;

\echo '--- Op 3 (UPDATE): raise the new ticket''s priority'
UPDATE tickets SET priority = 'High' WHERE ticket_id = 13
RETURNING ticket_id, priority, status;

\echo '--- Op 4 (TRANSACTION, commits): assign -> resolve -> close in one unit of work'
BEGIN;
SELECT assign_ticket(13, 1)  AS assignment_id;
SELECT resolve_ticket(13, 'Replaced the monitor under warranty.') AS resolution_id;
SELECT close_ticket(13);
COMMIT;

SELECT ticket_id, status, closed_at IS NOT NULL AS has_closed_at FROM tickets WHERE ticket_id = 13;
SELECT old_status, new_status FROM status_history WHERE ticket_id = 13 ORDER BY history_id;

\echo '--- Op 5 (TRANSACTION, rolls back): reassigning ticket 4 to inactive technician 4 must fail'
BEGIN;
SELECT assign_ticket(4, 4);    -- error: technician 4 is inactive
ROLLBACK;

\echo '    Ticket 4 must still be assigned to its original technician:'
SELECT tech.full_name AS current_technician, asg.unassigned_at
FROM assignments asg JOIN technicians tech USING (technician_id)
WHERE asg.ticket_id = 4 AND asg.unassigned_at IS NULL;

\echo '--- Op 6 (BUSINESS RULE): closing ticket 9 without a resolution must fail'
UPDATE tickets SET status = 'Closed', closed_at = now() WHERE ticket_id = 9;

\echo '--- Op 7 (DELETE blocked): a user who still has tickets cannot be deleted'
DELETE FROM users WHERE email = 'grace.turner@example.com';

\echo '--- Op 8 (DELETE allowed): a user with no tickets can be deleted'
DELETE FROM users WHERE user_id = 6 RETURNING user_id, full_name;
