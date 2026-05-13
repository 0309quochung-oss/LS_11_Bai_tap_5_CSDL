CREATE DATABASE IF NOT EXISTS hospital_management;
USE hospital_management;

DROP TABLE IF EXISTS patients;
DROP TABLE IF EXISTS beds;
DROP TABLE IF EXISTS departments;

CREATE TABLE departments (
    dept_id INT PRIMARY KEY,
    dept_name VARCHAR(100) NOT NULL
);

CREATE TABLE beds (
    bed_id INT PRIMARY KEY,
    dept_id INT NOT NULL,
    is_occupied BOOLEAN DEFAULT FALSE,
    FOREIGN KEY (dept_id) REFERENCES departments(dept_id)
);

CREATE TABLE patients (
    patient_id INT PRIMARY KEY,
    patient_name VARCHAR(100) NOT NULL,
    status VARCHAR(20) NOT NULL,
    bed_id INT,
    FOREIGN KEY (bed_id) REFERENCES beds(bed_id)
);

INSERT INTO departments
VALUES
(1, 'Emergency'),
(2, 'ICU'),
(3, 'Recovery');

INSERT INTO beds
VALUES
(101, 1, TRUE),
(102, 1, FALSE),
(201, 2, FALSE),
(202, 2, TRUE),
(301, 3, TRUE);

INSERT INTO patients
VALUES
(1, 'John', 'Active', 101),
(2, 'Anna', 'Completed', 301),
(3, 'David', 'Active', 202);

DELIMITER $$

CREATE PROCEDURE sp_find_available_bed (
    IN p_dept_id INT,
    OUT p_bed_id INT
)
BEGIN

    SELECT bed_id
    INTO p_bed_id
    FROM beds
    WHERE dept_id = p_dept_id
    AND is_occupied = FALSE
    LIMIT 1;

END $$

DELIMITER ;

DELIMITER $$

CREATE PROCEDURE sp_transfer_patient_bed (
    IN p_patient_id INT,
    IN p_target_dept_id INT,
    OUT p_new_bed_id INT,
    OUT p_message VARCHAR(255)
)
BEGIN

    DECLARE v_old_bed_id INT;
    DECLARE v_patient_status VARCHAR(20);
    DECLARE v_dept_name VARCHAR(100);

    DECLARE v_patient_exists INT;
    DECLARE v_dept_exists INT;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_message = 'Transaction failed';
    END;

    SELECT COUNT(*)
    INTO v_patient_exists
    FROM patients
    WHERE patient_id = p_patient_id;

    IF v_patient_exists = 0 THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Patient does not exist';

    END IF;

    SELECT status, bed_id
    INTO v_patient_status, v_old_bed_id
    FROM patients
    WHERE patient_id = p_patient_id;

    IF v_patient_status = 'Completed' THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT =
        'Transfer denied: patient already discharged';

    END IF;

    SELECT COUNT(*)
    INTO v_dept_exists
    FROM departments
    WHERE dept_id = p_target_dept_id;

    IF v_dept_exists = 0 THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Department does not exist';

    END IF;

    SELECT dept_name
    INTO v_dept_name
    FROM departments
    WHERE dept_id = p_target_dept_id;

    CALL sp_find_available_bed(
        p_target_dept_id,
        p_new_bed_id
    );

    IF p_new_bed_id IS NULL THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT =
        CONCAT(
            'Transfer denied: Department ',
            v_dept_name,
            ' has no available bed'
        );

    END IF;

    START TRANSACTION;

        SELECT bed_id
        FROM beds
        WHERE bed_id = p_new_bed_id
        FOR UPDATE;

        UPDATE beds
        SET is_occupied = FALSE
        WHERE bed_id = v_old_bed_id;

        UPDATE beds
        SET is_occupied = TRUE
        WHERE bed_id = p_new_bed_id;

        UPDATE patients
        SET bed_id = p_new_bed_id
        WHERE patient_id = p_patient_id;

    COMMIT;

    SET p_message = 'Transfer successful';

END $$

DELIMITER ;

CALL sp_transfer_patient_bed(
    1,
    2,
    @new_bed,
    @message
);

SELECT @new_bed, @message;

CALL sp_transfer_patient_bed(
    1,
    3,
    @new_bed,
    @message
);

SELECT @new_bed, @message;

CALL sp_transfer_patient_bed(
    2,
    1,
    @new_bed,
    @message
);

SELECT @new_bed, @message;

CALL sp_transfer_patient_bed(
    1,
    999,
    @new_bed,
    @message
);

SELECT @new_bed, @message;

SELECT * FROM departments;
SELECT * FROM beds;
SELECT * FROM patients;
