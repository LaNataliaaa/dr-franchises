-- =============================================
-- dr-franchises | SQL Installation
-- =============================================

CREATE TABLE IF NOT EXISTS `dr_franchises` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `owner_citizenid` VARCHAR(50) NOT NULL,
    `franchise_type` VARCHAR(50) NOT NULL,
    `name` VARCHAR(100) NOT NULL,
    `location_id` VARCHAR(50) NOT NULL,
    `level` INT DEFAULT 1,
    `reputation` INT DEFAULT 0,
    `money_vault` INT DEFAULT 0,
    `daily_expenses` INT DEFAULT 0,
    `is_open` TINYINT(1) DEFAULT 1,
    `is_bankrupt` TINYINT(1) DEFAULT 0,
    `customization` LONGTEXT DEFAULT NULL,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    INDEX `idx_owner` (`owner_citizenid`),
    INDEX `idx_type` (`franchise_type`),
    INDEX `idx_location` (`location_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `dr_franchise_employees` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `franchise_id` INT NOT NULL,
    `npc_name` VARCHAR(100) NOT NULL,
    `role` VARCHAR(50) NOT NULL DEFAULT 'cashier',
    `skill_level` INT DEFAULT 1,
    `salary` INT DEFAULT 500,
    `morale` INT DEFAULT 75,
    `hired_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (`franchise_id`) REFERENCES `dr_franchises`(`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `dr_franchise_inventory` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `franchise_id` INT NOT NULL,
    `item_name` VARCHAR(50) NOT NULL,
    `quantity` INT DEFAULT 0,
    `buy_price` INT DEFAULT 0,
    `sell_price` INT DEFAULT 0,
    `last_restock` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY `uq_franchise_item` (`franchise_id`, `item_name`),
    FOREIGN KEY (`franchise_id`) REFERENCES `dr_franchises`(`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `dr_franchise_upgrades` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `franchise_id` INT NOT NULL,
    `upgrade_type` VARCHAR(50) NOT NULL,
    `level` INT DEFAULT 1,
    `purchased_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY `uq_franchise_upgrade` (`franchise_id`, `upgrade_type`),
    FOREIGN KEY (`franchise_id`) REFERENCES `dr_franchises`(`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `dr_franchise_transactions` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `franchise_id` INT NOT NULL,
    `type` VARCHAR(30) NOT NULL,
    `amount` INT NOT NULL,
    `description` VARCHAR(255) DEFAULT NULL,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX `idx_franchise_tx` (`franchise_id`, `created_at`),
    FOREIGN KEY (`franchise_id`) REFERENCES `dr_franchises`(`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `dr_franchise_ads` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `franchise_id` INT NOT NULL,
    `ad_type` VARCHAR(30) NOT NULL,
    `duration_hours` INT NOT NULL DEFAULT 24,
    `cost` INT NOT NULL,
    `bonus_multiplier` FLOAT DEFAULT 1.2,
    `started_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    `expires_at` TIMESTAMP NULL,
    FOREIGN KEY (`franchise_id`) REFERENCES `dr_franchises`(`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `dr_franchise_reviews` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `franchise_id` INT NOT NULL,
    `reviewer_citizenid` VARCHAR(50) DEFAULT NULL,
    `npc_reviewer` TINYINT(1) DEFAULT 0,
    `rating` INT NOT NULL CHECK (`rating` BETWEEN 1 AND 5),
    `comment` VARCHAR(255) DEFAULT NULL,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (`franchise_id`) REFERENCES `dr_franchises`(`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
