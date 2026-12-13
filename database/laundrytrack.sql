-- Umbahno - Database Schema & Seed Reference
-- Database: laundrytrack (nama DB dipertahankan untuk kompatibilitas)
-- Generated: 2026-12-13 15:43:31
-- Catatan: Data pesanan di-seed oleh DatabaseSeeder.php (4.744 pesanan, 2024-01-01 s/d hari ini).
--          File ini berisi skema + data referensi (users, services). Data pesanan lengkap ada di DB.

CREATE DATABASE IF NOT EXISTS `laundrytrack` DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE `laundrytrack`;

DROP TABLE IF EXISTS `users`;
CREATE TABLE `users` (
  `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
  `name` varchar(255) NOT NULL,
  `email` varchar(255) NOT NULL,
  `email_verified_at` timestamp NULL DEFAULT NULL,
  `password` varchar(255) NOT NULL,
  `role` enum('customer','admin') NOT NULL DEFAULT 'customer',
  `phone` varchar(20) DEFAULT NULL,
  `address` text DEFAULT NULL,
  `remember_token` varchar(100) DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `users_email_unique` (`email`)
) ENGINE=InnoDB AUTO_INCREMENT=63 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS `services`;
CREATE TABLE `services` (
  `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
  `name` varchar(255) NOT NULL,
  `description` text DEFAULT NULL,
  `price_per_kg` decimal(12,2) NOT NULL DEFAULT 0.00,
  `duration_hours` int(10) unsigned NOT NULL DEFAULT 24,
  `is_available` tinyint(1) NOT NULL DEFAULT 1,
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=8 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS `orders`;
CREATE TABLE `orders` (
  `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
  `order_number` varchar(50) NOT NULL,
  `user_id` bigint(20) unsigned NOT NULL,
  `service_id` bigint(20) unsigned NOT NULL,
  `weight_kg` decimal(10,2) DEFAULT NULL,
  `notes` text DEFAULT NULL,
  `status` enum('order_received','washing','drying','ironing','ready_for_pickup','completed') NOT NULL DEFAULT 'order_received',
  `estimated_completion_at` datetime DEFAULT NULL,
  `total_price` decimal(12,2) DEFAULT NULL,
  `payment_method` enum('cash','transfer') DEFAULT NULL,
  `payment_channel` varchar(64) DEFAULT NULL,
  `payment_status` enum('unpaid','paid') NOT NULL DEFAULT 'unpaid',
  `paid_at` datetime DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `orders_order_number_unique` (`order_number`),
  KEY `orders_user_id_foreign` (`user_id`),
  KEY `orders_service_id_foreign` (`service_id`),
  KEY `orders_status_index` (`status`),
  CONSTRAINT `orders_service_id_foreign` FOREIGN KEY (`service_id`) REFERENCES `services` (`id`),
  CONSTRAINT `orders_user_id_foreign` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=26438 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS `order_details`;
CREATE TABLE `order_details` (
  `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
  `order_id` bigint(20) unsigned NOT NULL,
  `item_name` varchar(255) NOT NULL,
  `quantity` int(10) unsigned NOT NULL DEFAULT 1,
  `weight_kg` decimal(10,2) NOT NULL DEFAULT 0.00,
  `price_per_kg` decimal(12,2) NOT NULL DEFAULT 0.00,
  `subtotal` decimal(12,2) NOT NULL DEFAULT 0.00,
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `order_details_order_id_foreign` (`order_id`),
  CONSTRAINT `order_details_order_id_foreign` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=26402 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS `order_status_histories`;
CREATE TABLE `order_status_histories` (
  `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
  `order_id` bigint(20) unsigned NOT NULL,
  `status` enum('order_received','washing','drying','ironing','ready_for_pickup','completed') NOT NULL,
  `changed_by_id` bigint(20) unsigned DEFAULT NULL,
  `notes` text DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `order_status_histories_order_id_foreign` (`order_id`),
  KEY `order_status_histories_changed_by_id_foreign` (`changed_by_id`),
  KEY `order_status_histories_status_index` (`status`),
  CONSTRAINT `order_status_histories_changed_by_id_foreign` FOREIGN KEY (`changed_by_id`) REFERENCES `users` (`id`) ON DELETE SET NULL,
  CONSTRAINT `order_status_histories_order_id_foreign` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=24295 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS `personal_access_tokens`;
CREATE TABLE `personal_access_tokens` (
  `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
  `tokenable_type` varchar(255) NOT NULL,
  `tokenable_id` bigint(20) unsigned NOT NULL,
  `name` text NOT NULL,
  `token` varchar(64) NOT NULL,
  `abilities` text DEFAULT NULL,
  `last_used_at` timestamp NULL DEFAULT NULL,
  `expires_at` timestamp NULL DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `personal_access_tokens_token_unique` (`token`),
  KEY `personal_access_tokens_tokenable_type_tokenable_id_index` (`tokenable_type`,`tokenable_id`),
  KEY `personal_access_tokens_expires_at_index` (`expires_at`)
) ENGINE=InnoDB AUTO_INCREMENT=113 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS `cache`;
CREATE TABLE `cache` (
  `key` varchar(255) NOT NULL,
  `value` mediumtext NOT NULL,
  `expiration` int(11) NOT NULL,
  PRIMARY KEY (`key`),
  KEY `cache_expiration_index` (`expiration`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS `cache_locks`;
CREATE TABLE `cache_locks` (
  `key` varchar(255) NOT NULL,
  `owner` varchar(255) NOT NULL,
  `expiration` int(11) NOT NULL,
  PRIMARY KEY (`key`),
  KEY `cache_locks_expiration_index` (`expiration`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS `jobs`;
CREATE TABLE `jobs` (
  `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
  `queue` varchar(255) NOT NULL,
  `payload` longtext NOT NULL,
  `attempts` tinyint(3) unsigned NOT NULL,
  `reserved_at` int(10) unsigned DEFAULT NULL,
  `available_at` int(10) unsigned NOT NULL,
  `created_at` int(10) unsigned NOT NULL,
  PRIMARY KEY (`id`),
  KEY `jobs_queue_index` (`queue`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS `job_batches`;
CREATE TABLE `job_batches` (
  `id` varchar(255) NOT NULL,
  `name` varchar(255) NOT NULL,
  `total_jobs` int(11) NOT NULL,
  `pending_jobs` int(11) NOT NULL,
  `failed_jobs` int(11) NOT NULL,
  `failed_job_ids` longtext NOT NULL,
  `options` mediumtext DEFAULT NULL,
  `cancelled_at` int(11) DEFAULT NULL,
  `created_at` int(11) NOT NULL,
  `finished_at` int(11) DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS `failed_jobs`;
CREATE TABLE `failed_jobs` (
  `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
  `uuid` varchar(255) NOT NULL,
  `connection` text NOT NULL,
  `queue` text NOT NULL,
  `payload` longtext NOT NULL,
  `exception` longtext NOT NULL,
  `failed_at` timestamp NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`id`),
  UNIQUE KEY `failed_jobs_uuid_unique` (`uuid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS `sessions`;
CREATE TABLE `sessions` (
  `id` varchar(255) NOT NULL,
  `user_id` bigint(20) unsigned DEFAULT NULL,
  `ip_address` varchar(45) DEFAULT NULL,
  `user_agent` text DEFAULT NULL,
  `payload` longtext NOT NULL,
  `last_activity` int(11) NOT NULL,
  PRIMARY KEY (`id`),
  KEY `sessions_user_id_index` (`user_id`),
  KEY `sessions_last_activity_index` (`last_activity`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS `password_reset_tokens`;
CREATE TABLE `password_reset_tokens` (
  `email` varchar(255) NOT NULL,
  `token` varchar(255) NOT NULL,
  `created_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`email`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS `migrations`;
CREATE TABLE `migrations` (
  `id` int(10) unsigned NOT NULL AUTO_INCREMENT,
  `migration` varchar(255) NOT NULL,
  `batch` int(11) NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=11 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data: users
INSERT INTO `users` (`id`, `name`, `email`, `email_verified_at`, `password`, `role`, `phone`, `address`, `remember_token`, `created_at`, `updated_at`) VALUES ('52', 'Admin Umbahno', 'admin@umbahno.com', NULL, '$2y$12$CmQ4vnJzAEbfqYXMJthjZOi3yGC0NLrVLPch657MDViE7zyclelvq', 'admin', '081234567890', 'Jl. Admin Laundry No. 1', NULL, '2026-12-13 21:14:05', '2026-12-13 21:14:05');
INSERT INTO `users` (`id`, `name`, `email`, `email_verified_at`, `password`, `role`, `phone`, `address`, `remember_token`, `created_at`, `updated_at`) VALUES ('53', 'Valen', 'valen@gmail.com', NULL, '$2y$12$mmTJcwruGmAi7bD2vGFVuO3tdh8G..urUU5tO9f0EldsNf9oI5qge', 'customer', '08123450001', 'Jl. Pelanggan Valen No. 1', NULL, '2026-12-13 21:14:05', '2026-12-13 21:14:05');
INSERT INTO `users` (`id`, `name`, `email`, `email_verified_at`, `password`, `role`, `phone`, `address`, `remember_token`, `created_at`, `updated_at`) VALUES ('54', 'Dea', 'dea@gmail.com', NULL, '$2y$12$LL8XyqRO1AQy1R4sQ7P5Q.pw9Wo32wGtiRQx1.MUmyy2zfvX4r2TK', 'customer', '08123450002', 'Jl. Pelanggan Dea No. 1', NULL, '2026-12-13 21:14:06', '2026-12-13 21:14:06');
INSERT INTO `users` (`id`, `name`, `email`, `email_verified_at`, `password`, `role`, `phone`, `address`, `remember_token`, `created_at`, `updated_at`) VALUES ('55', 'Nadia', 'nadia@gmail.com', NULL, '$2y$12$LEb400t9mXL.M9o6C2m/zuxMgNqaGfj8f9n.x.j1MegIYvmW9LfcS', 'customer', '08123450003', 'Jl. Pelanggan Nadia No. 1', NULL, '2026-12-13 21:14:06', '2026-12-13 21:14:06');
INSERT INTO `users` (`id`, `name`, `email`, `email_verified_at`, `password`, `role`, `phone`, `address`, `remember_token`, `created_at`, `updated_at`) VALUES ('56', 'Viola', 'viola@gmail.com', NULL, '$2y$12$aDq6zg1D9mpTSQPVDeKGD.3I5ulwziN1fiaOt2j.i.uiK1wtOTnKq', 'customer', '08123450004', 'Jl. Pelanggan Viola No. 1', NULL, '2026-12-13 21:14:07', '2026-12-13 21:14:07');
INSERT INTO `users` (`id`, `name`, `email`, `email_verified_at`, `password`, `role`, `phone`, `address`, `remember_token`, `created_at`, `updated_at`) VALUES ('57', 'Pipit', 'pipit@gmail.com', NULL, '$2y$12$YVBKx4RZY7SRF6WU7YYc9uSVbucKrZl4u9S1YxBr230oQGqImLfj.', 'customer', '08123450005', 'Jl. Pelanggan Pipit No. 1', NULL, '2026-12-13 21:14:07', '2026-12-13 21:14:07');
INSERT INTO `users` (`id`, `name`, `email`, `email_verified_at`, `password`, `role`, `phone`, `address`, `remember_token`, `created_at`, `updated_at`) VALUES ('58', 'Mutiara', 'mutiara@gmail.com', NULL, '$2y$12$sHPWOPQstyIdpWC5MhuBQe4dwEUSqwBzN8mJ1WpcdtgMEDA.DPzIC', 'customer', '08123450006', 'Jl. Pelanggan Mutiara No. 1', NULL, '2026-12-13 21:14:07', '2026-12-13 21:14:07');
INSERT INTO `users` (`id`, `name`, `email`, `email_verified_at`, `password`, `role`, `phone`, `address`, `remember_token`, `created_at`, `updated_at`) VALUES ('59', 'Lika', 'lika@gmail.com', NULL, '$2y$12$wwjIDf91Hs8v2FAWfsIAbOa/9wsC.Xu4vyjrXgyguCJpG37wjG9de', 'customer', '08123450007', 'Jl. Pelanggan Lika No. 1', NULL, '2026-12-13 21:14:08', '2026-12-13 21:14:08');
INSERT INTO `users` (`id`, `name`, `email`, `email_verified_at`, `password`, `role`, `phone`, `address`, `remember_token`, `created_at`, `updated_at`) VALUES ('60', 'Shoffi', 'shoffi@gmail.com', NULL, '$2y$12$xqEzF5cwqfBBKd2iugDlc.JszqUddpPsSXHkK7dNuiK7ljt9KR2OG', 'customer', '08123450008', 'Jl. Pelanggan Shoffi No. 1', NULL, '2026-12-13 21:14:08', '2026-12-13 21:14:08');
INSERT INTO `users` (`id`, `name`, `email`, `email_verified_at`, `password`, `role`, `phone`, `address`, `remember_token`, `created_at`, `updated_at`) VALUES ('61', 'Icha', 'icha@gmail.com', NULL, '$2y$12$ep6mXGLoFwByC/qY346UCOBnilE1lUjPPARO3E/1klqcSDuCP1wp2', 'customer', '08123450009', 'Jl. Pelanggan Icha No. 1', NULL, '2026-12-13 21:14:08', '2026-12-13 21:14:08');
INSERT INTO `users` (`id`, `name`, `email`, `email_verified_at`, `password`, `role`, `phone`, `address`, `remember_token`, `created_at`, `updated_at`) VALUES ('62', 'Anisa', 'anisa@gmail.com', NULL, '$2y$12$dxkdK2OR1ihqf3mhzCMGf.HDKN5LDfo0LNSZeOGTxQwNzAGMVVmxe', 'customer', '08123450010', 'Jl. Pelanggan Anisa No. 1', NULL, '2026-12-13 21:14:08', '2026-12-13 21:14:08');

-- Data: services
INSERT INTO `services` (`id`, `name`, `description`, `price_per_kg`, `duration_hours`, `is_available`, `created_at`, `updated_at`) VALUES ('1', 'Cuci Kering', 'Cuci hingga kering tanpa setrika.', '8000.00', '24', '1', '2026-11-24 15:52:16', '2026-12-01 14:30:49');
INSERT INTO `services` (`id`, `name`, `description`, `price_per_kg`, `duration_hours`, `is_available`, `created_at`, `updated_at`) VALUES ('2', 'Cuci Setrika', 'Cuci hingga kering kemudian di-setrika.', '12000.00', '36', '1', '2026-11-24 15:52:16', '2026-12-01 14:30:02');
INSERT INTO `services` (`id`, `name`, `description`, `price_per_kg`, `duration_hours`, `is_available`, `created_at`, `updated_at`) VALUES ('3', 'Cuci Seluruh', 'Paket lengkap cuci, kering, dan setrika.', '15000.00', '48', '1', '2026-11-24 15:52:16', '2026-11-24 15:52:16');
INSERT INTO `services` (`id`, `name`, `description`, `price_per_kg`, `duration_hours`, `is_available`, `created_at`, `updated_at`) VALUES ('4', 'Selimut & Bed Cover', 'Perawatan khusus untuk selimut dan bed cover.', '20000.00', '48', '1', '2026-11-24 15:52:16', '2026-11-24 15:52:16');

-- Untuk data pesanan lengkap, jalankan: php artisan db:seed
-- (menghasilkan ~4.744 pesanan U-YYYYMMDD-XXXX, 2024-01-01 s/d hari ini, tanpa hari kosong)
