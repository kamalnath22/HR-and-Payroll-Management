-- BASIC QUERIES

-- List all employees with their department and manager name
SELECT 
    e.first_name || ' ' || e.last_name AS employee_name,
    d.dept_name,
    m.first_name || ' ' || m.last_name AS manager_name
FROM employees e
LEFT JOIN departments d ON e.dept_id = d.dept_id
LEFT JOIN employees m ON e.manager_id = m.emp_id;

-- Find employees hired in the last 1 year
SELECT * 
FROM employees 
WHERE hire_date >= CURRENT_DATE - INTERVAL '1 year';

-- Get total headcount per department
SELECT 
    d.dept_name, 
    COUNT(e.emp_id) as headcount
FROM departments d
LEFT JOIN employees e ON d.dept_id = e.dept_id
GROUP BY d.dept_name;


-- INTERMEDIATE QUERIES

-- Calculate monthly gross pay = base_salary + all allowances (For a specific month, e.g., Month 1, 2023)
SELECT 
    e.emp_id,
    e.first_name,
    s.base_salary,
    COALESCE(SUM(a.amount), 0) as total_allowances,
    (s.base_salary + COALESCE(SUM(a.amount), 0)) as gross_pay
FROM employees e
JOIN salaries s ON e.emp_id = s.emp_id AND s.end_date IS NULL
LEFT JOIN allowances a ON e.emp_id = a.emp_id AND a.month = 1 AND a.year = 2023
GROUP BY e.emp_id, e.first_name, s.base_salary;

-- Calculate net pay = gross_pay - total_deductions
WITH MonthlyGross AS (
    SELECT 
        e.emp_id,
        (s.base_salary + COALESCE(SUM(a.amount), 0)) as gross_pay
    FROM employees e
    JOIN salaries s ON e.emp_id = s.emp_id AND s.end_date IS NULL
    LEFT JOIN allowances a ON e.emp_id = a.emp_id AND a.month = 1 AND a.year = 2023
    GROUP BY e.emp_id, s.base_salary
),
MonthlyDeductions AS (
    SELECT 
        emp_id, 
        COALESCE(SUM(amount), 0) as total_deductions
    FROM deductions
    WHERE month = 1 AND year = 2023
    GROUP BY emp_id
)
SELECT 
    mg.emp_id,
    mg.gross_pay,
    COALESCE(md.total_deductions, 0) as total_deductions,
    (mg.gross_pay - COALESCE(md.total_deductions, 0)) as net_pay
FROM MonthlyGross mg
LEFT JOIN MonthlyDeductions md ON mg.emp_id = md.emp_id;

-- Find employees with pending leave requests
SELECT 
    e.first_name, 
    e.last_name, 
    l.leave_type, 
    l.start_date, 
    l.end_date
FROM leaves l
JOIN employees e ON l.emp_id = e.emp_id
WHERE l.status = 'pending';

-- Get attendance summary (present/absent days) per employee per month
SELECT 
    emp_id,
    EXTRACT(MONTH FROM date) as month,
    EXTRACT(YEAR FROM date) as year,
    COUNT(CASE WHEN status = 'present' THEN 1 END) as present_days,
    COUNT(CASE WHEN status = 'absent' THEN 1 END) as absent_days,
    COUNT(CASE WHEN status = 'half-day' THEN 1 END) as half_days,
    COUNT(CASE WHEN status = 'WFH' THEN 1 END) as wfh_days
FROM attendance
GROUP BY emp_id, EXTRACT(YEAR FROM date), EXTRACT(MONTH FROM date);


-- ADVANCED QUERIES (Window Functions)

-- Rank employees by salary within each department using RANK()
SELECT 
    e.first_name, 
    e.last_name, 
    d.dept_name, 
    s.base_salary,
    RANK() OVER(PARTITION BY e.dept_id ORDER BY s.base_salary DESC) as salary_rank
FROM employees e
JOIN salaries s ON e.emp_id = s.emp_id AND s.end_date IS NULL
JOIN departments d ON e.dept_id = d.dept_id;

-- Calculate running total of payroll cost per month using SUM() OVER()
SELECT 
    year,
    month,
    SUM(gross_pay) as monthly_cost,
    SUM(SUM(gross_pay)) OVER(ORDER BY year, month) as running_total_cost
FROM payroll
GROUP BY year, month;

-- Find the salary difference between each employee and the department average using AVG() OVER()
SELECT 
    e.first_name,
    d.dept_name,
    s.base_salary,
    AVG(s.base_salary) OVER(PARTITION BY e.dept_id) as dept_avg_salary,
    s.base_salary - AVG(s.base_salary) OVER(PARTITION BY e.dept_id) as diff_from_avg
FROM employees e
JOIN salaries s ON e.emp_id = s.emp_id AND s.end_date IS NULL
JOIN departments d ON e.dept_id = d.dept_id;

-- Identify top 3 highest paid employees per department using DENSE_RANK()
WITH RankedSalaries AS (
    SELECT 
        e.first_name,
        e.last_name,
        d.dept_name,
        s.base_salary,
        DENSE_RANK() OVER(PARTITION BY e.dept_id ORDER BY s.base_salary DESC) as rank
    FROM employees e
    JOIN salaries s ON e.emp_id = s.emp_id AND s.end_date IS NULL
    JOIN departments d ON e.dept_id = d.dept_id
)
SELECT * FROM RankedSalaries WHERE rank <= 3;

-- Calculate month-over-month payroll change using LAG()
WITH MonthlyTotal AS (
    SELECT 
        year,
        month,
        SUM(gross_pay) as total_payroll
    FROM payroll
    GROUP BY year, month
)
SELECT 
    year,
    month,
    total_payroll,
    LAG(total_payroll) OVER(ORDER BY year, month) as prev_month_payroll,
    total_payroll - LAG(total_payroll) OVER(ORDER BY year, month) as mom_change
FROM MonthlyTotal;
