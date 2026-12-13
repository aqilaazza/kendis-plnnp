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

if ($token === '') {
    jsonError('token wajib diisi', 422);
}

$stmt = $pdo->prepare('DELETE FROM device_tokens WHERE token = :token AND user_id = :uid');
$stmt->execute([
    'token' => $token,
    'uid' => $user['id'],
]);

jsonSuccess(null, 'Token perangkat dihapus');
