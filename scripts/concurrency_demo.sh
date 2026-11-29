#!/usr/bin/env bash
# Two PostgreSQL sessions assign ticket 9. Start with clean sample data.
# Usage: bash scripts/concurrency_demo.sh [database_name]
set -euo pipefail
DB="${1:-${PGDATABASE:-helpdesk}}"
export PAGER=cat

sql() {
    psql -X -d "$DB" -v ON_ERROR_STOP=1 "$@"
}

echo "Before: assignment rows for ticket 9"
sql -Atc "SELECT count(*) FROM assignments WHERE ticket_id = 9"

# Give this session a distinct name so we can wait until it holds the lock.
SESSION_A="helpdesk_assign_a_$$"
PGAPPNAME="$SESSION_A" sql -q -At > /dev/null <<'SQL' &
BEGIN;
SELECT assign_ticket(9, 1);
SELECT pg_sleep(3);
COMMIT;
SQL
session_pid=$!
trap 'wait "$session_pid" 2>/dev/null || true' EXIT

ready=
for ((attempt = 0; attempt < 30; attempt++)); do
    ready=$(sql -At -v app="$SESSION_A" <<'SQL'
SELECT 1 FROM pg_stat_activity
WHERE application_name = :'app' AND wait_event = 'PgSleep';
SQL
    )
    if [ "$ready" = 1 ]; then
        break
    fi
    sleep 0.1
done

if [ "$ready" != 1 ]; then
    echo "Session A did not reach the lock-holding step." >&2
    exit 1
fi

echo "Session A assigned ticket 9 to technician 1 and is holding the ticket lock."
echo "Session B is assigning ticket 9 to technician 2."
sql <<'SQL'
\timing on
SELECT assign_ticket(9, 2) AS new_assignment_id;
SQL
wait "$session_pid"
trap - EXIT

echo "After: assignment history for ticket 9"
sql -c "SELECT tech.full_name, a.unassigned_at IS NULL AS is_active
        FROM assignments a JOIN technicians tech USING (technician_id)
        WHERE a.ticket_id = 9 ORDER BY a.assignment_id"
active=$(sql -Atc "SELECT count(*) FROM assignments WHERE ticket_id = 9 AND unassigned_at IS NULL")
echo "Active assignments for ticket 9: $active"
test "$active" = 1
