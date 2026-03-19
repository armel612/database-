-- =====================================================
-- Ticket & Inventory Management System - Database Schema
-- MySQL 8.0+ Compatible
-- =====================================================

-- Create Database
CREATE DATABASE IF NOT EXISTS ticket_inventory_db 
CHARACTER SET utf8mb4 
COLLATE utf8mb4_unicode_ci;

USE ticket_inventory_db;

-- =====================================================
-- 1. USERS & AUTHENTICATION
-- =====================================================

CREATE TABLE users (
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    email VARCHAR(255) NOT NULL UNIQUE,
    password VARCHAR(255) NOT NULL,
    role ENUM('requester', 'agent', 'manager', 'admin') DEFAULT 'requester',
    
    -- Security Fields
    is_verified TINYINT(1) DEFAULT 0,
    is_active TINYINT(1) DEFAULT 1,
    failed_login_attempts INT DEFAULT 0,
    locked_until DATETIME NULL,
    
    -- Password Reset
    reset_password_token VARCHAR(255) NULL,
    reset_password_expire DATETIME NULL,
    
    -- Metadata
    last_login_at DATETIME NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    
    INDEX idx_email (email),
    INDEX idx_role (role),
    INDEX idx_active (is_active)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Token Blacklist (for logout)
CREATE TABLE token_blacklist (
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    token_hash VARCHAR(255) NOT NULL UNIQUE,
    expires_at DATETIME NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    INDEX idx_expires (expires_at),
    INDEX idx_hash (token_hash)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Login Audit Log
CREATE TABLE login_logs (
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id INT UNSIGNED NULL,
    email VARCHAR(255) NOT NULL,
    ip_address VARCHAR(45) NOT NULL,
    user_agent TEXT,
    success TINYINT(1) NOT NULL,
    failure_reason VARCHAR(100) NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE SET NULL,
    INDEX idx_user (user_id),
    INDEX idx_ip (ip_address),
    INDEX idx_created (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- =====================================================
-- 2. TICKETING MODULE
-- =====================================================

CREATE TABLE tickets (
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    ticket_number VARCHAR(50) NOT NULL UNIQUE,
    
    -- Ticket Details
    title VARCHAR(255) NOT NULL,
    description TEXT NOT NULL,
    priority ENUM('low', 'medium', 'high', 'critical') DEFAULT 'medium',
    status ENUM('open', 'in_progress', 'pending', 'resolved', 'closed') DEFAULT 'open',
    category VARCHAR(100) NULL,
    
    -- Relationships
    requester_id INT UNSIGNED NOT NULL,
    assigned_to INT UNSIGNED NULL,
    
    -- Inventory Link (if ticket is for an item request)
    requested_item_id INT UNSIGNED NULL,
    requested_quantity INT DEFAULT 1,
    
    -- Timestamps
    due_date DATETIME NULL,
    resolved_at DATETIME NULL,
    closed_at DATETIME NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    
    FOREIGN KEY (requester_id) REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (assigned_to) REFERENCES users(id) ON DELETE SET NULL,
    
    INDEX idx_status (status),
    INDEX idx_priority (priority),
    INDEX idx_requester (requester_id),
    INDEX idx_assigned (assigned_to),
    INDEX idx_ticket_number (ticket_number)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Ticket Comments/Updates
CREATE TABLE ticket_comments (
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    ticket_id INT UNSIGNED NOT NULL,
    user_id INT UNSIGNED NOT NULL,
    comment TEXT NOT NULL,
    is_internal TINYINT(1) DEFAULT 0,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    FOREIGN KEY (ticket_id) REFERENCES tickets(id) ON DELETE CASCADE,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    
    INDEX idx_ticket (ticket_id),
    INDEX idx_user (user_id),
    INDEX idx_created (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Ticket Attachments
CREATE TABLE ticket_attachments (
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    ticket_id INT UNSIGNED NOT NULL,
    file_name VARCHAR(255) NOT NULL,
    file_path VARCHAR(500) NOT NULL,
    file_size INT UNSIGNED NOT NULL,
    mime_type VARCHAR(100) NOT NULL,
    uploaded_by INT UNSIGNED NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    FOREIGN KEY (ticket_id) REFERENCES tickets(id) ON DELETE CASCADE,
    FOREIGN KEY (uploaded_by) REFERENCES users(id) ON DELETE CASCADE,
    
    INDEX idx_ticket (ticket_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Ticket History/Audit Trail
CREATE TABLE ticket_history (
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    ticket_id INT UNSIGNED NOT NULL,
    user_id INT UNSIGNED NULL,
    action VARCHAR(50) NOT NULL,
    field_changed VARCHAR(100) NULL,
    old_value TEXT NULL,
    new_value TEXT NULL,
    notes TEXT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    FOREIGN KEY (ticket_id) REFERENCES tickets(id) ON DELETE CASCADE,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE SET NULL,
    
    INDEX idx_ticket (ticket_id),
    INDEX idx_action (action),
    INDEX idx_created (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- =====================================================
-- 3. INVENTORY MODULE
-- =====================================================

CREATE TABLE inventory_items (
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    item_code VARCHAR(100) NOT NULL UNIQUE,
    name VARCHAR(255) NOT NULL,
    description TEXT NULL,
    category VARCHAR(100) NOT NULL,
    
    -- Stock Management
    current_stock INT UNSIGNED DEFAULT 0,
    min_stock_level INT UNSIGNED DEFAULT 10,
    max_stock_level INT UNSIGNED DEFAULT 1000,
    unit VARCHAR(50) DEFAULT 'piece',
    location VARCHAR(100) NULL,
    
    -- Pricing (optional)
    unit_cost DECIMAL(10, 2) NULL,
    supplier VARCHAR(255) NULL,
    
    -- Status
    is_active TINYINT(1) DEFAULT 1,
    is_discontinued TINYINT(1) DEFAULT 0,
    
    -- Metadata
    created_by INT UNSIGNED NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    
    FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE RESTRICT,
    
    INDEX idx_item_code (item_code),
    INDEX idx_category (category),
    INDEX idx_stock (current_stock, min_stock_level),
    INDEX idx_active (is_active)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Stock Movement Log
CREATE TABLE stock_movements (
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    item_id INT UNSIGNED NOT NULL,
    
    -- Movement Details
    movement_type ENUM('in', 'out', 'adjustment', 'return') NOT NULL,
    quantity INT NOT NULL,
    reference_type VARCHAR(50) NULL,
    reference_id INT UNSIGNED NULL,
    
    -- Context
    reason VARCHAR(255) NULL,
    performed_by INT UNSIGNED NOT NULL,
    performed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    -- Stock Snapshot
    stock_before INT UNSIGNED NOT NULL,
    stock_after INT UNSIGNED NOT NULL,
    
    FOREIGN KEY (item_id) REFERENCES inventory_items(id) ON DELETE CASCADE,
    FOREIGN KEY (performed_by) REFERENCES users(id) ON DELETE CASCADE,
    
    INDEX idx_item (item_id),
    INDEX idx_type (movement_type),
    INDEX idx_performed (performed_at),
    INDEX idx_reference (reference_type, reference_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Low Stock Alerts
CREATE TABLE low_stock_alerts (
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    item_id INT UNSIGNED NOT NULL,
    threshold INT UNSIGNED NOT NULL,
    current_stock INT UNSIGNED NOT NULL,
    status ENUM('pending', 'acknowledged', 'resolved') DEFAULT 'pending',
    acknowledged_by INT UNSIGNED NULL,
    acknowledged_at DATETIME NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    FOREIGN KEY (item_id) REFERENCES inventory_items(id) ON DELETE CASCADE,
    FOREIGN KEY (acknowledged_by) REFERENCES users(id) ON DELETE SET NULL,
    
    INDEX idx_item (item_id),
    INDEX idx_status (status),
    INDEX idx_created (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Inventory Audit Log
CREATE TABLE inventory_logs (
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    item_id INT UNSIGNED NOT NULL,
    action VARCHAR(50) NOT NULL,
    field_changed VARCHAR(100) NULL,
    old_value TEXT NULL,
    new_value TEXT NULL,
    performed_by INT UNSIGNED NOT NULL,
    performed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    FOREIGN KEY (item_id) REFERENCES inventory_items(id) ON DELETE CASCADE,
    FOREIGN KEY (performed_by) REFERENCES users(id) ON DELETE CASCADE,
    
    INDEX idx_item (item_id),
    INDEX idx_action (action),
    INDEX idx_performed (performed_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- =====================================================
-- 4. ADMINISTRATION & SYSTEM
-- =====================================================

CREATE TABLE system_settings (
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    setting_key VARCHAR(100) NOT NULL UNIQUE,
    setting_value TEXT NOT NULL,
    data_type ENUM('string', 'number', 'boolean', 'json') DEFAULT 'string',
    description VARCHAR(255) NULL,
    updated_by INT UNSIGNED NULL,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    
    FOREIGN KEY (updated_by) REFERENCES users(id) ON DELETE SET NULL,
    
    INDEX idx_key (setting_key)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE user_roles_permissions (
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    role ENUM('requester', 'agent', 'manager', 'admin') NOT NULL,
    permission VARCHAR(100) NOT NULL,
    description VARCHAR(255) NULL,
    
    UNIQUE KEY uniq_role_permission (role, permission),
    INDEX idx_role (role)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- =====================================================
-- 5. NOTIFICATIONS
-- =====================================================

CREATE TABLE notifications (
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id INT UNSIGNED NOT NULL,
    
    -- Content
    title VARCHAR(255) NOT NULL,
    message TEXT NOT NULL,
    type ENUM('info', 'warning', 'success', 'error') DEFAULT 'info',
    
    -- Linking
    related_type VARCHAR(50) NULL,
    related_id INT UNSIGNED NULL,
    
    -- Status
    is_read TINYINT(1) DEFAULT 0,
    read_at DATETIME NULL,
    
    -- Delivery
    sent_via ENUM('email', 'in_app', 'both') DEFAULT 'in_app',
    sent_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    
    INDEX idx_user (user_id),
    INDEX idx_read (is_read),
    INDEX idx_created (sent_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- =====================================================
-- 6. DEFAULT DATA (Seed)
-- =====================================================

-- Insert default roles/permissions
INSERT INTO user_roles_permissions (role, permission, description) VALUES
('requester', 'ticket:create', 'Create new tickets'),
('requester', 'ticket:view:own', 'View own tickets'),
('requester', 'inventory:view', 'View inventory items'),
('requester', 'inventory:request', 'Request inventory items'),

('agent', 'ticket:create', 'Create new tickets'),
('agent', 'ticket:view:all', 'View all tickets'),
('agent', 'ticket:update', 'Update ticket status/comments'),
('agent', 'ticket:assign', 'Assign tickets to others'),
('agent', 'inventory:view', 'View inventory items'),

('manager', 'ticket:create', 'Create new tickets'),
('manager', 'ticket:view:all', 'View all tickets'),
('manager', 'ticket:update', 'Update any ticket'),
('manager', 'ticket:resolve', 'Resolve/close tickets'),
('manager', 'inventory:view', 'View inventory'),
('manager', 'inventory:manage', 'Add/edit inventory items'),
('manager', 'inventory:report', 'Generate inventory reports'),

('admin', '*', 'Full system access');

-- Insert default system settings
INSERT INTO system_settings (setting_key, setting_value, data_type, description) VALUES
('app.name', 'Ticket & Inventory System', 'string', 'Application display name'),
('app.timezone', 'UTC', 'string', 'Default timezone'),
('ticket.auto_number_prefix', 'TKT-', 'string', 'Prefix for auto-generated ticket numbers'),
('inventory.low_stock_threshold', '10', 'number', 'Default low stock alert threshold'),
('auth.password_min_length', '8', 'number', 'Minimum password length'),
('auth.max_login_attempts', '5', 'number', 'Max failed login attempts before lockout'),
('auth.lockout_duration_minutes', '15', 'number', 'Account lockout duration in minutes');

-- =====================================================
-- 7. VIEWS (Optional - For Reporting)
-- =====================================================

-- View: Active tickets with assignee info
CREATE OR REPLACE VIEW v_active_tickets AS
SELECT 
    t.id,
    t.ticket_number,
    t.title,
    t.priority,
    t.status,
    t.due_date,
    r.name AS requester_name,
    r.email AS requester_email,
    a.name AS assigned_name,
    a.email AS assigned_email,
    t.created_at,
    t.updated_at
FROM tickets t
JOIN users r ON t.requester_id = r.id
LEFT JOIN users a ON t.assigned_to = a.id
WHERE t.status IN ('open', 'in_progress', 'pending');

-- View: Low stock items
CREATE OR REPLACE VIEW v_low_stock_items AS
SELECT 
    i.id,
    i.item_code,
    i.name,
    i.category,
    i.current_stock,
    i.min_stock_level,
    (i.min_stock_level - i.current_stock) AS deficit,
    i.location,
    i.supplier
FROM inventory_items i
WHERE i.is_active = 1 
  AND i.current_stock <= i.min_stock_level
  AND i.is_discontinued = 0;

-- =====================================================
-- 8. STORED PROCEDURES (Optional - For Business Logic)
-- =====================================================

DELIMITER //

-- Procedure: Create a new ticket with auto-numbering
CREATE PROCEDURE sp_create_ticket(
    IN p_title VARCHAR(255),
    IN p_description TEXT,
    IN p_priority VARCHAR(20),
    IN p_category VARCHAR(100),
    IN p_requester_id INT,
    IN p_requested_item_id INT,
    IN p_requested_quantity INT
)
BEGIN
    DECLARE v_ticket_number VARCHAR(50);
    DECLARE v_prefix VARCHAR(10);
    
    -- Get prefix from settings
    SELECT setting_value INTO v_prefix 
    FROM system_settings 
    WHERE setting_key = 'ticket.auto_number_prefix'
    LIMIT 1;
    
    IF v_prefix IS NULL THEN
        SET v_prefix = 'TKT-';
    END IF;
    
    -- Generate unique ticket number
    SET v_ticket_number = CONCAT(v_prefix, DATE_FORMAT(NOW(), '%Y%m'), '-', LPAD(FLOOR(RAND() * 9000) + 1000, 4, '0'));
    
    -- Insert ticket
    INSERT INTO tickets (
        ticket_number, title, description, priority, category,
        requester_id, requested_item_id, requested_quantity
    ) VALUES (
        v_ticket_number, p_title, p_description, p_priority, p_category,
        p_requester_id, p_requested_item_id, p_requested_quantity
    );
    
    -- Return the new ticket
    SELECT LAST_INSERT_ID() AS ticket_id, v_ticket_number AS ticket_number;
END //

-- Procedure: Update stock and check for low stock alert
CREATE PROCEDURE sp_update_stock(
    IN p_item_id INT,
    IN p_quantity_change INT,
    IN p_movement_type VARCHAR(20),
    IN p_performed_by INT,
    IN p_reason VARCHAR(255)
)
BEGIN
    DECLARE v_current_stock INT;
    DECLARE v_min_stock INT;
    DECLARE v_item_name VARCHAR(255);
    
    -- Get current values
    SELECT current_stock, min_stock_level, name 
    INTO v_current_stock, v_min_stock, v_item_name
    FROM inventory_items WHERE id = p_item_id;
    
    -- Record stock movement
    INSERT INTO stock_movements (
        item_id, movement_type, quantity, reason, performed_by,
        stock_before, stock_after
    ) VALUES (
        p_item_id, p_movement_type, p_quantity_change, p_reason, p_performed_by,
        v_current_stock, v_current_stock + p_quantity_change
    );
    
    -- Update inventory
    UPDATE inventory_items 
    SET current_stock = current_stock + p_quantity_change
    WHERE id = p_item_id;
    
    -- Check for low stock alert
    IF (v_current_stock + p_quantity_change) <= v_min_stock THEN
        INSERT INTO low_stock_alerts (item_id, threshold, current_stock)
        VALUES (p_item_id, v_min_stock, v_current_stock + p_quantity_change);
    END IF;
    
    -- Return result
    SELECT 'Stock updated successfully' AS message;
END //

DELIMITER ;

-- =====================================================
-- 9. TRIGGERS (Optional - For Automation)
-- =====================================================

DELIMITER //

-- Trigger: Auto-generate ticket number if not provided
CREATE TRIGGER tr_ticket_before_insert
BEFORE INSERT ON tickets
FOR EACH ROW
BEGIN
    IF NEW.ticket_number IS NULL OR NEW.ticket_number = '' THEN
        SET NEW.ticket_number = CONCAT(
            'TKT-',
            DATE_FORMAT(NOW(), '%Y%m'),
            '-',
            LPAD(FLOOR(RAND() * 9000) + 1000, 4, '0')
        );
    END IF;
END //

-- Trigger: Log ticket status changes
CREATE TRIGGER tr_ticket_after_update
AFTER UPDATE ON tickets
FOR EACH ROW
BEGIN
    IF OLD.status != NEW.status THEN
        INSERT INTO ticket_history (
            ticket_id, action, field_changed, old_value, new_value
        ) VALUES (
            NEW.id, 'status_changed', 'status', OLD.status, NEW.status
        );
    END IF;
END //

DELIMITER ;

-- =====================================================
-- 10. CLEANUP & MAINTENANCE (Optional Scripts)
-- =====================================================

-- Script: Clean up expired reset tokens (run via cron)
-- DELETE FROM users WHERE reset_password_expire < NOW();

-- Script: Clean up expired blacklist tokens
-- DELETE FROM token_blacklist WHERE expires_at < NOW();

-- Script: Archive old closed tickets (run monthly)
-- INSERT INTO tickets_archive SELECT * FROM tickets WHERE status = 'closed' AND closed_at < DATE_SUB(NOW(), INTERVAL 1 YEAR);
-- DELETE FROM tickets WHERE status = 'closed' AND closed_at < DATE_SUB(NOW(), INTERVAL 1 YEAR);

-- Script: Clean up read notifications older than 30 days
-- DELETE FROM notifications WHERE is_read = 1 AND read_at < DATE_SUB(NOW(), INTERVAL 30 DAY);