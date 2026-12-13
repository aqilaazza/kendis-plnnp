<?php
require_once __DIR__ . '/../config/headers.php';
require_once __DIR__ . '/../helpers/response.php';
require_once __DIR__ . '/../helpers/auth.php';

$user = requireDriverAuth();
$pdo = getDbConnection();

if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'POST') {
    jsonError('Method tidak diizinkan', 405);
}

$body = getJsonBody();
$token = trim((string) ($body['token'] ?? ''));
$platform = trim((string) ($body['platform'] ?? 'android'));

if ($token === '') {
    jsonError('token wajib diisi', 422);
}
if (strlen($token) > 512) {
    jsonError('token terlalu panjang', 422);
}
if (!in_array($platform, ['android', 'ios', 'web'], true)) {
    $platform = 'android';
}

$stmt = $pdo->prepare(
    "INSERT INTO device_tokens (user_id, token, platform)
     VALUES (:uid, :token, :platform)
     ON DUPLICATE KEY UPDATE
        user_id = VALUES(user_id),
        platform = VALUES(platform),
        updated_at = NOW()"
);

$stmt->execute([
    'uid' => $user['id'],
    'token' => $token,
    'platform' => $platform,
]);

jsonSuccess(null, 'Token perangkat terdaftar');
