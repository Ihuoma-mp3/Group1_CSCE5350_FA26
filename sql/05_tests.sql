-- =====================================================================
-- File: 05_tests.sql -- automated tests for the Help-Desk Ticket System
-- Run on FRESH sample data (01_schema.sql, then 02_sample_data.sql).
-- Results are stored in the test_results table and printed at the end.
--   Normal tests   : valid operations that must succeed.
--   Invalid tests  : rule violations that must be REJECTED with a specific
--                    PostgreSQL error code (SQLSTATE).
--        23502 not_null_violation   23503 foreign_key_violation
--        23505 unique_violation     23514 check_violation
--        P0001 raise_exception (rule raised by a stored function)
-- =====================================================================

SET client_min_messages TO WARNING;

DROP TABLE IF EXISTS test_results;
CREATE TABLE test_results (
    test_id    SERIAL PRIMARY KEY,
    category   VARCHAR(10) NOT NULL,
    test_name  TEXT        NOT NULL,
    expected   TEXT        NOT NULL,
    actual     TEXT        NOT NULL,
    status     VARCHAR(4)  NOT NULL CHECK (status IN ('Pass', 'Fail'))
);

-- Helper 1: record one test result.
CREATE OR REPLACE FUNCTION log_test(p_category TEXT, p_name TEXT, p_expected TEXT,
                                    p_actual TEXT, p_pass BOOLEAN)
RETURNS VOID LANGUAGE sql AS $$
    INSERT INTO test_results (category, test_name, expected, actual, status)
    VALUES (p_category, p_name, p_expected, p_actual, CASE WHEN p_pass THEN 'Pass' ELSE 'Fail' END);
$$;

-- Helper 2: run a statement that SHOULD fail and report its SQLSTATE.
-- The EXCEPTION block undoes any partial work of the failed statement.
CREATE OR REPLACE FUNCTION try_sql(p_sql TEXT) RETURNS TEXT
LANGUAGE plpgsql AS $$
BEGIN
    EXECUTE p_sql;
    RETURN 'OK';
EXCEPTION WHEN OTHERS THEN
    RETURN SQLSTATE;
END;
$$;

-- Helper 3: log an "invalid case" test: the statement must fail with p_state.
CREATE OR REPLACE FUNCTION expect_error(p_name TEXT, p_expected TEXT, p_sql TEXT, p_state TEXT)
RETURNS VOID LANGUAGE plpgsql AS $$
DECLARE
    v_result TEXT := try_sql(p_sql);
BEGIN
    PERFORM log_test('Invalid', p_name, p_expected,
                     CASE WHEN v_result = 'OK' THEN 'Accepted (no error)'
                          ELSE 'Rejected (SQLSTATE ' || v_result || ')' END,
                     v_result = p_state);
END;
$$;

-- ---------------------------------------------------------------------
-- NORMAL TESTS
-- ---------------------------------------------------------------------
DO $$
DECLARE
    v_counts   TEXT;
    v_load     TEXT;
    v_ids      TEXT;
    v_tid      INT;
    v_tid2     INT;
    v_status   TEXT;
    v_n        INT;
    v_tech     INT;
    v_total    INT;
    v_active   INT;
    v_closed   TIMESTAMP;
    v_res      INT;
    v_hist     TEXT;
    v_asset    INT;
BEGIN
    -- N1: sample data loaded
    SELECT (SELECT count(*) FROM users) || ' users, ' || (SELECT count(*) FROM technicians) ||
           ' technicians, ' || (SELECT count(*) FROM assets) || ' assets, ' ||
           (SELECT count(*) FROM tickets) || ' tickets'
      INTO v_counts;
    PERFORM log_test('Normal', 'Sample data loads', '6 users, 4 technicians, 6 assets, 12 tickets',
                     v_counts, v_counts = '6 users, 4 technicians, 6 assets, 12 tickets');

    -- N2: workload view
    SELECT string_agg(full_name || '=' || open_tickets, ', ' ORDER BY full_name) INTO v_load
      FROM v_technician_workload;
    PERFORM log_test('Normal', 'Technician workload report',
                     'Alex Rivera=0, Chen Wu=3, Maria Santos=1, Raj Patel=1', v_load,
                     v_load = 'Alex Rivera=0, Chen Wu=3, Maria Santos=1, Raj Patel=1');

    -- N3: unassigned tickets (subquery)
    SELECT string_agg(ticket_id::TEXT, ', ' ORDER BY ticket_id) INTO v_ids
      FROM tickets t
     WHERE status IN ('Open', 'In Progress')
       AND NOT EXISTS (SELECT 1 FROM assignments a
                       WHERE a.ticket_id = t.ticket_id AND a.unassigned_at IS NULL);
    PERFORM log_test('Normal', 'Find tickets with no technician', 'Tickets 9, 11',
                     'Tickets ' || v_ids, v_ids = '9, 11');

    -- N4: create a valid ticket
    v_tid := create_ticket(2, 3, 'TEST: printer offline', 'Printer shows offline.', 'High');
    SELECT status INTO v_status FROM tickets WHERE ticket_id = v_tid;
    SELECT count(*) INTO v_n FROM status_history WHERE ticket_id = v_tid;
    PERFORM log_test('Normal', 'Create a valid ticket', 'Status Open and 1 history row',
                     'Status ' || v_status || ' and ' || v_n || ' history row',
                     v_status = 'Open' AND v_n = 1);

    -- N5: assign to an active technician
    PERFORM assign_ticket(v_tid, 1);
    SELECT status INTO v_status FROM tickets WHERE ticket_id = v_tid;
    SELECT count(*) INTO v_active FROM assignments WHERE ticket_id = v_tid AND unassigned_at IS NULL;
    PERFORM log_test('Normal', 'Assign ticket to an active technician',
                     'Status In Progress and 1 active assignment',
                     'Status ' || v_status || ' and ' || v_active || ' active assignment',
                     v_status = 'In Progress' AND v_active = 1);

    -- N6: reassign
    PERFORM assign_ticket(v_tid, 2);
    SELECT technician_id INTO v_tech FROM assignments WHERE ticket_id = v_tid AND unassigned_at IS NULL;
    SELECT count(*) INTO v_total FROM assignments WHERE ticket_id = v_tid;
    SELECT count(*) INTO v_active FROM assignments WHERE ticket_id = v_tid AND unassigned_at IS NULL;
    PERFORM log_test('Normal', 'Reassign a ticket',
                     'Technician 2 active, 2 assignments kept, 1 active',
                     'Technician ' || v_tech || ' active, ' || v_total || ' assignments kept, ' || v_active || ' active',
                     v_tech = 2 AND v_total = 2 AND v_active = 1);

    -- N7: resolve and close
    PERFORM resolve_ticket(v_tid, 'TEST: replaced the print server.');
    PERFORM close_ticket(v_tid);
    SELECT status, closed_at INTO v_status, v_closed FROM tickets WHERE ticket_id = v_tid;
    SELECT count(*) INTO v_active FROM assignments WHERE ticket_id = v_tid AND unassigned_at IS NULL;
    SELECT count(*) INTO v_res FROM resolutions WHERE ticket_id = v_tid;
    PERFORM log_test('Normal', 'Resolve and close a ticket',
                     'Closed with closing time, 1 resolution, 0 active assignments',
                     v_status || CASE WHEN v_closed IS NOT NULL THEN ' with closing time' ELSE ' without closing time' END
                       || ', ' || v_res || ' resolution, ' || v_active || ' active assignments',
                     v_status = 'Closed' AND v_closed IS NOT NULL AND v_res = 1 AND v_active = 0);

    -- N8: audit trail
    SELECT string_agg(new_status, ' > ' ORDER BY history_id) INTO v_hist
      FROM status_history WHERE ticket_id = v_tid;
    PERFORM log_test('Normal', 'Status history records the whole lifecycle',
                     'Open > In Progress > Resolved > Closed', v_hist,
                     v_hist = 'Open > In Progress > Resolved > Closed');

    -- N9: optional asset
    v_tid2 := create_ticket(3, NULL, 'TEST: no asset involved', 'General question.', 'Low');
    SELECT asset_id INTO v_asset FROM tickets WHERE ticket_id = v_tid2;
    PERFORM log_test('Normal', 'Ticket without an asset is accepted',
                     'Ticket created with no asset', 'Ticket ' || CASE WHEN v_tid2 IS NOT NULL THEN 'created' ELSE 'missing' END ||
                     ' with ' || CASE WHEN v_asset IS NULL THEN 'no asset' ELSE 'an asset' END,
                     v_tid2 IS NOT NULL AND v_asset IS NULL);
END;
$$;

-- ---------------------------------------------------------------------
-- INVALID / EDGE TESTS  (each statement must be rejected)
-- ---------------------------------------------------------------------
DO $$
DECLARE
    v_tech INT;
    v_n    INT;
BEGIN
    PERFORM expect_error('Close a ticket without a resolution',
        'Rejected by business-rule trigger',
        $q$UPDATE tickets SET status = 'Closed', closed_at = now() WHERE ticket_id = 9$q$, '23514');

    PERFORM expect_error('Create a ticket for a user that does not exist',
        'Rejected by foreign key',
        $q$INSERT INTO tickets (user_id, title) VALUES (999, 'TEST: ghost user')$q$, '23503');

    PERFORM expect_error('Delete a user who still has tickets',
        'Rejected by foreign key (RESTRICT)',
        $q$DELETE FROM users WHERE user_id = 1$q$, '23503');

    PERFORM expect_error('Register a user with a duplicate email',
        'Rejected by UNIQUE constraint',
        $q$INSERT INTO users (full_name, email, user_type) VALUES ('Copy Cat', 'alice.johnson@example.com', 'Employee')$q$, '23505');

    PERFORM expect_error('Add a second active assignment to one ticket',
        'Rejected by partial unique index',
        $q$INSERT INTO assignments (ticket_id, technician_id) VALUES (4, 2)$q$, '23505');

    PERFORM expect_error('Assign a ticket to an inactive technician',
        'Rejected by trigger',
        $q$SELECT assign_ticket(4, 4)$q$, '23514');

    -- The failed reassignment above first ended the old assignment, then failed.
    -- Atomicity means that first step was undone: ticket 4 is still with Maria (1).
    SELECT technician_id, count(*) OVER () INTO v_tech, v_n
      FROM assignments WHERE ticket_id = 4 AND unassigned_at IS NULL;
    PERFORM log_test('Invalid', 'Failed reassignment leaves no partial change',
                     'Ticket 4 still has exactly 1 active assignment (technician 1)',
                     'Ticket 4 has ' || coalesce(v_n, 0) || ' active assignment (technician ' || coalesce(v_tech::TEXT, 'none') || ')',
                     v_tech = 1 AND v_n = 1);

    PERFORM expect_error('Use a priority outside the allowed list',
        'Rejected by CHECK constraint',
        $q$INSERT INTO tickets (user_id, title, priority) VALUES (1, 'TEST: bad priority', 'Urgent')$q$, '23514');

    PERFORM expect_error('Record a second resolution for one ticket',
        'Rejected by UNIQUE constraint',
        $q$INSERT INTO resolutions (ticket_id, resolution_summary) VALUES (1, 'TEST: duplicate')$q$, '23505');

    PERFORM expect_error('Assign a ticket that is already closed',
        'Rejected by function check',
        $q$SELECT assign_ticket(1, 2)$q$, 'P0001');

    PERFORM expect_error('Create a ticket with no title',
        'Rejected by NOT NULL',
        $q$INSERT INTO tickets (user_id, title) VALUES (1, NULL)$q$, '23502');

    PERFORM expect_error('Remove the closing time of a closed ticket',
        'Rejected by CHECK constraint',
        $q$UPDATE tickets SET closed_at = NULL WHERE ticket_id = 1$q$, '23514');
END;
$$;

-- ---------------------------------------------------------------------
-- RESULTS
-- ---------------------------------------------------------------------
\echo
\echo '=== TEST RESULTS ==='
SELECT test_id AS "#", category, test_name, expected, actual, status
FROM test_results ORDER BY test_id;

\echo '=== SUMMARY ==='
SELECT count(*) FILTER (WHERE status = 'Pass') AS passed,
       count(*) FILTER (WHERE status = 'Fail') AS failed,
       count(*)                                AS total
FROM test_results;
