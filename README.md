# Group1_CSCE5350_FA26 — Help-Desk Ticket System

**Course:** CSCE 5350 Fundamentals of Database Systems, Fall 2026, University of North Texas
**DBMS:** PostgreSQL 16 (plain SQL and PL/pgSQL; no application framework)

## Team Members
- Dyuthisree Marigidda
- Precious Ihedoro

## Project Description
A database for tracking technical-support tickets from the moment a user reports a problem until a technician resolves it, without losing track of who is working on what.

**Intended users**
- **Employees and customers** report issues (create tickets) and follow their status.
- **Help-desk technicians** receive assignments, update ticket status, and record resolutions.
- **A help-desk manager** monitors open tickets and technician workload.

**What the database manages:** users, technicians, assets, tickets, assignments (with history), ticket status history, and resolutions.

**Main operations:** create a ticket · assign or reassign it to a technician · update its status · record a resolution · close the ticket.

**Reports the database can answer:** open tickets by status, technician workload, average time to resolution (Q11), average time to close by priority (Q4), assets with the most tickets, and tickets that still have no technician.

**Key business rule:** a ticket cannot be closed until a resolution has been recorded for it (enforced by a trigger). Other rules: one active technician per ticket, no assignments to inactive technicians, and no deleting a user who still has tickets.

**Alternate idea (not built):** Inventory and Order System.

## Repository Contents

| Path | Purpose |
|---|---|
| `sql/01_schema.sql` | Tables, constraints, indexes, triggers, stored functions, views |
| `sql/02_sample_data.sql` | Sample data: 6 users, 4 technicians, 6 assets, 12 tickets, and more |
| `sql/03_queries.sql` | Representative queries: joins, aggregation, subquery, CTE, view |
| `sql/04_operations_demo.sql` | INSERT / UPDATE / DELETE, a committed and a rolled-back transaction, blocked rule violations |
| `sql/05_tests.sql` | Automated tests: 9 normal cases and 12 invalid or edge cases |
| `scripts/presentation_demo.sql` | Live demo with a ticket, workload report, and rejected closure |
| `scripts/concurrency_demo.sh` | Two sessions assign the same ticket at once |
| `run_all.sh` | Builds everything, runs all of the above, reports pass/fail |
| `docs/` | Captured outputs, ER diagram, and the final report |

## Proposal and final design

The seven entities in the submitted proposal map to the seven tables in the final schema.
The [original proposal diagram](docs/er_diagram_lucid.png) shows the conceptual model.
The [final diagram](docs/report/er_diagram.pdf) shows the database keys, exact cardinalities, and workflow rules.

The clean sample contains 2 Open and 4 In Progress tickets (Q2). Technician workload counts current assignments on non-closed tickets (Q3), including Resolved tickets awaiting closure. LAP-1001 has the most tickets (Q5). The 6 tickets with a resolution average 27.25 hours from creation to resolution (Q11), including one ticket that is Resolved and still awaiting closure. The separate Q4 report measures time to close by priority.

## Setup

### 1. Install PostgreSQL 16
Install PostgreSQL 16 from <https://www.postgresql.org/download/>. If you already have PostgreSQL 16 running locally, use that installation. On macOS with Homebrew:

```bash
brew install postgresql@16
export PATH="$(brew --prefix postgresql@16)/bin:$PATH"
brew services start postgresql@16
psql -d postgres -c "SHOW server_version;"
```

With a standard Homebrew installation, the database role defaults to your Mac username. Use `PGUSER` to select another role if your setup requires it.

### 2. Run everything (macOS, Linux, Windows with Git Bash or WSL)
```bash
bash run_all.sh helpdesk_csce5350
```
The last line should read `ALL TESTS PASSED`. Use a dedicated project database. The schema deliberately drops and recreates the project tables.

### 2 (alternative). Run step by step (works in any terminal, including Windows PowerShell)
```
psql -U postgres -d postgres -c "CREATE DATABASE helpdesk;"
psql -U postgres -d helpdesk -f sql/01_schema.sql
psql -U postgres -d helpdesk -f sql/02_sample_data.sql
psql -U postgres -d helpdesk -f sql/03_queries.sql
psql -U postgres -d helpdesk -f sql/04_operations_demo.sql     # some errors are expected
psql -U postgres -d helpdesk -f sql/01_schema.sql              # reset before the tests
psql -U postgres -d helpdesk -f sql/02_sample_data.sql
psql -U postgres -d helpdesk -f sql/05_tests.sql
```
`04_operations_demo.sql` and `05_tests.sql` change data, so rerun `01` and `02` to get back to the clean sample data. Run `01` before `02` on a dedicated project database. This replaces its project data.

### 3. Try it yourself
```
psql -U postgres -d helpdesk
helpdesk=# SELECT * FROM v_ticket_board;                 -- all tickets with submitter and technician
helpdesk=# SELECT * FROM v_technician_workload;          -- workload per technician
helpdesk=# SELECT create_ticket(1, NULL, 'Mouse not working', 'Cursor jumps.', 'Low');
helpdesk=# SELECT assign_ticket(13, 2);                  -- assign (or reassign) ticket 13 to technician 2
helpdesk=# SELECT resolve_ticket(13, 'Replaced the mouse.');
helpdesk=# SELECT close_ticket(13);
```

### 4. Presentation demonstration

Run from the repository root after seeding the project database.

```bash
psql -X -d helpdesk_csce5350 -f scripts/presentation_demo.sql
```

An error about a missing resolution is expected. The script then records a resolution,
closes the ticket, prints the four status-history entries, and rolls back the demo rows
so it can be run again. PostgreSQL may skip identity values on subsequent runs.

### 5. Optional two-session assignment

```bash
bash run_all.sh helpdesk_csce5350
bash scripts/concurrency_demo.sh helpdesk_csce5350
```

Session B waits roughly three seconds while A holds the ticket lock. The final
query should show two historical rows with one active assignment.

## Current Status
Database design, implementation, sample data, and tests are complete (21 of 21 automated tests pass). Final report: see `docs/`.

## Sources and AI Assistance
PostgreSQL 16 documentation (triggers, partial indexes, explicit locking). The submitted proposal diagram was drawn in Lucidchart. The final diagram was redrawn from that model and the implemented schema. Claude (Anthropic) was used to help draft the SQL scripts, the test harness, and the report text; ChatGPT helped revise the runner, independently verify the database, and prepare presentation and report materials. See the References section of the final report.
