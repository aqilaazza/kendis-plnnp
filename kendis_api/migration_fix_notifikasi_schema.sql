-- Jalankan file ini di phpMyAdmin / mysql CLI pada database kendis_upptn.
-- Menyelaraskan skema tabel `notifikasi` dengan kode API driver:
--   kategori, tipe, id_kegiatan, read_at.
-- Aman dijalankan berulang (idempotent): kolom/index yang sudah ada dilewati.

SET @db := DATABASE();

-- id_kegiatan
SET @has := (SELECT COUNT(*) FROM information_schema.COLUMNS
             WHERE TABLE_SCHEMA = @db AND TABLE_NAME = 'notifikasi' AND COLUMN_NAME = 'id_kegiatan');
SET @sql := IF(@has = 0,
  'ALTER TABLE `notifikasi` ADD COLUMN `id_kegiatan` int(11) DEFAULT NULL AFTER `id_request`',
  'DO 0');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

-- kategori
SET @has := (SELECT COUNT(*) FROM information_schema.COLUMNS
             WHERE TABLE_SCHEMA = @db AND TABLE_NAME = 'notifikasi' AND COLUMN_NAME = 'kategori');
SET @sql := IF(@has = 0,
  'ALTER TABLE `notifikasi` ADD COLUMN `kategori` varchar(50) DEFAULT NULL AFTER `id_kegiatan`',
  'DO 0');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

-- tipe
SET @has := (SELECT COUNT(*) FROM information_schema.COLUMNS
             WHERE TABLE_SCHEMA = @db AND TABLE_NAME = 'notifikasi' AND COLUMN_NAME = 'tipe');
SET @sql := IF(@has = 0,
  'ALTER TABLE `notifikasi` ADD COLUMN `tipe` varchar(64) DEFAULT NULL AFTER `kategori`',
  'DO 0');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

-- read_at
SET @has := (SELECT COUNT(*) FROM information_schema.COLUMNS
             WHERE TABLE_SCHEMA = @db AND TABLE_NAME = 'notifikasi' AND COLUMN_NAME = 'read_at');
SET @sql := IF(@has = 0,
  'ALTER TABLE `notifikasi` ADD COLUMN `read_at` timestamp NULL DEFAULT NULL AFTER `is_read`',
  'DO 0');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

-- index idx_notifikasi_kegiatan
SET @has := (SELECT COUNT(*) FROM information_schema.STATISTICS
             WHERE TABLE_SCHEMA = @db AND TABLE_NAME = 'notifikasi' AND INDEX_NAME = 'idx_notifikasi_kegiatan');
SET @sql := IF(@has = 0,
  'ALTER TABLE `notifikasi` ADD KEY `idx_notifikasi_kegiatan` (`id_kegiatan`)',
  'DO 0');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;
