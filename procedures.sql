-- VIEWS

-- vw_employee_summary — employee + department + current salary + manager
CREATE OR REPLACE VIEW vw_employee_summary AS
SELECT 
    e.emp_id,
    e.first_name,
    e.last_name,
    e.job_title,
    d.dept_name,
    s.base_salary,
    m.first_name || ' ' || m.last_name AS manager_name
FROM employees e
LEFT JOIN departments d ON e.dept_id = d.dept_id
LEFT JOIN salaries s ON e.emp_id = s.emp_id AND s.end_date IS NULL
LEFT JOIN employees m ON e.manager_id = m.emp_id;

-- vw_monthly_payroll — full payroll breakdown per employee per month
CREATE OR REPLACE VIEW vw_monthly_payroll AS
SELECT 
    p.payroll_id,
    e.emp_id,
    e.first_name || ' ' || e.last_name AS employee_name,
    p.month,
    p.year,
    p.gross_pay,
    p.total_deductions,
    p.net_pay
FROM payroll p
JOIN employees e ON p.emp_id = e.emp_id;

-- vw_leave_dashboard — leave balance + used + pending per employee
CREATE OR REPLACE VIEW vw_leave_dashboard AS
SELECT 
    lb.emp_id,
    e.first_name || ' ' || e.last_name AS employee_name,
    lb.leave_type,
    lb.total_days,
    lb.used_days,
    lb.remaining_days,
    COALESCE(pending.pending_reqs, 0) AS pending_requests
FROM leave_balance lb
JOIN employees e ON lb.emp_id = e.emp_id
LEFT JOIN (
    SELECT emp_id, leave_type, COUNT(*) as pending_reqs 
    FROM leaves 
    WHERE status = 'pending' 
    GROUP BY emp_id, leave_type
) pending ON lb.emp_id = pending.emp_id AND lb.leave_type = pending.leave_type;


-- STORED PROCEDURES

-- generate_payroll(month, year) — auto-calculates and inserts payroll records
CREATE OR REPLACE PROCEDURE generate_payroll(p_month INT, p_year INT)
LANGUAGE plpgsql
AS $$
DECLARE
    emp_rec RECORD;
    v_gross_pay NUMERIC;
    v_deductions NUMERIC;
    v_net_pay NUMERIC;
    v_base_salary NUMERIC;
BEGIN
    FOR emp_rec IN SELECT emp_id FROM employees WHERE status = 'active' LOOP
        -- Get base salary
        SELECT base_salary INTO v_base_salary 
        FROM salaries 
        WHERE emp_id = emp_rec.emp_id AND end_date IS NULL;
        
        IF v_base_salary IS NULL THEN
            CONTINUE; -- Skip if no active salary
        END IF;

        -- Get total allowances
        SELECT COALESCE(SUM(amount), 0) INTO v_gross_pay 
        FROM allowances 
        WHERE emp_id = emp_rec.emp_id AND month = p_month AND year = p_year;
        
        v_gross_pay := v_gross_pay + v_base_salary;

        -- Get total deductions
        SELECT COALESCE(SUM(amount), 0) INTO v_deductions 
        FROM deductions 
        WHERE emp_id = emp_rec.emp_id AND month = p_month AND year = p_year;

        v_net_pay := v_gross_pay - v_deductions;

        -- Insert into payroll table
        INSERT INTO payroll (emp_id, month, year, gross_pay, total_deductions, net_pay)
        VALUES (emp_rec.emp_id, p_month, p_year, v_gross_pay, v_deductions, v_net_pay);
    END LOOP;
END;
$$;

-- apply_leave(emp_id, leave_type, start_date, end_date) — checks balance and inserts
CREATE OR REPLACE PROCEDURE apply_leave(
    p_emp_id INT, 
    p_leave_type VARCHAR, 
    p_start_date DATE, 
    p_end_date DATE
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_days INT;
    v_remaining INT;
BEGIN
    v_days := p_end_date - p_start_date + 1;
    
    SELECT remaining_days INTO v_remaining
    FROM leave_balance
    WHERE emp_id = p_emp_id AND leave_type = p_leave_type;
    
    IF v_remaining IS NULL THEN
        RAISE EXCEPTION 'Leave balance record not found.';
    END IF;

    IF v_remaining >= v_days THEN
        INSERT INTO leaves (emp_id, leave_type, start_date, end_date, status)
        VALUES (p_emp_id, p_leave_type, p_start_date, p_end_date, 'pending');
    ELSE
        RAISE EXCEPTION 'Insufficient leave balance. Requested: %, Remaining: %', v_days, v_remaining;
    END IF;
END;
$$;

-- mark_attendance(emp_id, date, check_in, check_out) — calculates hours and inserts
CREATE OR REPLACE PROCEDURE mark_attendance(
    p_emp_id INT, 
    p_date DATE, 
    p_check_in TIME, 
    p_check_out TIME
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_hours NUMERIC;
    v_status VARCHAR;
BEGIN
    IF p_check_in IS NOT NULL AND p_check_out IS NOT NULL THEN
        v_hours := EXTRACT(EPOCH FROM (p_check_out - p_check_in)) / 3600;
        
        IF v_hours >= 8 THEN
            v_status := 'present';
        ELSIF v_hours >= 4 THEN
            v_status := 'half-day';
        ELSE
            v_status := 'absent';
        END IF;
    ELSE
        v_hours := 0;
        v_status := 'absent';
    END IF;

    INSERT INTO attendance (emp_id, date, check_in, check_out, hours_worked, status)
    VALUES (p_emp_id, p_date, p_check_in, p_check_out, v_hours, v_status)
    ON CONFLICT (emp_id, date) 
    DO UPDATE SET 
        check_in = EXCLUDED.check_in,
        check_out = EXCLUDED.check_out,
        hours_worked = EXCLUDED.hours_worked,
        status = EXCLUDED.status;
END;
$$;

-- TRIGGERS

-- After inserting payroll, auto-update a payroll_audit log table
CREATE OR REPLACE FUNCTION log_payroll_insert()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO payroll_audit (payroll_id, emp_id, action, details)
    VALUES (NEW.payroll_id, NEW.emp_id, 'INSERT', 'Payroll processed for ' || NEW.month || '/' || NEW.year || '. Net Pay: ' || NEW.net_pay);
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_after_payroll_insert
AFTER INSERT ON payroll
FOR EACH ROW
EXECUTE FUNCTION log_payroll_insert();

-- Before deleting an employee, flag them as inactive instead of hard delete
CREATE OR REPLACE FUNCTION soft_delete_employee()
RETURNS TRIGGER AS $$
BEGIN
    UPDATE employees SET status = 'inactive' WHERE emp_id = OLD.emp_id;
    -- Cancel the actual delete operation
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_before_employee_delete
BEFORE DELETE ON employees
FOR EACH ROW
EXECUTE FUNCTION soft_delete_employee();
