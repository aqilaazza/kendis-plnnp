<?php
require_once __DIR__ . '/../config/headers.php';
require_once __DIR__ . '/../helpers/response.php';
require_once __DIR__ . '/../helpers/auth.php';

$user = requireDriverAuth();
$pdo = getDbConnection();

// Tugas aktif untuk dashboard adalah perjalanan yang sudah berangkat tetapi
// laporannya belum lengkap. Definisi ini juga dipakai pada badge laporan.
$stmt = $pdo->prepare(
    "SELECT p.*, r.kode_request, r.tempat_tujuan, r.tanggal_berangkat AS req_tgl_berangkat,
            r.jam_berangkat, r.kegiatan, r.status AS status_request,
            k.nopol, k.merk, k.warna
     FROM penugasan p
     JOIN request_kendis r ON r.id = p.id_request
     LEFT JOIN kendaraan k ON k.id = p.id_kendaraan
     LEFT JOIN laporan_driver ld ON ld.id_penugasan = p.id
     WHERE p.id_driver = :uid
       AND p.is_berangkat = 1
       AND (ld.id IS NULL OR ld.odo_stop IS NULL OR ld.odo_stop = 0)
     ORDER BY p.created_at DESC"
);
$stmt->execute(['uid' => $user['id']]);
$penugasanAktif = $stmt->fetchAll();

// Ringkasan tugas aktif dan selesai minggu ini.
$stmtCount = $pdo->prepare(
    "SELECT
        SUM(CASE WHEN r.status IN ('completed','rated')
                 AND r.updated_at >= DATE_SUB(CURDATE(), INTERVAL WEEKDAY(CURDATE()) DAY)
            THEN 1 ELSE 0 END) AS selesai,
        SUM(CASE WHEN p.is_berangkat = 1
                 AND (ld.id IS NULL OR ld.odo_stop IS NULL OR ld.odo_stop = 0)
            THEN 1 ELSE 0 END) AS aktif,
        COUNT(*) AS total
     FROM penugasan p
     JOIN request_kendis r ON r.id = p.id_request
     LEFT JOIN laporan_driver ld ON ld.id_penugasan = p.id
     WHERE p.id_driver = :uid"
);
$stmtCount->execute(['uid' => $user['id']]);
$stats = $stmtCount->fetch();

// Rata-rata rating
$stmtRating = $pdo->prepare(
    "SELECT ROUND(AVG(bintang), 1) AS rata_rating, COUNT(*) AS jumlah_penilaian
     FROM penilaian_driver WHERE id_driver = :uid"
);
$stmtRating->execute(['uid' => $user['id']]);
$rating = $stmtRating->fetch();

// Notifikasi belum dibaca
$stmtNotif = $pdo->prepare(
    "SELECT COUNT(*) AS belum_dibaca FROM notifikasi WHERE id_user = :uid AND is_read = 0"
);
$stmtNotif->execute(['uid' => $user['id']]);
$notif = $stmtNotif->fetch();

jsonSuccess([
    'user' => $user,
    'penugasan_aktif' => $penugasanAktif,
    'statistik' => [
        'total_tugas' => (int)$stats['total'],
        'tugas_selesai' => (int)$stats['selesai'],
        'tugas_aktif' => (int)$stats['aktif'],
        'rata_rating' => $rating['rata_rating'] !== null ? (float)$rating['rata_rating'] : null,
        'jumlah_penilaian' => (int)$rating['jumlah_penilaian'],
    ],
    'notifikasi_belum_dibaca' => (int)$notif['belum_dibaca'],
]);