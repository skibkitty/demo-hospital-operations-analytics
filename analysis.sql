-- Hospital Operations Analytics - Analysis Queries
-- Run after schema.sql to create and populate the database.
-- All queries are compatible with SQLite 3.x.

PRAGMA foreign_keys = ON;

-- ════════════════════════════════════════════════════════════════
-- ANALYSIS 1: Monthly Admissions
-- Shows total admissions and ED visits per month over the year.
-- ════════════════════════════════════════════════════════════════
SELECT
    strftime('%Y-%m', e.admit_date)          AS month,
    COUNT(*)                                  AS total_encounters,
    SUM(CASE WHEN e.encounter_type = 'Inpatient' THEN 1 ELSE 0 END)
                                              AS inpatient_admits,
    SUM(CASE WHEN e.encounter_type = 'ED'      THEN 1 ELSE 0 END)
                                              AS ed_visits,
    SUM(CASE WHEN e.encounter_type = 'Outpatient' THEN 1 ELSE 0 END)
                                              AS outpatient_visits
FROM encounters e
GROUP BY strftime('%Y-%m', e.admit_date)
ORDER BY month;


-- ════════════════════════════════════════════════════════════════
-- ANALYSIS 2: Average Length of Stay by Department
-- Only completed inpatient stays (discharge_date IS NOT NULL).
-- ════════════════════════════════════════════════════════════════
SELECT
    d.department_name,
    COUNT(*)                                   AS stays,
    ROUND(AVG(
        julianday(e.discharge_date)
      - julianday(e.admit_date)
    ), 1)                                      AS avg_los_days,
    MIN(julianday(e.discharge_date)
      - julianday(e.admit_date))               AS min_los_days,
    MAX(julianday(e.discharge_date)
      - julianday(e.admit_date))               AS max_los_days
FROM encounters e
JOIN departments d ON d.department_id = e.department_id
WHERE e.encounter_type = 'Inpatient'
  AND e.discharge_date IS NOT NULL
GROUP BY d.department_name
ORDER BY avg_los_days DESC;


-- ════════════════════════════════════════════════════════════════
-- ANALYSIS 3: Department Utilization
-- Bed-days used vs. available capacity per department.
-- Uses completed inpatient stays only.
-- ════════════════════════════════════════════════════════════════
WITH bed_days_used AS (
    SELECT
        e.department_id,
        SUM(julianday(e.discharge_date) - julianday(e.admit_date))
            AS total_bed_days
    FROM encounters e
    WHERE e.encounter_type = 'Inpatient'
      AND e.discharge_date IS NOT NULL
    GROUP BY e.department_id
)
SELECT
    d.department_name,
    d.bed_count,
    CAST(b.total_bed_days AS INTEGER)                     AS bed_days_used,
    d.bed_count * 365                                     AS available_bed_days,
    ROUND(100.0 * b.total_bed_days / (d.bed_count * 365), 1)
                                                         AS utilization_pct
FROM departments d
JOIN bed_days_used b ON b.department_id = d.department_id
ORDER BY utilization_pct DESC;


-- ════════════════════════════════════════════════════════════════
-- ANALYSIS 4: Data Quality Audit
-- Identifies records with missing or suspicious values.
-- ════════════════════════════════════════════════════════════════
SELECT
    'Missing discharge_date'                     AS issue,
    COUNT(*)                                     AS record_count,
    GROUP_CONCAT(e.encounter_id)                 AS encounter_ids
FROM encounters e
WHERE e.discharge_date IS NULL

UNION ALL

SELECT
    'Missing diagnosis_code',
    COUNT(*),
    GROUP_CONCAT(encounter_id)
FROM encounters
WHERE diagnosis_code IS NULL

UNION ALL

SELECT
    'Admit date after discharge date',
    COUNT(*),
    GROUP_CONCAT(encounter_id)
FROM encounters
WHERE discharge_date IS NOT NULL
  AND admit_date > discharge_date

UNION ALL

SELECT
    'Patient not found (orphan encounter)',
    COUNT(*),
    GROUP_CONCAT(encounter_id)
FROM encounters
WHERE patient_id NOT IN (SELECT patient_id FROM patients)

UNION ALL

SELECT
    'Department not found (orphan encounter)',
    COUNT(*),
    GROUP_CONCAT(encounter_id)
FROM encounters
WHERE department_id NOT IN (SELECT department_id FROM departments)

ORDER BY record_count DESC;


-- ════════════════════════════════════════════════════════════════
-- ANALYSIS 5: Outlier Analysis - Unusually Long Stays
-- Uses IQR method via CTE and window functions (ROW_NUMBER, COUNT OVER).
-- ════════════════════════════════════════════════════════════════
WITH completed_stays AS (
    SELECT
        e.encounter_id,
        e.patient_id,
        p.first_name || ' ' || p.last_name    AS patient_name,
        d.department_name,
        e.admit_date,
        e.discharge_date,
        julianday(e.discharge_date)
          - julianday(e.admit_date)            AS los_days
    FROM encounters e
    JOIN patients   p ON p.patient_id     = e.patient_id
    JOIN departments d ON d.department_id  = e.department_id
    WHERE e.encounter_type = 'Inpatient'
      AND e.discharge_date IS NOT NULL
),
ranked AS (
    SELECT
        los_days,
        ROW_NUMBER() OVER (ORDER BY los_days)  AS rn,
        COUNT(*)     OVER ()                    AS n
    FROM completed_stays
),
quartiles AS (
    SELECT
        MIN(CASE WHEN rn = CAST(n * 0.25 AS INTEGER) + 1
                 THEN los_days END)            AS q1,
        MIN(CASE WHEN rn = CAST(n * 0.75 AS INTEGER) + 1
                 THEN los_days END)            AS q3
    FROM ranked
),
bounds AS (
    SELECT
        q1,
        q3,
        q3 - q1                                AS iqr,
        q3 + 1.5 * (q3 - q1)                  AS upper_fence
    FROM quartiles
)
SELECT
    cs.encounter_id,
    cs.patient_name,
    cs.department_name,
    cs.admit_date,
    cs.discharge_date,
    CAST(cs.los_days AS INTEGER)                AS los_days,
    ROUND(b.upper_fence, 1)                     AS upper_fence
FROM completed_stays cs
CROSS JOIN bounds b
WHERE cs.los_days > b.upper_fence
ORDER BY cs.los_days DESC;
