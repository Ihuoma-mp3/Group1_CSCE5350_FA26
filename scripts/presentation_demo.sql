\set ON_ERROR_STOP on
\pset pager off

\echo '1. Create and assign a help-desk ticket'
BEGIN;

SELECT create_ticket(2, 3, 'Demo: printer offline', 'Printer shows offline.', 'High') AS demo_ticket_id \gset
SELECT ticket_id, title, status, technician
FROM v_ticket_board WHERE ticket_id = :demo_ticket_id;

SELECT assign_ticket(:demo_ticket_id, 1) AS assignment_id;
SELECT ticket_id, title, status, technician
FROM v_ticket_board WHERE ticket_id = :demo_ticket_id;

\echo '2. See how assignment affects technician workload'
SELECT full_name, open_tickets
FROM v_technician_workload
ORDER BY open_tickets DESC, full_name;

\echo '3. Try closing a ticket without a resolution'
-- Failed work is rolled back to the savepoint so the demonstration can continue.
SAVEPOINT before_close;
\set ON_ERROR_STOP off
SELECT close_ticket(:demo_ticket_id);
\set close_state :SQLSTATE
\set ON_ERROR_STOP on
ROLLBACK TO SAVEPOINT before_close;
SELECT :'close_state' = '23514' AS close_rejected \gset
\if :close_rejected
  \echo 'Expected: PostgreSQL rejected closure because no resolution exists.'
\else
  \echo 'Unexpected result. Expected SQLSTATE 23514.'
  ROLLBACK;
  DO $$ BEGIN RAISE EXCEPTION 'Closure test did not return SQLSTATE 23514'; END $$;
\endif
SELECT ticket_id, status, technician
FROM v_ticket_board WHERE ticket_id = :demo_ticket_id;

\echo '4. Record the fix, close the ticket and show its audit trail'
SELECT resolve_ticket(:demo_ticket_id, 'Restarted the print spooler and printed a test page.') AS resolution_id;
SELECT close_ticket(:demo_ticket_id);

SELECT ticket_id, status, closed_at IS NOT NULL AS has_closed_at
FROM tickets WHERE ticket_id = :demo_ticket_id;

SELECT old_status, new_status
FROM status_history WHERE ticket_id = :demo_ticket_id ORDER BY history_id;

ROLLBACK;
\echo 'Demo changes rolled back. The sample rows are ready for another rehearsal.'
