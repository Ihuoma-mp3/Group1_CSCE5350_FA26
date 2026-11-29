-- =====================================================================
-- File: 03_queries.sql -- representative queries and reports
-- Run AFTER 01_schema.sql and 02_sample_data.sql. These are read-only.
-- =====================================================================

\echo '--- Q1 (JOIN): every ticket with submitter, asset, and current technician'
SELECT t.ticket_id, t.title, t.priority, t.status,
       u.full_name    AS submitted_by,
       a.asset_tag,
       tech.full_name AS technician
FROM tickets t
JOIN users u                ON u.user_id = t.user_id
LEFT JOIN assets a          ON a.asset_id = t.asset_id
LEFT JOIN assignments asg   ON asg.ticket_id = t.ticket_id AND asg.unassigned_at IS NULL
LEFT JOIN technicians tech  ON tech.technician_id = asg.technician_id
ORDER BY t.ticket_id;

\echo '--- Q2 (AGGREGATION): ticket count by status'
SELECT status, COUNT(*) AS tickets
FROM tickets
GROUP BY status
ORDER BY CASE status WHEN 'Open' THEN 1 WHEN 'In Progress' THEN 2
                     WHEN 'Resolved' THEN 3 ELSE 4 END;

\echo '--- Q3 (AGGREGATION + LEFT JOIN): technician workload, including technicians with none'
SELECT tech.full_name, tech.is_active, COUNT(t.ticket_id) AS open_tickets
FROM technicians tech
LEFT JOIN assignments asg ON asg.technician_id = tech.technician_id AND asg.unassigned_at IS NULL
LEFT JOIN tickets t       ON t.ticket_id = asg.ticket_id AND t.status <> 'Closed'
GROUP BY tech.technician_id, tech.full_name, tech.is_active
ORDER BY open_tickets DESC, tech.full_name;

\echo '--- Q4 (AGGREGATION): average hours to close, by priority'
SELECT priority,
       COUNT(*) AS closed_tickets,
       ROUND(AVG(EXTRACT(EPOCH FROM (closed_at - created_at)) / 3600), 1) AS avg_hours_to_close
FROM tickets
WHERE status = 'Closed'
GROUP BY priority
ORDER BY avg_hours_to_close DESC;

\echo '--- Q5 (AGGREGATION + HAVING): assets with at least 2 tickets'
SELECT a.asset_tag, a.asset_type, COUNT(t.ticket_id) AS tickets
FROM assets a
LEFT JOIN tickets t ON t.asset_id = a.asset_id
GROUP BY a.asset_id, a.asset_tag, a.asset_type
HAVING COUNT(t.ticket_id) >= 2
ORDER BY tickets DESC, a.asset_tag;

\echo '--- Q6 (SUBQUERY): open or in-progress tickets with no current technician'
SELECT t.ticket_id, t.title, t.priority
FROM tickets t
WHERE t.status IN ('Open', 'In Progress')
  AND NOT EXISTS (SELECT 1 FROM assignments asg
                  WHERE asg.ticket_id = t.ticket_id AND asg.unassigned_at IS NULL)
ORDER BY t.ticket_id;

\echo '--- Q7 (CTE): technicians whose workload is above the average workload'
WITH workload AS (
    SELECT tech.full_name, COUNT(t.ticket_id) AS open_tickets
    FROM technicians tech
    LEFT JOIN assignments asg ON asg.technician_id = tech.technician_id AND asg.unassigned_at IS NULL
    LEFT JOIN tickets t       ON t.ticket_id = asg.ticket_id AND t.status <> 'Closed'
    WHERE tech.is_active
    GROUP BY tech.technician_id, tech.full_name
)
SELECT full_name, open_tickets
FROM workload
WHERE open_tickets > (SELECT AVG(open_tickets) FROM workload);

\echo '--- Q8 (VIEW): the open-ticket board, highest priority first'
SELECT ticket_id, title, priority, status, technician
FROM v_ticket_board
WHERE status <> 'Closed'
ORDER BY CASE priority WHEN 'Critical' THEN 1 WHEN 'High' THEN 2
                       WHEN 'Medium' THEN 3 ELSE 4 END,
         ticket_id;

\echo '--- Q9 (AUDIT): full status history of ticket 5 (the reassigned ticket)'
SELECT h.history_id, h.old_status, h.new_status
FROM status_history h
WHERE h.ticket_id = 5
ORDER BY h.history_id;

\echo '--- Q10 (JOIN): technicians assigned to ticket 5 over time'
SELECT tech.full_name, asg.assigned_at, asg.unassigned_at
FROM assignments asg
JOIN technicians tech ON tech.technician_id = asg.technician_id
WHERE asg.ticket_id = 5
ORDER BY asg.assigned_at;

\echo '--- Q11 (JOIN + AGGREGATION): average hours from creation to resolution'
SELECT COUNT(*) AS tickets_with_resolution,
       ROUND(AVG(EXTRACT(EPOCH FROM (r.resolved_at - t.created_at)) / 3600), 2)
           AS avg_hours_to_resolution
FROM tickets t
JOIN resolutions r ON r.ticket_id = t.ticket_id;
