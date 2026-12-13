<?php
require_once __DIR__ . '/../config/fcm.php';

/**
 * Helper pengiriman push notification via Firebase Cloud Messaging HTTP v1.
 * Tidak membutuhkan Composer: OAuth2 access token dibuat manual dengan JWT (openssl).
 */

function fcm_base64url(string $data): string {
    return rtrim(strtr(base64_encode($data), '+/', '-_'), '=');
}

function fcm_load_service_account(): array {
    static $sa = null;
    if ($sa !== null) return $sa;

    $path = getFcmServiceAccountPath();
    if (!is_file($path)) {
        throw new RuntimeException("Service account FCM tidak ditemukan: $path");
    }

    $json = json_decode((string) file_get_contents($path), true);
    if (!is_array($json)
        || empty($json['client_email'])
        || empty($json['private_key'])
        || empty($json['project_id'])) {
        throw new RuntimeException('File service account FCM tidak valid');
    }

    $sa = $json;
    return $sa;
}

/**
 * @return array{0:int,1:string} [HTTP status, response body]
 */
function fcm_http_post(string $url, string $body, array $headers = []): array {
    $ch = curl_init($url);
    curl_setopt_array($ch, [
        CURLOPT_POST => true,
        CURLOPT_POSTFIELDS => $body,
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_HTTPHEADER => $headers,
        CURLOPT_CONNECTTIMEOUT => 10,
        CURLOPT_TIMEOUT => 20,
    ]);

    $response = curl_exec($ch);
    $status = (int) curl_getinfo($ch, CURLINFO_HTTP_CODE);
    $error = curl_error($ch);
    curl_close($ch);

    if ($response === false) {
        throw new RuntimeException('cURL error: ' . $error);
    }

    return [$status, (string) $response];
}

/**
 * Ambil OAuth2 access token dari service account (di-cache selama ~1 jam).
 */
function fcm_get_access_token(bool $forceRefresh = false): string {
    static $token = null;
    static $expiresAt = 0;

    if (!$forceRefresh && $token !== null && time() < $expiresAt - 60) {
        return $token;
    }

    $sa = fcm_load_service_account();
    $tokenUri = $sa['token_uri'] ?? 'https://oauth2.googleapis.com/token';
    $now = time();

    $header = ['alg' => 'RS256', 'typ' => 'JWT'];
    $claims = [
        'iss' => $sa['client_email'],
        'scope' => 'https://www.googleapis.com/auth/firebase.messaging',
        'aud' => $tokenUri,
        'iat' => $now,
        'exp' => $now + 3600,
    ];

    $unsigned = fcm_base64url(json_encode($header)) . '.' . fcm_base64url(json_encode($claims));
    $signature = '';
    if (!openssl_sign($unsigned, $signature, $sa['private_key'], OPENSSL_ALGO_SHA256)) {
        throw new RuntimeException('Gagal menandatangani JWT FCM');
    }
    $jwt = $unsigned . '.' . fcm_base64url($signature);

    $body = http_build_query([
        'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
        'assertion' => $jwt,
    ]);

    [$status, $response] = fcm_http_post(
        $tokenUri,
        $body,
        ['Content-Type: application/x-www-form-urlencoded']
    );

    $data = json_decode($response, true);
    if ($status < 200 || $status >= 300 || empty($data['access_token'])) {
        $message = $data['error_description'] ?? $data['error'] ?? $response;
        throw new RuntimeException('Gagal mengambil access token FCM (' . $status . '): ' . $message);
    }

    $token = (string) $data['access_token'];
    $expiresAt = time() + (int) ($data['expires_in'] ?? 3600);
    return $token;
}

/**
 * Kirim satu pesan data-only ke satu token FCM.
 *
 * @return array{ok:bool,invalid:bool,status:int,error:string}
 */
function fcm_send(string $deviceToken, array $data, array $android = []): array {
    $sa = fcm_load_service_account();
    $accessToken = fcm_get_access_token();
    $url = 'https://fcm.googleapis.com/v1/projects/' . $sa['project_id'] . '/messages:send';

    $payload = [
        'message' => [
            'token' => $deviceToken,
            'data' => array_map(static fn($value) => (string) $value, $data),
            'android' => array_merge(['priority' => 'high'], $android),
        ],
    ];

    [$status, $response] = fcm_http_post(
        $url,
        (string) json_encode($payload),
        [
            'Authorization: Bearer ' . $accessToken,
            'Content-Type: application/json',
        ]
    );

    if ($status >= 200 && $status < 300) {
        return ['ok' => true, 'invalid' => false, 'status' => $status, 'error' => ''];
    }

    $body = json_decode($response, true);
    $errorStatus = $body['error']['status'] ?? '';
    $errorMessage = $body['error']['message'] ?? $response;
    $invalid = in_array($errorStatus, ['UNREGISTERED', 'INVALID_ARGUMENT', 'NOT_FOUND'], true);

    return [
        'ok' => false,
        'invalid' => $invalid,
        'status' => $status,
        'error' => (string) $errorMessage,
    ];
}

function fcm_delete_token(PDO $pdo, string $deviceToken): void {
    $stmt = $pdo->prepare('DELETE FROM device_tokens WHERE token = :token');
    $stmt->execute(['token' => $deviceToken]);
}
