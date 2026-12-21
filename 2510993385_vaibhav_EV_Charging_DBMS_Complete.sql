-- ============================================================================
-- EV CHARGING STATION MANAGEMENT SYSTEM
-- Complete MySQL 8.0+ project script
-- Student: Vaibhav Grover | Roll No: 2510993385 | Group: G13
-- Database: ev_charging_db
--
-- Run this script in MySQL Workbench or the MySQL command-line client.
-- It creates the Phase 3 normalized schema, useful indexes and views, then
-- the Phase 4 cursor procedures, stored procedures, functions and triggers.
-- It does not drop an existing database or existing project tables.
-- ============================================================================

CREATE DATABASE IF NOT EXISTS ev_charging_db;
USE ev_charging_db;

-- ---------------------------------------------------------------------------
-- PART 1: NORMALIZED BASE TABLES (14 Phase 3 relations)
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS `User` (
    UserID INT AUTO_INCREMENT PRIMARY KEY,
    FullName VARCHAR(100) NOT NULL,
    Email VARCHAR(150) NOT NULL UNIQUE,
    Phone VARCHAR(20) UNIQUE,
    PasswordHash VARCHAR(255) NOT NULL,
    RegistrationDate DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    AccountStatus VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT chk_user_status CHECK (AccountStatus IN ('ACTIVE','INACTIVE','SUSPENDED'))
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS Operator (
    OperatorID INT AUTO_INCREMENT PRIMARY KEY,
    OperatorName VARCHAR(100) NOT NULL,
    Email VARCHAR(150) NOT NULL UNIQUE,
    Phone VARCHAR(20),
    EmploymentStatus VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT chk_operator_status CHECK (EmploymentStatus IN ('ACTIVE','INACTIVE','ON_LEAVE'))
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS ChargingStation (
    StationID INT AUTO_INCREMENT PRIMARY KEY,
    StationName VARCHAR(120) NOT NULL,
    Address VARCHAR(255) NOT NULL,
    City VARCHAR(80) NOT NULL,
    State VARCHAR(80) NOT NULL,
    PostalCode VARCHAR(12),
    Latitude DECIMAL(9,6),
    Longitude DECIMAL(9,6),
    StationStatus VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT chk_station_status CHECK (StationStatus IN ('ACTIVE','INACTIVE','MAINTENANCE'))
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS Connector (
    ConnectorID INT AUTO_INCREMENT PRIMARY KEY,
    ConnectorName VARCHAR(60) NOT NULL UNIQUE,
    StandardName VARCHAR(100) NOT NULL,
    MaxPowerKW DECIMAL(8,2) NOT NULL,
    CONSTRAINT chk_connector_power CHECK (MaxPowerKW > 0)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS Vehicle (
    VehicleID INT AUTO_INCREMENT PRIMARY KEY,
    UserID INT NOT NULL,
    RegistrationNumber VARCHAR(25) NOT NULL UNIQUE,
    Make VARCHAR(60) NOT NULL,
    Model VARCHAR(60) NOT NULL,
    BatteryCapacity DECIMAL(8,2) NOT NULL,
    VehicleStatus VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT chk_vehicle_battery CHECK (BatteryCapacity > 0),
    CONSTRAINT chk_vehicle_status CHECK (VehicleStatus IN ('ACTIVE','INACTIVE')),
    CONSTRAINT fk_vehicle_user FOREIGN KEY (UserID) REFERENCES `User`(UserID)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS ChargingPoint (
    PointID INT AUTO_INCREMENT PRIMARY KEY,
    StationID INT NOT NULL,
    PointNumber INT NOT NULL,
    ConnectorID INT NOT NULL,
    PowerKW DECIMAL(8,2) NOT NULL,
    PointStatus VARCHAR(20) NOT NULL DEFAULT 'AVAILABLE',
    CONSTRAINT uq_station_point UNIQUE (StationID, PointNumber),
    CONSTRAINT chk_point_power CHECK (PowerKW > 0),
    CONSTRAINT chk_point_status CHECK (PointStatus IN ('AVAILABLE','OCCUPIED','OUT_OF_SERVICE','MAINTENANCE')),
    CONSTRAINT fk_point_station FOREIGN KEY (StationID) REFERENCES ChargingStation(StationID),
    CONSTRAINT fk_point_connector FOREIGN KEY (ConnectorID) REFERENCES Connector(ConnectorID)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS Tariff (
    TariffID INT AUTO_INCREMENT PRIMARY KEY,
    StationID INT NOT NULL,
    TariffName VARCHAR(100) NOT NULL,
    RatePerKWh DECIMAL(8,3) NOT NULL,
    IdleFeePerMinute DECIMAL(8,3) NOT NULL DEFAULT 0,
    ValidFrom DATETIME NOT NULL,
    ValidTo DATETIME NULL,
    CONSTRAINT chk_tariff_rate CHECK (RatePerKWh >= 0 AND IdleFeePerMinute >= 0),
    CONSTRAINT chk_tariff_dates CHECK (ValidTo IS NULL OR ValidTo > ValidFrom),
    CONSTRAINT fk_tariff_station FOREIGN KEY (StationID) REFERENCES ChargingStation(StationID)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS Reservation (
    ReservationID INT AUTO_INCREMENT PRIMARY KEY,
    UserID INT NOT NULL,
    VehicleID INT NOT NULL,
    PointID INT NOT NULL,
    ReservationStart DATETIME NOT NULL,
    ReservationEnd DATETIME NOT NULL,
    ReservationStatus VARCHAR(20) NOT NULL DEFAULT 'BOOKED',
    CreatedAt DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_reservation_time CHECK (ReservationEnd > ReservationStart),
    CONSTRAINT chk_reservation_status CHECK (ReservationStatus IN ('BOOKED','CANCELLED','COMPLETED','EXPIRED')),
    CONSTRAINT fk_reservation_user FOREIGN KEY (UserID) REFERENCES `User`(UserID),
    CONSTRAINT fk_reservation_vehicle FOREIGN KEY (VehicleID) REFERENCES Vehicle(VehicleID),
    CONSTRAINT fk_reservation_point FOREIGN KEY (PointID) REFERENCES ChargingPoint(PointID)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS ChargingSession (
    SessionID INT AUTO_INCREMENT PRIMARY KEY,
    UserID INT NOT NULL,
    VehicleID INT NOT NULL,
    PointID INT NOT NULL,
    TariffID INT NOT NULL,
    StartTime DATETIME NOT NULL,
    EndTime DATETIME NULL,
    EnergyConsumedKWh DECIMAL(10,3) NOT NULL DEFAULT 0,
    SessionStatus VARCHAR(20) NOT NULL DEFAULT 'IN_PROGRESS',
    CONSTRAINT chk_session_energy CHECK (EnergyConsumedKWh >= 0),
    CONSTRAINT chk_session_time CHECK (EndTime IS NULL OR EndTime >= StartTime),
    CONSTRAINT chk_session_status CHECK (SessionStatus IN ('IN_PROGRESS','COMPLETED','CANCELLED')),
    CONSTRAINT fk_session_user FOREIGN KEY (UserID) REFERENCES `User`(UserID),
    CONSTRAINT fk_session_vehicle FOREIGN KEY (VehicleID) REFERENCES Vehicle(VehicleID),
    CONSTRAINT fk_session_point FOREIGN KEY (PointID) REFERENCES ChargingPoint(PointID),
    CONSTRAINT fk_session_tariff FOREIGN KEY (TariffID) REFERENCES Tariff(TariffID)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS Payment (
    PaymentID INT AUTO_INCREMENT PRIMARY KEY,
    SessionID INT NOT NULL,
    Amount DECIMAL(10,2) NOT NULL,
    PaymentDate DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PaymentMethod VARCHAR(20) NOT NULL,
    TransactionReference VARCHAR(100) NOT NULL UNIQUE,
    PaymentStatus VARCHAR(20) NOT NULL DEFAULT 'PENDING',
    CONSTRAINT uq_payment_session UNIQUE (SessionID),
    CONSTRAINT chk_payment_amount CHECK (Amount >= 0),
    CONSTRAINT chk_payment_method CHECK (PaymentMethod IN ('UPI','CARD','CASH','NETBANKING')),
    CONSTRAINT chk_payment_status CHECK (PaymentStatus IN ('PENDING','SUCCESS','FAILED')),
    CONSTRAINT fk_payment_session FOREIGN KEY (SessionID) REFERENCES ChargingSession(SessionID)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS Invoice (
    InvoiceID INT AUTO_INCREMENT PRIMARY KEY,
    SessionID INT NOT NULL UNIQUE,
    PaymentID INT NOT NULL,
    InvoiceDate DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Subtotal DECIMAL(10,2) NOT NULL,
    TaxAmount DECIMAL(10,2) NOT NULL DEFAULT 0,
    TotalAmount DECIMAL(10,2) NOT NULL,
    CONSTRAINT chk_invoice_amounts CHECK (Subtotal >= 0 AND TaxAmount >= 0 AND TotalAmount >= 0),
    CONSTRAINT fk_invoice_session FOREIGN KEY (SessionID) REFERENCES ChargingSession(SessionID),
    CONSTRAINT fk_invoice_payment FOREIGN KEY (PaymentID) REFERENCES Payment(PaymentID)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS MaintenanceRecord (
    MaintenanceID INT AUTO_INCREMENT PRIMARY KEY,
    PointID INT NOT NULL,
    OperatorID INT NOT NULL,
    ReportedAt DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    MaintenanceDate DATETIME NOT NULL,
    IssueDescription TEXT NOT NULL,
    WorkPerformed TEXT,
    MaintenanceStatus VARCHAR(20) NOT NULL DEFAULT 'OPEN',
    Cost DECIMAL(10,2) NOT NULL DEFAULT 0,
    CONSTRAINT chk_maintenance_cost CHECK (Cost >= 0),
    CONSTRAINT chk_maintenance_status CHECK (MaintenanceStatus IN ('OPEN','IN_PROGRESS','COMPLETED','CANCELLED')),
    CONSTRAINT fk_maintenance_point FOREIGN KEY (PointID) REFERENCES ChargingPoint(PointID),
    CONSTRAINT fk_maintenance_operator FOREIGN KEY (OperatorID) REFERENCES Operator(OperatorID)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS StationReview (
    ReviewID INT AUTO_INCREMENT PRIMARY KEY,
    UserID INT NOT NULL,
    StationID INT NOT NULL,
    Rating TINYINT NOT NULL,
    ReviewComment VARCHAR(1000),
    ReviewDate DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_user_station_review UNIQUE (UserID, StationID),
    CONSTRAINT chk_review_rating CHECK (Rating BETWEEN 1 AND 5),
    CONSTRAINT fk_review_user FOREIGN KEY (UserID) REFERENCES `User`(UserID),
    CONSTRAINT fk_review_station FOREIGN KEY (StationID) REFERENCES ChargingStation(StationID)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS Station_Connector (
    StationID INT NOT NULL,
    ConnectorID INT NOT NULL,
    PRIMARY KEY (StationID, ConnectorID),
    CONSTRAINT fk_station_connector_station FOREIGN KEY (StationID) REFERENCES ChargingStation(StationID),
    CONSTRAINT fk_station_connector_connector FOREIGN KEY (ConnectorID) REFERENCES Connector(ConnectorID)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------------
-- PART 2: SUPPORT TABLES REQUIRED BY THE PHASE 4 CURSORS
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS Expired_Reservation_Report (
    ReportID INT AUTO_INCREMENT PRIMARY KEY,
    ReservationID INT NOT NULL,
    UserID INT NOT NULL,
    VehicleID INT NOT NULL,
    StationName VARCHAR(120) NOT NULL,
    ReservationEnd DATETIME NOT NULL,
    HoursOverdue INT NOT NULL,
    GeneratedAt DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS Station_Usage_Summary (
    StationID INT PRIMARY KEY,
    StationName VARCHAR(120) NOT NULL,
    TotalSessions INT NOT NULL,
    TotalEnergyKWh DECIMAL(12,3) NOT NULL,
    TotalRevenue DECIMAL(12,2) NOT NULL,
    GeneratedAt DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------------
-- PART 3: INDEXING
-- ---------------------------------------------------------------------------
CREATE INDEX idx_vehicle_user ON Vehicle(UserID);
CREATE INDEX idx_point_station ON ChargingPoint(StationID);
CREATE INDEX idx_reservation_status_end ON Reservation(ReservationStatus, ReservationEnd);
CREATE INDEX idx_session_point_start ON ChargingSession(PointID, StartTime);
CREATE INDEX idx_session_tariff ON ChargingSession(TariffID);
CREATE INDEX idx_tariff_station_validity ON Tariff(StationID, ValidFrom, ValidTo);
CREATE INDEX idx_payment_status_date ON Payment(PaymentStatus, PaymentDate);
CREATE INDEX idx_review_station ON StationReview(StationID);

-- ---------------------------------------------------------------------------
-- PART 4: VIEWS
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_station_charging_points AS
SELECT s.StationID, s.StationName, s.City, cp.PointID, cp.PointNumber,
       c.ConnectorName, cp.PowerKW, cp.PointStatus
FROM ChargingStation s
JOIN ChargingPoint cp ON cp.StationID = s.StationID
JOIN Connector c ON c.ConnectorID = cp.ConnectorID;

CREATE OR REPLACE VIEW vw_user_vehicle_details AS
SELECT u.UserID, u.FullName, u.Email, v.VehicleID,
       v.RegistrationNumber, v.Make, v.Model, v.BatteryCapacity
FROM `User` u
JOIN Vehicle v ON v.UserID = u.UserID;

CREATE OR REPLACE VIEW vw_session_payment_summary AS
SELECT cs.SessionID, u.FullName, v.RegistrationNumber,
       s.StationName, cs.StartTime, cs.EndTime,
       cs.EnergyConsumedKWh, t.RatePerKWh,
       p.Amount, p.PaymentStatus
FROM ChargingSession cs
JOIN `User` u ON u.UserID = cs.UserID
JOIN Vehicle v ON v.VehicleID = cs.VehicleID
JOIN ChargingPoint cp ON cp.PointID = cs.PointID
JOIN ChargingStation s ON s.StationID = cp.StationID
JOIN Tariff t ON t.TariffID = cs.TariffID
LEFT JOIN Payment p ON p.SessionID = cs.SessionID;

-- ---------------------------------------------------------------------------
-- PART 5: PHASE 4 CURSORS, PROCEDURES, FUNCTIONS AND TRIGGERS
-- The following definitions are copied from the Phase 4 report.
-- ---------------------------------------------------------------------------
USE ev_charging_db;

-- Definition: fn_calculate_charging_cost
DROP FUNCTION IF EXISTS fn_calculate_charging_cost;
DELIMITER $$

CREATE FUNCTION fn_calculate_charging_cost(
    p_energy_kwh DECIMAL(9,3),
    p_tariff_id INT
)
RETURNS DECIMAL(10,2)
READS SQL DATA
BEGIN
    DECLARE v_rate DECIMAL(8,3);
    DECLARE v_found INT DEFAULT 1;

     DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_found = 0;

     IF p_energy_kwh IS NULL OR p_energy_kwh < 0 THEN
         SIGNAL SQLSTATE '45000'
             SET MESSAGE_TEXT = 'Energy cannot be NULL or negative';
     END IF;

     SELECT RatePerKWh INTO v_rate
     FROM Tariff
     WHERE TariffID = p_tariff_id
       AND ValidFrom <= NOW()
       AND (ValidTo IS NULL OR ValidTo >= NOW());

     IF v_found = 0 THEN
         SIGNAL SQLSTATE '45000'
             SET MESSAGE_TEXT = 'No active tariff found';
     END IF;

    RETURN ROUND(p_energy_kwh * v_rate, 2);
END$$
DELIMITER ;

-- Definition: sp_flag_expired_reservations
DROP PROCEDURE IF EXISTS sp_flag_expired_reservations;
DELIMITER $$

CREATE PROCEDURE sp_flag_expired_reservations(
    OUT p_count INT,
    OUT p_message VARCHAR(200)
)
BEGIN
    DECLARE v_done INT DEFAULT 0;
    DECLARE v_reservation_id INT;
    DECLARE v_user_id INT;
    DECLARE v_vehicle_id INT;
    DECLARE v_station_name VARCHAR(120);
    DECLARE v_end DATETIME;
    DECLARE v_hours INT;
    DECLARE v_error VARCHAR(200);

    DECLARE cur_expired CURSOR FOR
        SELECT r.ReservationID, r.UserID, r.VehicleID,
               s.StationName, r.ReservationEnd
        FROM Reservation r
        JOIN ChargingPoint cp ON cp.PointID = r.PointID
        JOIN ChargingStation s ON s.StationID = cp.StationID
        WHERE r.ReservationStatus = 'BOOKED'
          AND r.ReservationEnd < NOW()
        ORDER BY r.ReservationEnd;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
         GET DIAGNOSTICS CONDITION 1 v_error = MESSAGE_TEXT;
         ROLLBACK;
         SET p_count = -1;
         SET p_message = CONCAT('FAILED - ', v_error);
    END;

    SET p_count = 0;
    START TRANSACTION;
    OPEN cur_expired;

    reservation_loop: LOOP
        FETCH cur_expired INTO v_reservation_id, v_user_id,
            v_vehicle_id, v_station_name, v_end;

        IF v_done = 1 THEN
            LEAVE reservation_loop;
        END IF;

        SET v_hours = TIMESTAMPDIFF(HOUR, v_end, NOW());

        INSERT INTO Expired_Reservation_Report
            (ReservationID, UserID, VehicleID, StationName,
             ReservationEnd, HoursOverdue)
        VALUES
            (v_reservation_id, v_user_id, v_vehicle_id,
             v_station_name, v_end, v_hours);

        UPDATE Reservation
        SET ReservationStatus = 'EXPIRED'
        WHERE ReservationID = v_reservation_id;

        SET p_count = p_count + 1;
    END LOOP;

    CLOSE cur_expired;
    COMMIT;
    SET p_message = CONCAT('SUCCESS - ', p_count,
                           ' reservation(s) marked expired');
END$$
DELIMITER ;

-- Definition: sp_generate_station_usage_summary
DROP PROCEDURE IF EXISTS sp_generate_station_usage_summary;
DELIMITER $$

CREATE PROCEDURE sp_generate_station_usage_summary(
    OUT p_processed INT,
    OUT p_message VARCHAR(200)
)
BEGIN
    DECLARE v_done INT DEFAULT 0;
    DECLARE v_station_id INT;
    DECLARE v_station_name VARCHAR(120);
    DECLARE v_sessions INT DEFAULT 0;
    DECLARE v_energy DECIMAL(12,3) DEFAULT 0;
    DECLARE v_revenue DECIMAL(12,2) DEFAULT 0;
    DECLARE v_error VARCHAR(200);

    DECLARE cur_station CURSOR FOR
        SELECT StationID, StationName
        FROM ChargingStation
        ORDER BY StationID;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_error = MESSAGE_TEXT;
        ROLLBACK;
        SET p_processed = -1;
        SET p_message = CONCAT('FAILED - ', v_error);
    END;

    SET p_processed = 0;
    START TRANSACTION;
    OPEN cur_station;

    station_loop: LOOP
        FETCH cur_station INTO v_station_id, v_station_name;
        IF v_done = 1 THEN
            LEAVE station_loop;
        END IF;

        SELECT COUNT(*), COALESCE(SUM(cs.EnergyConsumedKWh), 0)
        INTO v_sessions, v_energy
        FROM ChargingSession cs
        JOIN ChargingPoint cp ON cp.PointID = cs.PointID
        WHERE cp.StationID = v_station_id;

        SELECT COALESCE(SUM(p.Amount), 0)
        INTO v_revenue
        FROM Payment p
        JOIN ChargingSession cs ON cs.SessionID = p.SessionID
        JOIN ChargingPoint cp ON cp.PointID = cs.PointID
        WHERE cp.StationID = v_station_id
          AND p.PaymentStatus = 'SUCCESS';

        INSERT INTO Station_Usage_Summary
            (StationID, StationName, TotalSessions,
             TotalEnergyKWh, TotalRevenue)
        VALUES
            (v_station_id, v_station_name, v_sessions,
             v_energy, v_revenue)
        ON DUPLICATE KEY UPDATE
            StationName = VALUES(StationName),
            TotalSessions = VALUES(TotalSessions),
            TotalEnergyKWh = VALUES(TotalEnergyKWh),
            TotalRevenue = VALUES(TotalRevenue),
            GeneratedAt = CURRENT_TIMESTAMP;

        SET p_processed = p_processed + 1;
    END LOOP;

    CLOSE cur_station;
    COMMIT;
    SET p_message = CONCAT('SUCCESS - summary generated for ',
                           p_processed, ' station(s)');
END$$
DELIMITER ;

-- Definition: sp_complete_charging_session
DROP PROCEDURE IF EXISTS sp_complete_charging_session;
DELIMITER $$

CREATE PROCEDURE sp_complete_charging_session(
    IN p_session_id INT,
    IN p_energy_kwh DECIMAL(9,3),
    IN p_payment_method VARCHAR(20),
    IN p_transaction_ref VARCHAR(100),
    OUT p_amount DECIMAL(10,2),
    OUT p_message VARCHAR(200)
)
BEGIN
    DECLARE v_count INT DEFAULT 0;
    DECLARE v_tariff_id INT;
    DECLARE v_start DATETIME;
    DECLARE v_error VARCHAR(200);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
         GET DIAGNOSTICS CONDITION 1 v_error = MESSAGE_TEXT;
         ROLLBACK;
         SET p_amount = NULL;
         SET p_message = CONCAT('FAILED - ', v_error);
    END;

    IF p_energy_kwh IS NULL OR p_energy_kwh <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Energy must be greater than zero';
    END IF;

    IF p_payment_method NOT IN ('UPI','CARD','CASH','NETBANKING') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Invalid payment method';
    END IF;

    SELECT COUNT(*) INTO v_count
    FROM ChargingSession
    WHERE SessionID = p_session_id;

    IF v_count = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Charging session does not exist';
    END IF;

    SELECT TariffID, StartTime INTO v_tariff_id, v_start
    FROM ChargingSession
    WHERE SessionID = p_session_id
    FOR UPDATE;

    SELECT COUNT(*) INTO v_count
    FROM Payment WHERE SessionID = p_session_id;

    IF v_count > 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Payment already exists for this session';
    END IF;

    SET p_amount = fn_calculate_charging_cost(p_energy_kwh, v_tariff_id);

    START TRANSACTION;

    UPDATE ChargingSession
    SET EnergyConsumedKWh = p_energy_kwh,
        EndTime = NOW(),
        SessionStatus = 'COMPLETED'
    WHERE SessionID = p_session_id;

    INSERT INTO Payment
        (SessionID, Amount, PaymentDate, PaymentMethod,
         TransactionReference, PaymentStatus)
    VALUES
        (p_session_id, p_amount, NOW(), p_payment_method,
         p_transaction_ref, 'SUCCESS');

    COMMIT;
    SET p_message = CONCAT('SUCCESS - session completed; amount = ',
                           p_amount);
END$$





DELIMITER ;

-- Definition: sp_generate_invoice
DROP PROCEDURE IF EXISTS sp_generate_invoice;
DELIMITER $$

CREATE PROCEDURE sp_generate_invoice(
    IN p_session_id INT,
    IN p_tax_rate DECIMAL(5,2),
    OUT p_invoice_id INT,
    OUT p_total DECIMAL(10,2),
    OUT p_message VARCHAR(200)
)
BEGIN
    DECLARE v_payment_id INT DEFAULT 0;
    DECLARE v_amount DECIMAL(10,2) DEFAULT 0;
    DECLARE v_status VARCHAR(20);
    DECLARE v_count INT DEFAULT 0;
    DECLARE v_tax DECIMAL(10,2);
    DECLARE v_error VARCHAR(200);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
         GET DIAGNOSTICS CONDITION 1 v_error = MESSAGE_TEXT;
         ROLLBACK;
         SET p_invoice_id = NULL;
         SET p_total = NULL;
         SET p_message = CONCAT('FAILED - ', v_error);
    END;

    IF p_tax_rate IS NULL OR p_tax_rate < 0 OR p_tax_rate > 100 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Tax rate must be between 0 and 100';
    END IF;

    SELECT COUNT(*) INTO v_count
    FROM Payment WHERE SessionID = p_session_id;

    IF v_count = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Payment not found for session';
    END IF;

    SELECT PaymentID, Amount, PaymentStatus
    INTO v_payment_id, v_amount, v_status
    FROM Payment
    WHERE SessionID = p_session_id
    ORDER BY PaymentID DESC
    LIMIT 1;

    IF v_status <> 'SUCCESS' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Invoice requires a successful payment';
    END IF;

    SELECT COUNT(*) INTO v_count
    FROM Invoice WHERE SessionID = p_session_id;

    IF v_count > 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Invoice already exists for session';
    END IF;

    SET v_tax = ROUND(v_amount * p_tax_rate / 100, 2);
    SET p_total = v_amount + v_tax;

    START TRANSACTION;

    INSERT INTO Invoice
        (SessionID, PaymentID, InvoiceDate, Subtotal, TaxAmount, TotalAmount)
    VALUES
        (p_session_id, v_payment_id, NOW(), v_amount, v_tax, p_total);

    SET p_invoice_id = LAST_INSERT_ID();
    COMMIT;

    SET p_message = CONCAT('SUCCESS - invoice ', p_invoice_id,
                           ' generated');
END$$
DELIMITER ;

-- Definition: fn_station_average_rating
DROP FUNCTION IF EXISTS fn_station_average_rating;
DELIMITER $$

CREATE FUNCTION fn_station_average_rating(p_station_id INT)
RETURNS DECIMAL(4,2)
READS SQL DATA
BEGIN
    DECLARE v_exists INT DEFAULT 0;
    DECLARE v_avg DECIMAL(4,2);

     IF p_station_id IS NULL THEN
         SIGNAL SQLSTATE '45000'
             SET MESSAGE_TEXT = 'StationID cannot be NULL';
     END IF;

     SELECT COUNT(*) INTO v_exists
     FROM ChargingStation
     WHERE StationID = p_station_id;

     IF v_exists = 0 THEN
         SIGNAL SQLSTATE '45000'
             SET MESSAGE_TEXT = 'Charging station does not exist';
     END IF;

     SELECT AVG(Rating) INTO v_avg
     FROM StationReview
     WHERE StationID = p_station_id;

    RETURN COALESCE(v_avg, 0.00);
END$$
DELIMITER ;

-- Definition: trg_validate_charging_session_before_insert
DROP TRIGGER IF EXISTS trg_validate_charging_session_before_insert;
DELIMITER $$

CREATE TRIGGER trg_validate_charging_session_before_insert
BEFORE INSERT ON ChargingSession
FOR EACH ROW
BEGIN
    IF NEW.EnergyConsumedKWh IS NULL
       OR NEW.EnergyConsumedKWh < 0 THEN
        SIGNAL SQLSTATE '45000'
             SET MESSAGE_TEXT = 'EnergyConsumedKWh cannot be NULL or negative';
    END IF;

     IF NEW.EndTime IS NOT NULL
        AND NEW.EndTime < NEW.StartTime THEN
         SIGNAL SQLSTATE '45000'
             SET MESSAGE_TEXT = 'EndTime cannot be earlier than StartTime';
     END IF;

     IF NEW.StartTime IS NULL THEN
         SIGNAL SQLSTATE '45000'
             SET MESSAGE_TEXT = 'StartTime is required';
     END IF;

    IF NEW.SessionStatus NOT IN
       ('IN_PROGRESS', 'COMPLETED', 'CANCELLED') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Invalid charging session status';
    END IF;
END$$
DELIMITER ;

-- Definition: trg_validate_payment_before_insert
DROP TRIGGER IF EXISTS trg_validate_payment_before_insert;
DELIMITER $$

CREATE TRIGGER trg_validate_payment_before_insert
BEFORE INSERT ON Payment
FOR EACH ROW
BEGIN
    IF NEW.Amount IS NULL OR NEW.Amount <= 0 THEN
        SIGNAL SQLSTATE '45000'
             SET MESSAGE_TEXT = 'Payment amount must be greater than zero';
    END IF;

     SET NEW.PaymentMethod = UPPER(TRIM(NEW.PaymentMethod));
     IF NEW.PaymentMethod NOT IN
        ('UPI', 'CARD', 'CASH', 'NETBANKING') THEN
         SIGNAL SQLSTATE '45000'
             SET MESSAGE_TEXT = 'Invalid payment method';
     END IF;

     SET NEW.PaymentStatus = UPPER(TRIM(NEW.PaymentStatus));
     IF NEW.PaymentStatus NOT IN ('PENDING', 'SUCCESS', 'FAILED') THEN
         SIGNAL SQLSTATE '45000'
             SET MESSAGE_TEXT = 'Invalid payment status';
     END IF;

    IF NEW.PaymentDate IS NULL THEN
        SET NEW.PaymentDate = NOW();
    END IF;
END$$
DELIMITER ;

-- ---------------------------------------------------------------------------
-- PART 6: EXAMPLE JOIN / SUBQUERY QUERIES (run when sample rows exist)
-- ---------------------------------------------------------------------------
-- 1. List users with their vehicles.
SELECT u.FullName, v.RegistrationNumber, v.Make, v.Model
FROM `User` u JOIN Vehicle v ON v.UserID = u.UserID;

-- 2. Find stations whose average rating is above 4.
SELECT StationID, StationName
FROM ChargingStation
WHERE StationID IN (
    SELECT StationID FROM StationReview
    GROUP BY StationID HAVING AVG(Rating) > 4
);

-- 3. Show successful payment revenue by station.
SELECT s.StationID, s.StationName, SUM(p.Amount) AS TotalRevenue
FROM ChargingStation s
JOIN ChargingPoint cp ON cp.StationID = s.StationID
JOIN ChargingSession cs ON cs.PointID = cp.PointID
JOIN Payment p ON p.SessionID = cs.SessionID
WHERE p.PaymentStatus = 'SUCCESS'
GROUP BY s.StationID, s.StationName;

-- ---------------------------------------------------------------------------
-- PART 7: EXAMPLE CALLS (uncomment and use valid existing IDs)
-- ---------------------------------------------------------------------------
-- CALL sp_flag_expired_reservations(@expired_count, @message);
-- SELECT @expired_count, @message;
-- CALL sp_generate_station_usage_summary(@processed, @message);
-- SELECT @processed, @message;
-- CALL sp_complete_charging_session(1, 24.500, 'UPI', 'TXN-EV-1001', @amount, @message);
-- SELECT @amount, @message;
-- CALL sp_generate_invoice(1, 5.00, @invoice_id, @total, @message);
-- SELECT @invoice_id, @total, @message;
-- SELECT fn_station_average_rating(1);

-- END OF PROJECT SQL SCRIPT
