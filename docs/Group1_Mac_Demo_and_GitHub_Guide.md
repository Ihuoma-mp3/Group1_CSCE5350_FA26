# Group 1 Mac demo and GitHub guide

Start with the project in one sentence. The database tracks support tickets from the first report to closure, stores who handled each ticket, and gives managers reports about the work queue. Dyuthisree Marigidda and Precious Ihedoro are the Group 1 team members listed in the submitted proposal.

## How the final design follows the submitted proposal

The original Lucidchart image is in **docs/er_diagram_lucid.png**. The final diagram is in **docs/report/er_diagram.pdf**, the report, and slide 3. Start at **tickets** and trace each line to its other table. At either end, the crow’s-foot mark tells you how many records at that end can belong to one record at the opposite end.

| Proposal entity | PostgreSQL table and key | How to explain it |
| --- | --- | --- |
| User | **users**, PK **user_id** | One user can submit zero or many tickets. Every ticket must have one submitter through **tickets.user_id**. Employees and customers share the same table. |
| Asset | **assets**, PK **asset_id** | An asset can be referenced by zero or many tickets. A ticket can have zero or one asset. A password reset, for example, can have a NULL asset ID. |
| Ticket | **tickets**, PK **ticket_id** | One row holds the issue, priority, current status, and timestamps. It points to its user and optional asset. |
| Technician | **technicians**, PK **technician_id** | One technician may have zero or many assignments across tickets and over time. Each assignment points to one technician. |
| Assignment | **assignments**, PK **assignment_id** | Each row points to one ticket and one technician. A ticket can have many assignment rows over its lifetime. **unassigned_at IS NULL** identifies the current row. The partial unique index allows at most one current row per ticket. |
| Status History | **status_history**, PK **history_id** | Every history row references one ticket. The foreign key allows zero or many history rows per ticket, and the normal ticket-insert trigger creates the first row automatically. Reassignment can happen without a new status entry if the status stays In Progress. |
| Resolution | **resolutions**, PK **resolution_id** | Every resolution references one ticket. The unique foreign key **ticket_id** allows at most one resolution. A trigger checks that a resolution exists before closure. |

**Primary key** means an identifier unique within a table. **Foreign key** means a reference to an existing row in another table. **Optional** means the referring column can be NULL, as with the asset. The proposal pictured the entities and relationships. The final diagram specifies the implemented keys, separate relationship endpoints, and workflow rules.

### What the database does when you run it

~~~mermaid
flowchart LR
    A["Open"] --> B["In Progress"]
    B --> C["Resolved"]
    C --> D["Closed"]
~~~

- **create_ticket** inserts an Open ticket and returns its ID. The history trigger records the initial status.
- **assign_ticket** locks the ticket row, ends any current assignment, inserts the new assignment, and moves an Open ticket to In Progress. The database rejects a new assignment to an inactive technician.
- **resolve_ticket** saves the summary in the resolutions table and sets the ticket status to Resolved. The resolution timestamp marks when the fix was recorded.
- **close_ticket** ends the current assignment and marks the ticket Closed. The database checks for a resolution during the status update. When that check fails, the attempted changes roll back with the statement.
- A **view** is a saved query. **v_ticket_board** combines ticket, submitter, asset, and technician details. **v_technician_workload** counts current assignments on non-closed tickets.

### The four reports in the proposal

| Proposal question | SQL | Verified result on the clean sample |
| --- | --- | --- |
| How many tickets are Open or In Progress? | Q2 groups tickets by status. | 2 Open and 4 In Progress, for 6 across those two statuses. There are also 1 Resolved and 5 Closed. |
| How many active tickets are assigned to each technician? | Q3 counts active assignment rows for non-closed tickets. | Chen 3, Maria 1, Raj 1, Alex 0. This includes the Resolved ticket awaiting closure. Alex still appears with zero because of the left join. |
| What is the average time from creation to resolution? | Q11 joins tickets and resolutions and averages **resolved_at − created_at**. | 27.25 hours across 6 tickets with a resolution. Ticket 7 counts even though it is awaiting closure. |
| Which assets are associated with the most tickets? | Q5 ranks asset tags with at least two tickets. | LAP-1001 has 3 tickets and PRN-2001 has 2. |

Q4 measures **closed_at − created_at** for Closed tickets and groups the result by priority. Use Q11 whenever the question says *resolution*. When a ticket has been fixed and is awaiting administrative closure, it contributes to Q11 and is outside Q4’s Closed-only population.

### Files to know for the presentation

| File | Role |
| --- | --- |
| **sql/01_schema.sql** | Creates the seven tables, keys, indexes, triggers, functions, and views. It resets the project tables when rerun. |
| **sql/02_sample_data.sql** | Loads 6 users, 4 technicians, 6 assets, and 12 tickets. Status changes populate the audit trail. |
| **sql/03_queries.sql** | Runs 11 read-only queries, including the four reports described in the proposal. |
| **sql/04_operations_demo.sql** | Shows inserts, an update, deletion rules, a committed transaction, and a rolled-back reassignment. |
| **sql/05_tests.sql** | Runs 9 valid scenarios and 12 invalid or edge scenarios with expected and actual outcomes. |
| **run_all.sh** | Creates or reuses the named project database, loads sample data, runs queries and demos, runs tests, and resets sample data for rehearsal. |
| **scripts/presentation_demo.sql** | Runs the four presentation steps with a savepoint and then rolls back the demo rows. |
| **scripts/concurrency_demo.sh** | Uses two sessions to show how the ticket row lock serializes reassignment. |

The proposal considered Python and possibly FastAPI or Streamlit. The implemented interface is PostgreSQL through **psql**, with SQL and PL/pgSQL for the database and Bash for repeatable runs. Python generates some report assets. A web application remains future work.

## Run the project in VS Code

Open the extracted **helpdesk** folder in VS Code. In **Terminal → New Terminal**, run the commands below. Keep the existing PostgreSQL installation if the version check succeeds. If you installed via Homebrew and the command is missing, run the first two commands. If you have no PostgreSQL installation, install it with **brew install postgresql@16** first.

~~~bash
export PATH="$(brew --prefix postgresql@16)/bin:$PATH" # for Homebrew
brew services start postgresql@16                      # if the service is stopped
psql -d postgres -c "SHOW server_version;"
~~~

Run this once from the project folder before the demo.

~~~bash
bash run_all.sh helpdesk_csce5350
~~~

Look for **21 passed, 0 failed** and **ALL TESTS PASSED**. The operations demo intentionally produces three errors before the automated tests run. The runner rebuilds the project tables, so use the project database named above. The Homebrew database role often matches your Mac username. If your existing PostgreSQL installation uses a different role or port, use its known connection settings.

### Show the live demo

Run this while the slides are on slide 7. The script runs all four steps and prints everything in order. Walk through the output on slides 7–9, then go back to the slides for the concurrency example.

~~~bash
psql -X -d helpdesk_csce5350 -f scripts/presentation_demo.sql
~~~

| What you show | What you say |
| --- | --- |
| A printer ticket starts as Open | The create function stores the ticket and returns its ID. A trigger writes the first status-history row. |
| Assigning it to Maria changes the status to In Progress | The assignment function saves the technician and updates the ticket. |
| Maria’s workload rises from one to two | The workload view uses a left join and a count, so it also shows technicians with zero work. |
| Closing before resolution raises an error | The trigger rejects the closing write. Rolling back to a savepoint preserves the existing assignment so the script can continue. |
| The fixed ticket closes and the four statuses appear | Resolving records the fix. Closing ends the active assignment, and the history shows the complete workflow. |

The script rolls back its demo data at the end. It can be rehearsed again immediately, and the ticket ID can increase between runs.

Optional concurrency demo from a freshly seeded project database

~~~bash
bash scripts/concurrency_demo.sh helpdesk_csce5350
~~~

Maria’s assignment is recorded first. Raj’s session waits for the row lock, then reassigns the ticket. The output should show two assignment rows and one active assignment. The workload figures on the slides are from the clean sample or from the live demo before running the concurrency script.

### Rehearse the timing with Precious

| Slides | Suggested speaker and time | Focus |
| --- | --- | --- |
| 1–5 | Dyuthi, about 5 min 45 sec | Objective, users, proposal ER diagram, keys, and how the project runs. |
| 6–10 | Precious, about 9 min 15 sec | Ticket workflow, live demo, reports, the expected rejected closure, and concurrent reassignment. |
| 11–13 | Dyuthi and Precious, about 3 min 45 sec | Test results, limitations, and one takeaway from each teammate. |
| 14–15 | Either speaker during questions | The four proposal report results and references. |

This is a suggested speaking order. Agree on who will explain each teammate’s actual work. Save the output in **docs/presentation_demo_output.txt** as a fallback if the live database is unavailable.

### What to know for questions

- **What does PostgreSQL do?** It stores records, executes SQL, and enforces the constraints. **psql** is the terminal client that sends it commands. **VS Code** is where you read, edit, and run the project files.
- **Why separate assignments from tickets?** A ticket can have multiple technicians over its lifetime, and a technician can work on multiple tickets. An assignment records the technician and when that assignment started and ended.
- **How does it prevent two active assignments?** A partial unique index allows at most one row per ticket with an empty end time. The row lock lets concurrent assignment requests run in sequence so both can complete.
- **What does rollback protect?** If reassignment to an inactive technician fails after attempting to end the current assignment, PostgreSQL undoes the attempted change. The original technician stays assigned.
- **What is the difference between status history and assignments?** One records changes to the ticket’s state. The other records who worked on it. Reassigning a ticket that is already In Progress can change the technician without producing a new status-history row.
- **What is the main limitation?** This is a database project with a terminal interface. A customer-facing application would need roles, permissions, and user-facing screens. The four-step flow is the normal workflow, and direct writes can bypass parts of it.
- **What is each teammate’s contribution?** Confirm this together and describe your actual design, implementation, verification, and presentation work. The proposed speaking split in the PowerPoint notes is a rehearsal aid. Verify your course’s requirements for disclosing AI assistance before submission.

### Common setup errors

| If you see | Check |
| --- | --- |
| **psql: command not found** | For Homebrew, set PATH with the command above, then run **psql --version**. |
| **connection refused** or **No such file or directory** | Check **brew services list** if Homebrew manages your server, then verify with **psql -d postgres -c "SHOW server_version;"**. Use the host and port configured for your installation if they differ. |
| **role “postgres” does not exist** | Follow your installation’s role settings. Try the default Mac username by opening a fresh terminal or clearing a previously set **PGUSER=postgres**. |
| A shell error after typing **SELECT** | First enter **psql -d helpdesk_csce5350**. Type SQL at the PostgreSQL prompt. Use **\q** to return to the Mac shell. |
| No demo ticket with ID 13 on the second run | Use the ID printed by the script. PostgreSQL can consume sequence values even after rollback. |

## Publish the project to the private GitHub repository

Use GitHub access that can write to **Ihuoma-mp3/Group1_CSCE5350_FA26**. If you already have the repository open locally, use that checkout. Otherwise clone it first with VS Code’s **Git: Clone** command, or with GitHub CLI.

~~~bash
gh auth login
gh repo clone Ihuoma-mp3/Group1_CSCE5350_FA26
cd Group1_CSCE5350_FA26
git status --short
git switch -c finalize-helpdesk
~~~

Copy the **contents** of the extracted **helpdesk** folder into the checkout root so **sql/**, **scripts/**, **docs/**, **README.md**, and **run_all.sh** sit next to the checkout’s hidden Git directory. Compare existing files before replacing them, especially the README. Keep teammate files and repository history. After reviewing the diff, stage the project files, commit, and push the branch.

~~~bash
git status --short
git diff
git add -- README.md run_all.sh sql/ scripts/ docs/
git diff --cached --stat
git diff --cached
git commit -m "Finalize help-desk database project"
git push -u origin finalize-helpdesk
gh pr create --fill
~~~

Review and merge the PR so the final files appear on the default branch. Open the private repository as an authorized user and verify that **docs/Group1_Final_Report.pdf** appears alongside the SQL, tests, and README. Confirm the instructor has access through the course’s procedure.

## Submit on Canvas

- **Report assignment** — upload **Group1_Final_Report.pdf**.
- **Presentation assignment** — upload **Group1_Final_Presentation.pptx** after both teammates review it. The 15-slide deck contains speaker notes and two backup slides.
- The optional backup video can be up to five minutes. To record one, run the same demo and narrate the operation, workload report, and rejected closure.
