-- Isi foto kendaraan yang masih kosong dengan file gambar yang sudah ada
-- di kendis/uploads/kendaraan. Jalankan sekali pada database kendis_upptn.
UPDATE `kendaraan`
SET `foto` = CASE
  WHEN LOWER(TRIM(`merk`)) = 'datsun'
       AND LOWER(TRIM(`warna`)) IN ('gray', 'grey')
    THEN 'kendaraan_1785397305_566.webp'
  WHEN LOWER(TRIM(`merk`)) = 'avanza'
       AND LOWER(TRIM(`warna`)) IN ('merah', 'red')
    THEN 'kendaraan_1785399599_391.jpg'
  WHEN LOWER(TRIM(`merk`)) IN ('inova', 'innova')
       AND LOWER(TRIM(`warna`)) IN ('hitam', 'black')
    THEN 'kendaraan_1785397564_483.jpg'
  WHEN LOWER(TRIM(`merk`)) IN ('honda hr-v', 'hr-v', 'hrv')
       AND LOWER(TRIM(`warna`)) IN ('hitam', 'black')
    THEN 'kendaraan_1785723945_947.webp'
  ELSE `foto`
END
WHERE `foto` IS NULL OR TRIM(`foto`) = '';
