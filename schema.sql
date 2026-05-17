-- HR & Payroll Management System Schema (PostgreSQL)

CREATE TABLE departments (
    dept_id SERIAL PRIMARY KEY,
    dept_name VARCHAR(100) NOT NULL,
    location VARCHAR(100),
    manager_id INT -- FK added later to avoid circular dependency
);

CREATE TABLE employees (
    emp_id SERIAL PRIMARY KEY,
    first_name VARCHAR(50) NOT NULL,
    last_name VARCHAR(50) NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    phone VARCHAR(20),
    hire_date DATE NOT NULL,
    job_title VARCHAR(100) NOT NULL,
    dept_id INT REFERENCES departments(dept_id),
    manager_id INT REFERENCES employees(emp_id),
    status VARCHAR(20) DEFAULT 'active' CHECK (status IN ('active', 'inactive'))
);

ALTER TABLE departments
ADD CONSTRAINT fk_dept_manager
FOREIGN KEY (manager_id) REFERENCES employees(emp_id);

CREATE TABLE salary_grades (
    grade_id SERIAL PRIMARY KEY,
    grade_name VARCHAR(50) NOT NULL,
    min_salary NUMERIC(12, 2) NOT NULL,
    max_salary NUMERIC(12, 2) NOT NULL
);

CREATE TABLE salaries (
    salary_id SERIAL PRIMARY KEY,
    emp_id INT REFERENCES employees(emp_id) ON DELETE CASCADE,
    base_salary NUMERIC(12, 2) NOT NULL,
    grade_id INT REFERENCES salary_grades(grade_id),
    effective_date DATE NOT NULL,
    end_date DATE
);

CREATE TABLE allowances (
    allowance_id SERIAL PRIMARY KEY,
    emp_id INT REFERENCES employees(emp_id) ON DELETE CASCADE,
    type VARCHAR(50) CHECK (type IN ('HRA', 'TA', 'Medical', 'Other')),
    amount NUMERIC(10, 2) NOT NULL,
    month INT CHECK (month BETWEEN 1 AND 12),
    year INT NOT NULL
);

CREATE TABLE deductions (
    deduction_id SERIAL PRIMARY KEY,
    emp_id INT REFERENCES employees(emp_id) ON DELETE CASCADE,
    type VARCHAR(50) CHECK (type IN ('PF', 'Tax', 'Insurance', 'Other')),
    amount NUMERIC(10, 2) NOT NULL,
    month INT CHECK (month BETWEEN 1 AND 12),
    year INT NOT NULL
);

CREATE TABLE payroll (
    payroll_id SERIAL PRIMARY KEY,
    emp_id INT REFERENCES employees(emp_id) ON DELETE CASCADE,
    month INT CHECK (month BETWEEN 1 AND 12),
    year INT NOT NULL,
    gross_pay NUMERIC(12, 2) NOT NULL,
    total_deductions NUMERIC(12, 2) NOT NULL,
    net_pay NUMERIC(12, 2) NOT NULL,
    processed_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE leaves (
    leave_id SERIAL PRIMARY KEY,
    emp_id INT REFERENCES employees(emp_id) ON DELETE CASCADE,
    leave_type VARCHAR(50) CHECK (leave_type IN ('sick', 'casual', 'annual')),
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    status VARCHAR(20) DEFAULT 'pending' CHECK (status IN ('approved', 'rejected', 'pending'))
);

CREATE TABLE leave_balance (
    balance_id SERIAL PRIMARY KEY,
    emp_id INT REFERENCES employees(emp_id) ON DELETE CASCADE,
    leave_type VARCHAR(50) CHECK (leave_type IN ('sick', 'casual', 'annual')),
    total_days INT NOT NULL,
    used_days INT DEFAULT 0,
    remaining_days INT GENERATED ALWAYS AS (total_days - used_days) STORED,
    UNIQUE(emp_id, leave_type)
);

CREATE TABLE attendance (
    attendance_id SERIAL PRIMARY KEY,
    emp_id INT REFERENCES employees(emp_id) ON DELETE CASCADE,
    date DATE NOT NULL,
    check_in TIME,
    check_out TIME,
    hours_worked NUMERIC(5, 2),
    status VARCHAR(20) CHECK (status IN ('present', 'absent', 'half-day', 'WFH')),
    UNIQUE(emp_id, date)
);

CREATE TABLE payroll_audit (
    audit_id SERIAL PRIMARY KEY,
    payroll_id INT,
    emp_id INT,
    action VARCHAR(50),
    action_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    details TEXT
);

-- Indexes for performance
CREATE INDEX idx_emp_dept ON employees(dept_id);
CREATE INDEX idx_payroll_date ON payroll(month, year);
CREATE INDEX idx_attendance_date ON attendance(date);
CREATE INDEX idx_salaries_emp ON salaries(emp_id);
