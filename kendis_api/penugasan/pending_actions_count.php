<?php
require_once __DIR__ . '/../config/headers.php';
require_once __DIR__ . '/../helpers/response.php';
require_once __DIR__ . '/../helpers/auth.php';

$user = requireDriverAuth();
$pdo = getDbConnection();

// Penugasan yang sudah disetujui atasan pool tetapi kendaraannya belum
// dipilih driver. Ini yang dipakai app untuk badge "perlu tindakan" —
// jumlahnya harus konsisten dengan filter di penugasan/list.php (status aktif).
$stmt = $pdo->prepare(
    "SELECT COUNT(*) AS jumlah
     FROM penugasan p
     JOIN request_kendis r ON r.id = p.id_request
     WHERE p.id_driver = :uid
       AND p.status_validasi_atasan_pool = 'approved'
       AND p.is_berangkat = 0
       AND p.id_kendaraan IS NULL
       AND r.status NOT IN ('completed', 'rated', 'cancelled')"
);
$stmt->execute(['uid' => $user['id']]);
$perluPilihKendaraan = (int) $stmt->fetch()['jumlah'];

jsonSuccess([
    'perlu_pilih_kendaraan' => $perluPilihKendaraan,
]);
