<?php

declare(strict_types=1);

use IsyaratQu\Services\AuthService;

require dirname(__DIR__) . '/vendor/autoload.php';

$pdo = require dirname(__DIR__) . '/config/database.php';
$config = require dirname(__DIR__) . '/config/auth.php';

$exitCode = 0;

try {
    // Memastikan konfigurasi token menggunakan 15 hari.
    if (($config['token_ttl_minutes'] ?? null) !== 21600) {
        throw new RuntimeException('Masa berlaku token bukan 15 hari.');
    }

    // Memulai transaksi agar data pengujian dapat dibatalkan.
    $pdo->beginTransaction();

    // Mengambil ID role learner.
    $roleQuery = $pdo->prepare(
        "SELECT id FROM roles WHERE name = 'learner' LIMIT 1"
    );
    $roleQuery->execute();

    $roleId = $roleQuery->fetchColumn();

    if ($roleId === false) {
        throw new RuntimeException('Role learner tidak ditemukan.');
    }

    // Membuat akun sementara khusus pengujian.
    $username = 'test_auth_' . bin2hex(random_bytes(6));

    $insertUser = $pdo->prepare(
        "INSERT INTO users (
            username,
            password_hash,
            display_name,
            account_status
        ) VALUES (
            :username,
            :password_hash,
            :display_name,
            'active'
        )"
    );

    $insertUser->execute([
        'username' => $username,
        'password_hash' => password_hash(
            'IsyaratQu-Test-Only-2026!',
            PASSWORD_DEFAULT
        ),
        'display_name' => 'Pengguna Pengujian',
    ]);

    $userId = (int) $pdo->lastInsertId();

    // Memberikan role learner kepada akun sementara.
    $insertRole = $pdo->prepare(
        'INSERT INTO user_roles (user_id, role_id)
         VALUES (:user_id, :role_id)'
    );

    $insertRole->execute([
        'user_id' => $userId,
        'role_id' => $roleId,
    ]);

    $authService = new AuthService($pdo, $config);

    // TEST 1: Membuat token.
    $issued = $authService->issueToken(
        $userId,
        '127.0.0.1',
        'IsyaratQu AuthService Test'
    );

    $token = $issued['access_token'] ?? '';

    if (!is_string($token) ||
        !preg_match('/^[a-f0-9]{64}$/D', $token)) {
        throw new RuntimeException('Format token tidak valid.');
    }

    echo "[PASS] Pembuatan token berhasil.\n";

    // Memastikan database hanya menyimpan hash token.
    $hashQuery = $pdo->prepare(
        'SELECT token_hash FROM user_tokens
         WHERE user_id = :user_id
         ORDER BY id DESC LIMIT 1'
    );

    $hashQuery->execute(['user_id' => $userId]);
    $storedHash = $hashQuery->fetchColumn();

    if (
        !is_string($storedHash) ||
        !hash_equals(hash('sha256', $token), $storedHash)
    ) {
        throw new RuntimeException('Penyimpanan hash token gagal.');
    }

    echo "[PASS] Token tersimpan dalam bentuk SHA-256.\n";

    // TEST 2: Memverifikasi token.
    $authenticated = $authService->authenticateToken($token);

    if (
        !is_array($authenticated) ||
        $authenticated['id'] !== $userId ||
        !in_array('learner', $authenticated['roles'], true)
    ) {
        throw new RuntimeException('Verifikasi token gagal.');
    }

    echo "[PASS] Verifikasi token dan role berhasil.\n";

    // Memastikan token acak yang tidak terdaftar ditolak.
    $invalidToken = bin2hex(random_bytes(32));

    if ($authService->authenticateToken($invalidToken) !== null) {
        throw new RuntimeException('Token tidak valid diterima.');
    }

    echo "[PASS] Token tidak valid berhasil ditolak.\n";

    // TEST 3: Mencabut token.
    if (!$authService->revokeToken($token)) {
        throw new RuntimeException('Pencabutan token gagal.');
    }

    echo "[PASS] Pencabutan token berhasil.\n";

    // Memastikan token yang dicabut tidak bisa digunakan lagi.
    if ($authService->authenticateToken($token) !== null) {
        throw new RuntimeException('Token yang dicabut masih aktif.');
    }

    echo "[PASS] Token yang dicabut tidak dapat digunakan.\n";

    // Memastikan token tidak dapat dicabut ulang.
    if ($authService->revokeToken($token)) {
        throw new RuntimeException('Token berhasil dicabut lebih dari sekali.');
    }

    echo "[PASS] Pencabutan token ulang ditolak.\n";

    echo "\nSEMUA PENGUJIAN AUTH SERVICE BERHASIL!\n";

} catch (Throwable $exception) {
    $exitCode = 1;

    fwrite(
        STDERR,
        "\nPENGUJIAN GAGAL: " . $exception->getMessage() . "\n"
    );

} finally {
    // Membatalkan seluruh data sementara setelah pengujian.
    if ($pdo->inTransaction()) {
        $pdo->rollBack();
        echo "Data pengujian berhasil dibersihkan melalui rollback.\n";
    }
}

exit($exitCode);