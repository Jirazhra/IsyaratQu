<?php

declare(strict_types=1);

/*
|--------------------------------------------------------------------------
| Authentication Configuration
|--------------------------------------------------------------------------
| Pengaturan keamanan autentikasi IsyaratQu.
*/

// Mengambil masa berlaku token dari environment.
$tokenTtl = filter_var(
    $_ENV['AUTH_TOKEN_TTL_MINUTES'] ?? '21600',
    FILTER_VALIDATE_INT
);

// Memastikan masa berlaku token berada dalam batas aman.
if (
    $tokenTtl === false ||
    $tokenTtl < 5 ||
    $tokenTtl > 43200
) {
    throw new RuntimeException(
        'Konfigurasi masa berlaku token tidak valid.'
    );
}

return [
    'token_ttl_minutes' => $tokenTtl,
    'token_bytes' => 32,
    'token_hash_algorithm' => 'sha256',
];