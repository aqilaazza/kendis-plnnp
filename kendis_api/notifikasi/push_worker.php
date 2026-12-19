<?php
/**
 * Push worker — mengirim notifikasi driver ke HP via FCM.
 *
 * Jalankan di terminal (biarkan terbuka):
 *   php kendis_api/notifikasi/push_worker.php
 *
 * Mode uji sekali jalan:
 *   php kendis_api/notifikasi/push_worker.php --once
 */

require_once __DIR__ . '/../config/database.php';
require_once __DIR__ . '/../helpers/fcm.php';

if (PHP_SAPI !== 'cli') {
    http_response_code(403);
    echo "Worker ini hanya boleh dijalankan via CLI.\n";
    exit(1);
}

$once = in_array('--once', $argv ?? [], true);
$interval = 4;
$pdo = getDbConnection();

date_default_timezone_set('Asia/Jakarta');

function worker_connect(): PDO {
    $dsn = 'mysql:host=' . DB_HOST . ';port=' . DB_PORT . ';dbname=' . DB_NAME . ';charset=utf8mb4';
    return new PDO($dsn, DB_USER, DB_PASS, [
        PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
        PDO::ATTR_EMULATE_PREPARES => false,
    ]);
}

function worker_is_gone_away(Throwable $e): bool {
    $msg = strtolower($e->getMessage());
    return str_contains($msg, 'gone away') || str_contains($msg, 'server has gone away') || str_contains($msg, 'lost connection');
}

function worker_log(string $message): void {
    fwrite(STDOUT, '[' . date('Y-m-d H:i:s') . '] ' . $message . PHP_EOL);
    fflush(STDOUT);
}

function worker_build_data(array $row): array {
    $tanggal = trim((string) ($row['tanggal_berangkat'] ?? ''));
    $jam = trim((string) ($row['jam_berangkat'] ?? ''));
    $jadwal = trim($tanggal . ' ' . $jam);

    $titikJemput = trim((string) ($row['titik_jemput'] ?? ''));
    if ($titikJemput === '') {
        $titikJemput = 'Titik jemput belum dicantumkan';
    }
    $tempat = trim((string) ($row['tempat_tujuan'] ?? ''));
    $lokasi = trim((string) ($row['lokasi_tujuan'] ?? ''));
    if ($lokasi !== '' && $tempat !== '' && stripos($tempat, $lokasi) === false) {
        $tujuanAkhir = $tempat . ' - ' . $lokasi;
    } elseif ($lokasi !== '') {
        $tujuanAkhir = $lokasi;
    } else {
        $tujuanAkhir = $tempat;
    }
    if ($tujuanAkhir === '') {
        $tujuanAkhir = 'Tujuan belum dicantumkan';
    }

    $urgent = 'false';
    if ($tanggal !== '' && strtotime($tanggal) !== false) {
        $urgent = strtotime($tanggal) <= strtotime('+2 days') ? 'true' : 'false';
    }

    $judul = (string) ($row['judul'] ?? '');
    $showPopup = stripos($judul, 'penugasan baru') !== false ? 'true' : 'false';

    return [
        'title' => $judul !== '' ? $judul : 'Penugasan Baru',
        'body' => (string) (($row['pesan'] ?? '') !== '' ? $row['pesan'] : ($judul !== '' ? $judul : 'Ada tugas baru untuk kamu')),
        'notifikasi_id' => (string) $row['id'],
        'kategori' => (string) ($row['kategori'] ?? ''),
        'tipe' => (string) ($row['tipe'] ?? ''),
        'id_request' => (string) ($row['id_request'] ?? ''),
        'id_kegiatan' => (string) ($row['id_kegiatan'] ?? ''),
        'penugasan_id' => (string) ($row['penugasan_id'] ?? ''),
        'kode_request' => (string) ($row['kode_request'] ?? ''),
        'titik_jemput' => $titikJemput,
        'tempat_tujuan' => $tempat,
        'lokasi_tujuan' => $lokasi,
        'tujuan_akhir' => $tujuanAkhir,
        'jadwal' => $jadwal,
        'tanggal_berangkat' => $tanggal,
        'jam_berangkat' => $jam,
        'urgent' => $urgent,
        'show_popup' => $showPopup,
    ];
}

function worker_process_batch(PDO $pdo, int $limit = 50): int {
    $stmt = $pdo->prepare(
        "SELECT n.id, n.id_user, n.judul, n.pesan, n.id_request, n.id_kegiatan,
                n.kategori, n.tipe, n.created_at,
                r.kode_request, r.titik_jemput, r.tempat_tujuan, r.lokasi_tujuan,
                r.tanggal_berangkat, r.jam_berangkat,
                p.id AS penugasan_id
         FROM notifikasi n
         JOIN users u ON u.id = n.id_user
         LEFT JOIN request_kendis r ON r.id = n.id_request
         LEFT JOIN penugasan p ON p.id_request = n.id_request AND p.id_driver = n.id_user
         WHERE n.push_sent = 0
           AND u.role = 'driver'
           AND u.is_active = 1
         ORDER BY n.id ASC
         LIMIT $limit"
    );
    $stmt->execute();
    $rows = $stmt->fetchAll(PDO::FETCH_ASSOC);

    if (!$rows) {
        return 0;
    }

    // Pastikan access token bisa diambil dulu. Kalau gagal, jangan tandai
    // notifikasi apa pun supaya dicoba lagi pada loop berikutnya.
    fcm_get_access_token();

    $tokenStmt = $pdo->prepare('SELECT token FROM device_tokens WHERE user_id = :uid');
    $markStmt = $pdo->prepare('UPDATE notifikasi SET push_sent = 1 WHERE id = :id');
    $processed = 0;

    foreach ($rows as $row) {
        $tokenStmt->execute(['uid' => $row['id_user']]);
        $tokens = $tokenStmt->fetchAll(PDO::FETCH_COLUMN);

        if (!$tokens) {
            $createdAt = strtotime((string) ($row['created_at'] ?? ''));
            $ageHours = $createdAt ? ((time() - $createdAt) / 3600) : 999;
            // Notifikasi baru: jangan ditandai sent — tunggu driver login & token terdaftar.
            if ($ageHours <= 24) {
                worker_log("notif #{$row['id']} user #{$row['id_user']}: belum ada token, ditunda");
                continue;
            }
            $markStmt->execute(['id' => $row['id']]);
            worker_log("notif #{$row['id']} user #{$row['id_user']}: tidak ada token (>24 jam), dilewati");
            $processed++;
            continue;
        }

        $data = worker_build_data($row);

        foreach ($tokens as $token) {
            $short = substr((string) $token, 0, 12) . '...';
            try {
                $result = fcm_send((string) $token, $data);
                if ($result['ok']) {
                    worker_log("notif #{$row['id']} -> {$short} OK");
                } else {
                    worker_log("notif #{$row['id']} -> {$short} GAGAL ({$result['status']}): {$result['error']}");
                    if ($result['invalid']) {
                        fcm_delete_token($pdo, (string) $token);
                        worker_log('token invalid dihapus');
                    }
                }
            } catch (Throwable $e) {
                worker_log("notif #{$row['id']} -> {$short} ERROR: " . $e->getMessage());
            }
        }

        $markStmt->execute(['id' => $row['id']]);
        $processed++;
    }

    return $processed;
}

worker_log('Push worker dimulai. Interval ' . $interval . ' detik.');

do {
    try {
        $count = worker_process_batch($pdo);
        if ($once) {
            worker_log("Selesai --once. Notifikasi diproses: $count");
            break;
        }
    } catch (Throwable $e) {
        worker_log('Loop error: ' . $e->getMessage());
        if (worker_is_gone_away($e)) {
            try {
                $pdo = worker_connect();
                worker_log('Koneksi database dibuat ulang.');
            } catch (Throwable $re) {
                worker_log('Reconnect gagal: ' . $re->getMessage());
            }
        }
        if ($once) {
            break;
        }
    }

    if (!$once) {
        sleep($interval);
    }
} while (true);
