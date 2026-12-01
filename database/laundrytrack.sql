-- =============================================================================
-- LaundryTrack - Database Schema (MySQL)
-- =============================================================================
-- File: laundrytrack.sql
-- Description: Importable via phpMyAdmin or MySQL CLI.
--   mysql -u root -p laundrytrack < laundrytrack.sql
-- =============================================================================

SET @OLD_UNIQUE_CHECKS=@@UNIQUE_CHECKS, UNIQUE_CHECKS=0;
SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0;
SET @OLD_SQL_MODE=@@SQL_MODE, SQL_MODE='ONLY_FULL_GROUP_BY,STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION';

-- -----------------------------------------------------
-- Database: laundrytrack
-- -----------------------------------------------------
CREATE DATABASE IF NOT EXISTS `laundrytrack`
  DEFAULT CHARACTER SET utf8mb4
  DEFAULT COLLATE utf8mb4_unicode_ci;

USE `laundrytrack`;

-- -----------------------------------------------------
-- Table `users`
-- Pelanggan dan pegawai/admin laundry.
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `users` (
  `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `name` VARCHAR(255) NOT NULL,
  `email` VARCHAR(255) NOT NULL,
  `email_verified_at` TIMESTAMP NULL DEFAULT NULL,
  `password` VARCHAR(255) NOT NULL COMMENT 'Bcrypt/argon hashed password',
  `role` ENUM('customer', 'admin') NOT NULL DEFAULT 'customer',
  `phone` VARCHAR(20) NULL DEFAULT NULL,
  `address` TEXT NULL DEFAULT NULL,
  `remember_token` VARCHAR(100) NULL DEFAULT NULL,
  `created_at` TIMESTAMP NULL DEFAULT NULL,
  `updated_at` TIMESTAMP NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `users_email_unique` (`email`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------
-- Table `services`
-- Jenis layanan laundry yang dikelola admin.
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `services` (
  `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `name` VARCHAR(255) NOT NULL COMMENT 'Contoh: Cuci Kering, Setrika, Cuci Seluruh',
  `description` TEXT NULL DEFAULT NULL,
  `price_per_kg` DECIMAL(12, 2) NOT NULL DEFAULT 0.00 COMMENT 'Harga per kilogram',
  `duration_hours` INT UNSIGNED NOT NULL DEFAULT 24 COMMENT 'Estimasi durasi penyelesaian (jam)',
  `is_available` TINYINT(1) NOT NULL DEFAULT 1 COMMENT '1 = tersedia, 0 = tidak tersedia',
  `created_at` TIMESTAMP NULL DEFAULT NULL,
  `updated_at` TIMESTAMP NULL DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------
-- Table `orders`
-- Pesanan laundry pelanggan.
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `orders` (
  `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `order_number` VARCHAR(50) NOT NULL COMMENT 'Nomor pesanan unik, contoh: LT-20261115-0001',
  `user_id` BIGINT UNSIGNED NOT NULL COMMENT 'Pelanggan pemesan',
  `service_id` BIGINT UNSIGNED NOT NULL COMMENT 'Layanan yang dipilih',
  `weight_kg` DECIMAL(10, 2) NULL DEFAULT NULL COMMENT 'Berat cucian dalam kilogram (diisi admin setelah pesanan diterima)',
  `notes` TEXT NULL DEFAULT NULL COMMENT 'Catatan khusus pelanggan',
  `status` ENUM(
    'order_received',
    'washing',
    'drying',
    'ironing',
    'ready_for_pickup',
    'completed'
  ) NOT NULL DEFAULT 'order_received' COMMENT 'Status siklus pencucian',
  `estimated_completion_at` DATETIME NULL DEFAULT NULL COMMENT 'Estimasi waktu selesai (admin atau hitung otomatis)',
  `total_price` DECIMAL(12, 2) NULL DEFAULT NULL COMMENT 'Total harga pesanan (hitung saat admin mengisi berat)',
  `payment_method` ENUM('cash', 'transfer') NULL DEFAULT NULL COMMENT 'Metode pembayaran: cash atau transfer',
  `payment_status` ENUM('unpaid', 'paid') NOT NULL DEFAULT 'unpaid' COMMENT 'Status pembayaran: unpaid atau paid',
  `paid_at` DATETIME NULL DEFAULT NULL COMMENT 'Waktu pembayaran berhasil (uang baru masuk rekening admin saat paid)',
  `created_at` TIMESTAMP NULL DEFAULT NULL,
  `updated_at` TIMESTAMP NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `orders_order_number_unique` (`order_number`),
  KEY `orders_user_id_index` (`user_id`),
  KEY `orders_service_id_index` (`service_id`),
  KEY `orders_status_index` (`status`),
  CONSTRAINT `orders_user_id_foreign` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  CONSTRAINT `orders_service_id_foreign` FOREIGN KEY (`service_id`) REFERENCES `services` (`id`) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------
-- Table `order_details`
-- Rincian item cucian dalam satu pesanan.
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `order_details` (
  `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `order_id` BIGINT UNSIGNED NOT NULL,
  `item_name` VARCHAR(255) NOT NULL COMMENT 'Nama item, contoh: Selimut, Jeans, Kaos',
  `quantity` INT UNSIGNED NOT NULL DEFAULT 1,
  `weight_kg` DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
  `price_per_kg` DECIMAL(12, 2) NOT NULL DEFAULT 0.00,
  `subtotal` DECIMAL(12, 2) NOT NULL DEFAULT 0.00,
  `created_at` TIMESTAMP NULL DEFAULT NULL,
  `updated_at` TIMESTAMP NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `order_details_order_id_index` (`order_id`),
  CONSTRAINT `order_details_order_id_foreign` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------
-- Table `order_status_histories`
-- Riwayat setiap perubahan status pesanan (audit trail).
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `order_status_histories` (
  `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `order_id` BIGINT UNSIGNED NOT NULL,
  `status` ENUM(
    'order_received',
    'washing',
    'drying',
    'ironing',
    'ready_for_pickup',
    'completed'
  ) NOT NULL COMMENT 'Status baru yang ditetapkan',
  `changed_by_id` BIGINT UNSIGNED NULL DEFAULT NULL COMMENT 'Admin yang mengubah (NULL jika sistem/otomatis)',
  `notes` TEXT NULL DEFAULT NULL COMMENT 'Catatan perubahan status',
  `created_at` TIMESTAMP NULL DEFAULT NULL COMMENT 'Waktu perubahan status',
  PRIMARY KEY (`id`),
  KEY `order_status_histories_order_id_index` (`order_id`),
  KEY `order_status_histories_status_index` (`status`),
  CONSTRAINT `order_status_histories_order_id_foreign` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`) ON DELETE CASCADE,
  CONSTRAINT `order_status_histories_changed_by_id_foreign` FOREIGN KEY (`changed_by_id`) REFERENCES `users` (`id`) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------
-- Seed data: admin default & layanan contoh
-- -----------------------------------------------------
INSERT INTO `users` (`id`, `name`, `email`, `password`, `role`, `phone`, `address`, `created_at`, `updated_at`) VALUES
  (1, 'Admin LaundryTrack', 'admin@laundrytrack.com', '$2y$12$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi', 'admin', '081234567890', 'Jl. Admin Laundry No. 1', NOW(), NOW()),
  (2, 'Pelanggan Contoh', 'customer@laundrytrack.com', '$2y$12$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi', 'customer', '081234567891', 'Jl. Pelanggan No. 2', NOW(), NOW())
ON DUPLICATE KEY UPDATE `id` = `id`;

INSERT INTO `services` (`id`, `name`, `description`, `price_per_kg`, `duration_hours`, `is_available`, `created_at`, `updated_at`) VALUES
  (1, 'Cuci Kering', 'Cuci hingga kering tanpa setrika', 8000.00, 24, 1, NOW(), NOW()),
  (2, 'Cuci Setrika', 'Cuci hingga kering kemudian di-setrika', 12000.00, 36, 1, NOW(), NOW()),
  (3, 'Cuci Seluruh', 'Paket lengkap cuci, kering, dan setrika', 15000.00, 48, 1, NOW(), NOW()),
  (4, 'Selimut & Bed Cover', 'Perawatan khusus untuk selimut dan bed cover', 20000.00, 48, 1, NOW(), NOW())
ON DUPLICATE KEY UPDATE `id` = `id`;

-- =============================================================================
-- NOTE: The password above is the bcrypt hash of the string "password".
--       Login default admin:  admin@laundrytrack.com / password
--       Login default customer: customer@laundrytrack.com / password
-- =============================================================================

SET SQL_MODE=@OLD_SQL_MODE;
SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS;
SET UNIQUE_CHECKS=@OLD_UNIQUE_CHECKS;
