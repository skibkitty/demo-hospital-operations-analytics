# Hospital Operations Analytics

A lightweight, dependency-free portfolio project that demonstrates healthcare data analysis using **SQLite**. The entire workflow -- schema creation, synthetic data loading, and five analytical queries -- runs locally with zero external services.

> **All data in this project is entirely synthetic. No real patient information (PHI) is used.**

---

## Schema

Three relational tables model core hospital operations:

| Table | Key Columns | Description |
|---|---|---|
| `departments` | `department_id`, `department_name`, `bed_count` | 8 hospital departments |
| `patients` | `patient_id`, `first_name`, `last_name`, `date_of_birth`, `gender`, `insurance` | 120 synthetic patients |
| `encounters` | `encounter_id`, `patient_id`, `department_id`, `admit_date`, `discharge_date`, `encounter_type`, `diagnosis_code`, `notes` | 356 encounters across 2025 |

Foreign keys link `encounters` to `patients` and `departments`. The dataset includes intentional data-quality issues (missing discharge dates, null diagnosis codes) and outlier stays to support realistic analysis.

---

## Analyses Performed

| # | Analysis | Techniques Used |
|---|---|---|
| 1 | **Monthly Admissions** -- encounter volume breakdown by type per month | `GROUP BY`, `CASE` expressions |
| 2 | **Average Length of Stay by Department** -- mean, min, max stay duration | `JOIN`, `AVG`, `MIN`, `MAX`, `julianday` |
| 3 | **Department Utilization** -- bed-days consumed vs. capacity | CTE, `JOIN`, percentage calculation |
| 4 | **Data Quality Audit** -- identifies missing and invalid records | `UNION ALL`, `GROUP BY`, `GROUP_CONCAT`, `NOT IN` subquery |
| 5 | **Outlier Analysis** -- flags unusually long stays | CTEs, window functions (ROW_NUMBER, COUNT OVER), IQR fence method

---

## Example Findings

- **ICU and Neurology** consistently show the highest average length of stay (~10+ days), reflecting acuity.
- **Emergency** has the highest encounter volume but shortest stays (mostly same-day ED visits).
- **Oncology** and **ICU** show the highest bed-day utilization relative to capacity.
- **8 records** have missing discharge dates (still admitted or data-entry gaps); **4 records** are missing diagnosis codes.
- **8 extreme outlier encounters** exceed 69 days (range 69-99), all involving complex clinical courses. The IQR method flags 48 stays above the statistical upper fence (~11 days), including 8 extreme stays ranging from 69–99 days

---

## How to Run

Requires only [SQLite](https://www.sqlite.org/download.html) (or the `sqlite3` command-line tool already on most systems).

```bash
# Create and populate the database
sqlite3 hospital.db < schema.sql

# Run all five analyses
sqlite3 -header -column hospital.db < analysis.sql
```

To run interactively:

```bash
sqlite3 hospital.db
```

```sql
-- Inside the SQLite shell
.read schema.sql
.read analysis.sql
```

---

## Project Structure

```
.
├── schema.sql      # Table definitions + synthetic data
├── analysis.sql    # Five labeled analytical queries
└── README.md       # This file
```

---

## License

This project is for educational and portfolio purposes. Use freely.
