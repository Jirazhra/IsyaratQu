<?php

declare(strict_types=1);

// Skrip ini hanya boleh dijalankan melalui terminal.
if (PHP_SAPI !== 'cli') {
    exit("Akses ditolak.\n");
}

// Mengambil data dari environment sementara.
$username = trim(
    (string) getenv('ISYARATQU_ADMIN_USERNAME')
);

$displayName = trim(
    (string) getenv('ISYARATQU_ADMIN_DISPLAY_NAME')
);

$password = (string) getenv('ISYARATQU_ADMIN_PASSWORD');

// Memastikan seluruh data tersedia.
if (
    $username === '' ||
    $displayName === '' ||
    $password === ''
) {
    exit("Data Admin belum lengkap.\n");
}

// Validasi username.
if (!preg_match('/\A[A-Za-z0-9._-]{3,50}\z/', $username)) {
    exit("Username harus 3-50 karakter dan hanya boleh menggunakan huruf, angka, titik, garis bawah, atau tanda hubung.\n");
}

// Validasi nama tampilan.
if (strlen($displayName) > 400) {
    exit("Nama tampilan terlalu panjang.\n");
}

// Memastikan password memiliki minimal 12 karakter.
if (strlen($password) < 8) {
    exit("Password minimal 8 karakter.\n");
}

require dirname(__DIR__) . '/vendor/autoload.php';

// Mengambil koneksi database.
$pdo = require dirname(__DIR__) . '/config/database.php';

try {

    // Memulai transaksi database.
    $pdo->beginTransaction();

    // Memastikan role admin tersedia.
    $roleQuery = $pdo->prepare(
        "SELECT id
         FROM roles
         WHERE name = :name
         LIMIT 1
         FOR UPDATE"
    );

    $roleQuery->execute([
        'name' => 'admin',
    ]);

    $roleId = $roleQuery->fetchColumn();

    if ($roleId === false) {
        throw new RuntimeException(
            'Role admin tidak ditemukan.'
        );
    }

    // Mencegah pembuatan Admin bootstrap kedua.
    $adminCountQuery = $pdo->query(
        "SELECT COUNT(DISTINCT ur.user_id)
         FROM user_roles ur
         INNER JOIN roles r ON r.id = ur.role_id
         WHERE r.name = 'admin'"
    );

    if ((int) $adminCountQuery->fetchColumn() > 0) {
        throw new RuntimeException(
            'Admin sudah tersedia. Pembuatan Admin pertama ditolak.'
        );
    }

    // Memastikan username belum digunakan.
    $usernameQuery = $pdo->prepare(
        'SELECT id FROM users WHERE username = :username LIMIT 1'
    );

    $usernameQuery->execute([
        'username' => $username,
    ]);

    if ($usernameQuery->fetchColumn() !== false) {
        throw new RuntimeException(
            'Username sudah digunakan.'
        );
    }

    // Mengamankan password menggunakan hash.
    $passwordHash = password_hash(
        $password,
        PASSWORD_DEFAULT
    );

    if ($passwordHash === false) {
        throw new RuntimeException(
            'Password gagal diproses.'
        );
    }

    // Membuat akun Admin dengan status aktif.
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
        'password_hash' => $passwordHash,
        'display_name' => $displayName,
    ]);

    $userId = (int) $pdo->lastInsertId();

    // Memberikan role admin kepada akun.
    $insertRole = $pdo->prepare(
        'INSERT INTO user_roles (user_id, role_id)
         VALUES (:user_id, :role_id)'
    );

    $insertRole->execute([
        'user_id' => $userId,
        'role_id' => $roleId,
    ]);

    // Menyimpan seluruh perubahan.
    $pdo->commit();

    echo "\n====================================\n";
    echo " ADMIN ISYARATQU BERHASIL DIBUAT\n";
    echo "====================================\n";
    echo "User ID : {$userId}\n";
    echo "Username: {$username}\n";
    echo "Nama    : {$displayName}\n";
    echo "Role    : admin\n";
    echo "Status  : active\n";
    echo "Password: tersimpan dalam bentuk hash\n";

} catch (Throwable $exception) {

    // Membatalkan perubahan jika terjadi kesalahan.
    if ($pdo->inTransaction()) {
        $pdo->rollBack();
    }

    fwrite(
        STDERR,
        "\nPEMBUATAN ADMIN GAGAL: " .
        $exception->getMessage() . "\n"
    );

    exit(1);
}