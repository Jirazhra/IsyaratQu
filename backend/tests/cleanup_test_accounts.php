<?php

declare(strict_types=1);

require dirname(__DIR__) . '/vendor/autoload.php';

// Menggunakan koneksi database PDO.
$pdo = require dirname(__DIR__) . '/config/database.php';

// Daftar akun dummy yang secara khusus akan dihapus.
$expectedAccounts = [
    2 => 'test_login_8de34459',
    3 => 'test_inactive_951d03f9',
    4 => 'test_admin_role_f98c2738',
];

// Seluruh tabel yang menggunakan foreign key RESTRICT.
$restrictedTables = [
    ['table' => 'admin_activity_logs', 'column' => 'admin_id'],
    ['table' => 'material_reviews', 'column' => 'reviewer_id'],
    ['table' => 'materials', 'column' => 'created_by'],
    ['table' => 'practice_sessions', 'column' => 'user_id'],
    ['table' => 'quiz_attempts', 'column' => 'user_id'],
    ['table' => 'quizzes', 'column' => 'created_by'],
    ['table' => 'user_material_progress', 'column' => 'user_id'],
];

$ids = array_keys($expectedAccounts);

try {

    // Memulai transaksi agar perubahan dapat dibatalkan.
    $pdo->beginTransaction();

    // Mengunci dan memeriksa akun yang akan dihapus.
    $placeholders = implode(
        ', ',
        array_fill(0, count($ids), '?')
    );

    $accountQuery = $pdo->prepare(
        "SELECT id, username
         FROM users
         WHERE id IN ($placeholders)
         ORDER BY id
         FOR UPDATE"
    );

    $accountQuery->execute($ids);

    $foundAccounts = [];

    foreach ($accountQuery->fetchAll() as $account) {
        $foundAccounts[(int) $account['id']] = $account['username'];
    }

    // Memastikan identitas ketiga akun benar-benar cocok.
    if ($foundAccounts !== $expectedAccounts) {
        throw new RuntimeException(
            'Identitas akun tidak sesuai. Penghapusan dibatalkan.'
        );
    }

    echo "Pemeriksaan identitas akun: BERHASIL\n";

    // Memastikan tidak ada data yang menghalangi penghapusan.
    foreach ($restrictedTables as $dependency) {

        $table = $dependency['table'];
        $column = $dependency['column'];

        $checkQuery = $pdo->prepare(
            "SELECT COUNT(*)
             FROM `$table`
             WHERE `$column` IN ($placeholders)"
        );

        $checkQuery->execute($ids);

        $total = (int) $checkQuery->fetchColumn();

        if ($total > 0) {
            throw new RuntimeException(
                "Penghapusan dibatalkan. Tabel $table masih memiliki $total data terkait."
            );
        }

        echo "[AMAN] $table: 0 data terkait\n";
    }

    // Menghitung relasi yang akan dihapus melalui CASCADE.
    $cascadeCounts = [];

    foreach (['user_roles', 'user_tokens'] as $table) {

        $query = $pdo->prepare(
            "SELECT COUNT(*)
             FROM `$table`
             WHERE user_id IN ($placeholders)"
        );

        $query->execute($ids);

        $cascadeCounts[$table] = (int) $query->fetchColumn();
    }

    // Menyusun kondisi penghapusan berdasarkan ID dan username.
    $conditions = [];
    $deleteParameters = [];

    foreach ($expectedAccounts as $id => $username) {

        $conditions[] = '(id = ? AND username = ?)';

        $deleteParameters[] = $id;
        $deleteParameters[] = $username;
    }

    $deleteQuery = $pdo->prepare(
        'DELETE FROM users WHERE ' .
        implode(' OR ', $conditions)
    );

    $deleteQuery->execute($deleteParameters);

    // Memastikan tepat tiga akun berhasil dihapus.
    if ($deleteQuery->rowCount() !== 3) {
        throw new RuntimeException(
            'Jumlah akun yang dihapus tidak sesuai. Transaksi dibatalkan.'
        );
    }

    // Menyimpan seluruh perubahan.
    $pdo->commit();

    echo "\n====================================\n";
    echo " PEMBERSIHAN AKUN BERHASIL\n";
    echo "====================================\n";

    echo "Akun dihapus: 3\n";

    foreach ($cascadeCounts as $table => $count) {
        echo "$table dihapus melalui CASCADE: $count\n";
    }

    echo "\nTransaksi berhasil di-commit.\n";

} catch (Throwable $exception) {

    // Mengembalikan perubahan jika terjadi kesalahan.
    if ($pdo->inTransaction()) {
        $pdo->rollBack();
    }

    echo "\nPEMBERSIHAN DIBATALKAN!\n";
    echo "Alasan: " . $exception->getMessage() . "\n";

    exit(1);
}

// Memastikan ketiga akun tidak lagi ditemukan.
$verifyQuery = $pdo->prepare(
    "SELECT COUNT(*)
     FROM users
     WHERE id IN (2, 3, 4)"
);

$verifyQuery->execute();

$remainingUsers = (int) $verifyQuery->fetchColumn();

// Memastikan data cascade ikut terhapus.
foreach (['user_roles', 'user_tokens'] as $table) {

    $verifyCascade = $pdo->prepare(
        "SELECT COUNT(*)
         FROM `$table`
         WHERE user_id IN (2, 3, 4)"
    );

    $verifyCascade->execute();

    $remaining = (int) $verifyCascade->fetchColumn();

    if ($remaining !== 0) {
        throw new RuntimeException(
            "Verifikasi $table gagal."
        );
    }
}

if ($remainingUsers !== 0) {
    throw new RuntimeException(
        'Masih ditemukan akun pengujian.'
    );
}

echo "Verifikasi akun: 0 tersisa.\n";
echo "Verifikasi relasi dan token: 0 tersisa.\n";
echo "\nPEMBERSIHAN DATABASE SELESAI!\n";