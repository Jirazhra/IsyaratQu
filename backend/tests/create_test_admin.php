<?php

declare(strict_types=1);

require dirname(__DIR__) . '/vendor/autoload.php';

// Membuat koneksi database.
$pdo = require dirname(__DIR__) . '/config/database.php';

// Memeriksa role Admin.
$roleQuery = $pdo->prepare(
    "SELECT id FROM roles WHERE name = 'admin' LIMIT 1"
);

$roleQuery->execute();

$roleId = $roleQuery->fetchColumn();

if ($roleId === false) {
    throw new RuntimeException('Role admin tidak ditemukan.');
}

// Membuat username khusus pengujian.
$username = 'test_admin_role_' . bin2hex(random_bytes(4));

$password = 'IsyaratQu-Admin-Test-2026!';

try {
    $pdo->beginTransaction();

    // Membuat akun Admin.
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
            $password,
            PASSWORD_DEFAULT
        ),
        'display_name' => 'Admin Pengujian IsyaratQu',
    ]);

    $userId = (int) $pdo->lastInsertId();

    // Memberikan role Admin.
    $insertRole = $pdo->prepare(
        'INSERT INTO user_roles (user_id, role_id)
         VALUES (:user_id, :role_id)'
    );

    $insertRole->execute([
        'user_id' => $userId,
        'role_id' => $roleId,
    ]);

    $pdo->commit();

    echo "AKUN ADMIN PENGUJIAN BERHASIL DIBUAT!\n";
    echo "Username : {$username}\n";
    echo "Password : {$password}\n";
    echo "Role     : admin\n";

} catch (Throwable $exception) {

    if ($pdo->inTransaction()) {
        $pdo->rollBack();
    }

    throw $exception;
}