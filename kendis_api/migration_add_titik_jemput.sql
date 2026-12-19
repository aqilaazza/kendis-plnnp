-- Tambahkan titik jemput pada permintaan kendaraan.
-- Nilai lama dibiarkan NULL karena alamat jemput historis tidak diketahui.
SET @db := DATABASE();
SET @has := (
  SELECT COUNT(*)
  FROM information_schema.COLUMNS
  WHERE TABLE_SCHEMA = @db
    AND TABLE_NAME = 'request_kendis'
    AND COLUMN_NAME = 'titik_jemput'
);
SET @sql := IF(
  @has = 0,
  'ALTER TABLE `request_kendis` ADD COLUMN `titik_jemput` varchar(255) DEFAULT NULL AFTER `id_pemohon`',
  'DO 0'
);
PREPARE s FROM @sql;
EXECUTE s;
DEALLOCATE PREPARE s;
