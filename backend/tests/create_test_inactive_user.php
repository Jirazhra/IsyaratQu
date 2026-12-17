<?php

declare(strict_types=1);

require dirname(__DIR__) . '/vendor/autoload.php';

$pdo = require dirname(__DIR__) . '/config/database.php';

$roleQuery = $pdo->prepare(
    "SELECT id FROM roles WHERE name = 'learner' LIMIT 1"
);
$roleQuery->execute();

$roleId = $roleQuery->fetchColumn();

if ($roleId === false) {
    throw new RuntimeException('Role learner tidak ditemukan.');
}

$username = 'test_inactive_' . bin2hex(random_bytes(4));
$password = 'IsyaratQu-Inactive-Test-2026!';

try {
    $pdo->beginTransaction();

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
            'inactive'
        )"
    );

    $insertUser->execute([
        'username' => $username,
        'password_hash' => password_hash(
            $password,
            PASSWORD_DEFAULT
        ),
        'display_name' => 'Pengguna Nonaktif Pengujian',
    ]);

    $userId = (int) $pdo->lastInsertId();

    $insertRole = $pdo->prepare(
        'INSERT INTO user_roles (user_id, role_id)
         VALUES (:user_id, :role_id)'
    );

    $insertRole->execute([
        'user_id' => $userId,
        'role_id' => $roleId,
    ]);

    $pdo->commit();

    echo "AKUN NONAKTIF BERHASIL DIBUAT!\n";
    echo "Username : {$username}\n";
    echo "Password : {$password}\n";
    echo "Status   : inactive\n";

} catch (Throwable $exception) {

    if ($pdo->inTransaction()) {
        $pdo->rollBack();
    }

    throw $exception;
}