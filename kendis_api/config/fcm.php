<?php
// Konfigurasi Firebase Cloud Messaging (FCM).
// File service account disimpan DI LUAR webroot agar tidak bisa diakses publik.
// Saat hosting, set environment variable FCM_SERVICE_ACCOUNT ke path file tersebut.

function getFcmServiceAccountPath(): string {
    $env = getenv('FCM_SERVICE_ACCOUNT');
    if (is_string($env) && trim($env) !== '') {
        return trim($env);
    }
    return 'C:/laragon/secure/kendis-firebase.json';
}
