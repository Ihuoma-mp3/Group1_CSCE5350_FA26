#!/usr/bin/env bash
# =====================================================================
# run_all.sh -- build the Help-Desk database, run every demo, run the tests.
#
# Usage:   ./run_all.sh [database_name]        (default database: helpdesk)
# Needs:   PostgreSQL 16 with psql on the PATH. Connection settings come
#          from the usual PGHOST / PGPORT / PGUSER / PGPASSWORD variables.
# Windows: run it in Git Bash or WSL, or follow the manual steps in README.md.
# Exit status is 0 only if all automated tests pass.
# =====================================================================
set -euo pipefail
export PAGER=cat
DB="${1:-helpdesk}"
cd "$(dirname "$0")"

# Create the database if it does not exist yet.
EXISTS=$(psql -X -d postgres -At -v ON_ERROR_STOP=1 -v db="$DB" <<'SQL'
SELECT 1 FROM pg_database WHERE datname = :'db';
SQL
)
if [ "$EXISTS" != 1 ]; then
    createdb "$DB"
    echo "Created database $DB"
fi

reset() {   # rebuild all tables and reload the sample data
    psql -X -d "$DB" -q -v ON_ERROR_STOP=1 -f sql/01_schema.sql
    psql -X -d "$DB" -q -v ON_ERROR_STOP=1 -f sql/02_sample_data.sql > /dev/null
}

echo "=== 1/4  Schema + sample data ==="
reset
psql -X -d "$DB" -Atc "SELECT 'tickets loaded: ' || count(*) FROM tickets"

echo; echo "=== 2/4  Representative queries (03_queries.sql) ==="
psql -X -d "$DB" -v ON_ERROR_STOP=1 -f sql/03_queries.sql

echo; echo "=== 3/4  Operations demo (04_operations_demo.sql) -- some errors are EXPECTED ==="
psql -X -d "$DB" -f sql/04_operations_demo.sql

echo; echo "=== 4/4  Automated tests (05_tests.sql, on fresh data) ==="
reset
psql -X -d "$DB" -v ON_ERROR_STOP=1 -f sql/05_tests.sql

FAILED=$(psql -X -d "$DB" -Atc "SELECT count(*) FROM test_results WHERE status = 'Fail'")

echo; echo "Resetting the database to clean sample data..."
reset

if [ "$FAILED" -eq 0 ]; then
    echo "ALL TESTS PASSED"
else
    echo "$FAILED TEST(S) FAILED"; exit 1
fi
