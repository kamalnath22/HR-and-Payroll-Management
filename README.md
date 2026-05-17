# HR & Payroll Management System

A complete Database system for managing Human Resources and Payroll operations, designed in PostgreSQL (3NF normalized).

## 🗄️ Database Schema & ER Diagram

The database uses a fully normalized schema encompassing:
- **Employees & Departments**: Hierarchical structure with managers.
- **Salaries & Grades**: Tracking current and historical salaries.
- **Attendance & Leaves**: Full tracking of check-ins, leaves, and balances.
- **Payroll & Deductions/Allowances**: Monthly processing of salary records.

### ER Diagram

```mermaid
erDiagram
    DEPARTMENTS ||--o{ EMPLOYEES : "has"
    EMPLOYEES ||--o{ EMPLOYEES : "manages"
    EMPLOYEES ||--o{ SALARIES : "receives"
    SALARY_GRADES ||--o{ SALARIES : "defines"
    EMPLOYEES ||--o{ ALLOWANCES : "gets"
    EMPLOYEES ||--o{ DEDUCTIONS : "pays"
    EMPLOYEES ||--o{ PAYROLL : "earns"
    EMPLOYEES ||--o{ LEAVES : "requests"
    EMPLOYEES ||--|| LEAVE_BALANCE : "has"
    EMPLOYEES ||--o{ ATTENDANCE : "records"
    PAYROLL ||--o{ PAYROLL_AUDIT : "logs"

    DEPARTMENTS {
        int dept_id PK
        string dept_name
        string location
        int manager_id FK
    }
    EMPLOYEES {
        int emp_id PK
        string first_name
        string last_name
        string email
        date hire_date
        int dept_id FK
        int manager_id FK
    }
    SALARY_GRADES {
        int grade_id PK
        string grade_name
        numeric min_salary
        numeric max_salary
    }
    SALARIES {
        int salary_id PK
        int emp_id FK
        numeric base_salary
        int grade_id FK
    }
    PAYROLL {
        int payroll_id PK
        int emp_id FK
        int month
        int year
        numeric gross_pay
        numeric net_pay
    }
```

*Note: For a visual representation, you can copy the Mermaid diagram above into [mermaid.live](https://mermaid.live) or use a tool like draw.io.*

## 🚀 How to Run

1. **Prerequisites**: PostgreSQL must be installed on your machine.
2. **Setup Database**:
   ```bash
   psql -U postgres -c "CREATE DATABASE hr_payroll;"
   psql -U postgres -d hr_payroll -f schema.sql
   ```
3. **Seed Dummy Data**:
   ```bash
   psql -U postgres -d hr_payroll -f seed_data.sql
   ```
4. **Create Stored Procedures, Views, and Triggers**:
   ```bash
   psql -U postgres -d hr_payroll -f procedures.sql
   ```
5. **Run Queries**:
   You can run any queries from `queries.sql` to test the functionality.
   ```bash
   psql -U postgres -d hr_payroll -f queries.sql
   ```

## 📁 File Structure

- `schema.sql`: Contains the CREATE TABLE statements for all 10 entities, adhering to 3NF. Include indexes for query optimization.
- `seed_data.sql`: Large batch of realistic INSERT statements (5 departments, 35 employees, 12 months of payroll/allowance data).
- `procedures.sql`: Contains all Stored Procedures (e.g., auto-calculate payroll, apply leave), Views (e.g., employee summary, monthly payroll), and Triggers (e.g., soft delete, audit logging).
- `queries.sql`: Contains basic, intermediate, and advanced queries categorized appropriately (using Window Functions, Joins, Aggregations).

## ⚡ Indexing & Performance
We have created indexes on:
- `employees(dept_id)`: Improves join performance when querying employees by department.
- `payroll(month, year)`: Speeds up monthly aggregation queries.
- `attendance(date)`: Optimizes daily attendance tracking and filtering.
- `salaries(emp_id)`: Improves looking up a specific employee's active salary.
