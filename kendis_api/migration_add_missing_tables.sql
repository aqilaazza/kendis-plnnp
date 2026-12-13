-- Jalankan file ini di phpMyAdmin / mysql CLI pada database kendis_upptn.
-- Membuat tabel yang dipakai API driver tetapi belum ada di skema:
--   faq, kontak_admin, pengaturan_notifikasi.
-- Aman dijalankan berulang (CREATE TABLE IF NOT EXISTS).

CREATE TABLE IF NOT EXISTS `faq` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `pertanyaan` varchar(255) NOT NULL,
  `jawaban` text NOT NULL,
  `urutan` int(11) NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `kontak_admin` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `nama` varchar(100) NOT NULL,
  `nomor_whatsapp` varchar(30) NOT NULL,
  `pesan_default` varchar(255) DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `pengaturan_notifikasi` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `id_user` int(11) NOT NULL,
  `notifikasi_penugasan` tinyint(1) NOT NULL DEFAULT 1,
  `perubahan_status` tinyint(1) NOT NULL DEFAULT 1,
  `informasi_pengumuman` tinyint(1) NOT NULL DEFAULT 1,
  `suara_notifikasi` tinyint(1) NOT NULL DEFAULT 1,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_pengaturan_user` (`id_user`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
