-- Jalankan file ini di phpMyAdmin / mysql CLI pada database kendis_upptn.
-- Menyiapkan push notification (FCM):
--   - tabel device_tokens (token FCM per perangkat driver)
--   - kolom notifikasi.push_sent (penanda sudah dikirim push)
-- Aman dijalankan berulang (idempotent).

CREATE TABLE IF NOT EXISTS `device_tokens` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `user_id` int(11) NOT NULL,
  `token` varchar(512) NOT NULL,
  `platform` varchar(20) NOT NULL DEFAULT 'android',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_device_token` (`token`),
  KEY `idx_device_user` (`user_id`),
  CONSTRAINT `device_tokens_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

SET @db := DATABASE();

-- Tambah kolom push_sent hanya jika belum ada.
SET @had_push := (SELECT COUNT(*) FROM information_schema.COLUMNS
                  WHERE TABLE_SCHEMA = @db AND TABLE_NAME = 'notifikasi' AND COLUMN_NAME = 'push_sent');
SET @sql := IF(@had_push = 0,
  'ALTER TABLE `notifikasi` ADD COLUMN `push_sent` tinyint(1) NOT NULL DEFAULT 0',
  'DO 0');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

-- Index untuk query worker.
SET @had_idx := (SELECT COUNT(*) FROM information_schema.STATISTICS
                 WHERE TABLE_SCHEMA = @db AND TABLE_NAME = 'notifikasi' AND INDEX_NAME = 'idx_notifikasi_push_sent');
SET @sql := IF(@had_idx = 0,
  'ALTER TABLE `notifikasi` ADD KEY `idx_notifikasi_push_sent` (`push_sent`)',
  'DO 0');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

-- Backfill HANYA saat kolom baru dibuat: notifikasi lama jangan dikirim ulang.
SET @sql := IF(@had_push = 0, 'UPDATE `notifikasi` SET `push_sent` = 1', 'DO 0');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;
