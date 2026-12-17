<?php

declare(strict_types=1);

require dirname(__DIR__) . '/vendor/autoload.php';

// Menggunakan koneksi database.
$pdo = require dirname(__DIR__) . '/config/database.php';

// Hanya dua akun ini yang boleh dihapus.
$expectedAccounts = [
    6 => 'learner_test_1212141436',
    8 => 'test_role_141713',
];

// Tabel yang menggunakan foreign key RESTRICT.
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
    $pdo->beginTransaction();

    // Mengunci akun yang akan dihapus.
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
        $foundAccounts[(int) $account['id']] =
            $account['username'];
    }

    // Memastikan identitas akun cocok.
    if ($foundAccounts !== $expectedAccounts) {
        throw new RuntimeException(
            'Identitas akun tidak cocok. Penghapusan dibatalkan.'
        );
    }

    // Melindungi akun Admin utama.
    $adminQuery = $pdo->prepare(
        "SELECT id, username, account_status
         FROM users
         WHERE id = 5
         FOR UPDATE"
    );

    $adminQuery->execute();
    $admin = $adminQuery->fetch(PDO::FETCH_ASSOC);

    if (
        !$admin ||
        $admin['username'] !== 'admin' ||
        $admin['account_status'] !== 'active'
    ) {
        throw new RuntimeException(
            'Admin utama tidak sesuai. Penghapusan dibatalkan.'
        );
    }

    echo "Identitas akun pengujian: BERHASIL\n";
    echo "Perlindungan Admin ID 5: BERHASIL\n";

    // Memastikan tidak ada data yang terhubung.
    foreach ($restrictedTables as $dependency) {
        $table = $dependency['table'];
        $column = $dependency['column'];

        $check = $pdo->prepare(
            "SELECT COUNT(*)
             FROM `$table`
             WHERE `$column` IN ($placeholders)"
        );

        $check->execute($ids);
        $count = (int) $check->fetchColumn();

        if ($count > 0) {
            throw new RuntimeException(
                "$table masih memiliki $count data terkait."
            );
        }

        echo "[AMAN] $table: 0 data\n";
    }

    // Menghitung relasi yang dihapus melalui CASCADE.
    $cascadeCounts = [];

    foreach (['user_roles', 'user_tokens'] as $table) {
        $check = $pdo->prepare(
            "SELECT COUNT(*)
             FROM `$table`
             WHERE user_id IN ($placeholders)"
        );

        $check->execute($ids);

        $cascadeCounts[$table] =
            (int) $check->fetchColumn();
    }

    // Menghapus hanya berdasarkan pasangan ID dan username.
    $conditions = [];
    $parameters = [];

    foreach ($expectedAccounts as $id => $username) {
        $conditions[] = '(id = ? AND username = ?)';
        $parameters[] = $id;
        $parameters[] = $username;
    }

    $delete = $pdo->prepare(
        'DELETE FROM users WHERE ' .
        implode(' OR ', $conditions)
    );

    $delete->execute($parameters);

    if ($delete->rowCount() !== 2) {
        throw new RuntimeException(
            'Jumlah akun yang dihapus tidak sesuai.'
        );
    }

    // Memastikan akun pengujian sudah tidak ada.
    $verify = $pdo->prepare(
        "SELECT COUNT(*)
         FROM users
         WHERE id IN ($placeholders)"
    );

    $verify->execute($ids);

    if ((int) $verify->fetchColumn() !== 0) {
        throw new RuntimeException(
            'Akun pengujian masih ditemukan.'
        );
    }

    // Memastikan Admin masih utuh.
    $adminCheck = $pdo->prepare(
        "SELECT COUNT(*)
         FROM users u
         INNER JOIN user_roles ur ON ur.user_id = u.id
         INNER JOIN roles r ON r.id = ur.role_id
         WHERE u.id = 5
           AND u.username = 'admin'
           AND u.account_status = 'active'
           AND r.name = 'admin'"
    );

    $adminCheck->execute();

    if ((int) $adminCheck->fetchColumn() !== 1) {
        throw new RuntimeException(
            'Verifikasi Admin gagal.'
        );
    }

    // Memastikan relasi CASCADE sudah bersih.
    foreach (['user_roles', 'user_tokens'] as $table) {
        $check = $pdo->prepare(
            "SELECT COUNT(*)
             FROM `$table`
             WHERE user_id IN ($placeholders)"
        );

        $check->execute($ids);

        if ((int) $check->fetchColumn() !== 0) {
            throw new RuntimeException(
                "Verifikasi $table gagal."
            );
        }
    }

    // Menyimpan perubahan.
    $pdo->commit();

    echo "\n====================================\n";
    echo " CLEANUP REGISTRASI BERHASIL\n";
    echo "====================================\n";

    echo "Akun dihapus: 2\n";

    foreach ($cascadeCounts as $table => $count) {
        echo "$table melalui CASCADE: $count\n";
    }

    echo "Admin ID 5: tetap aktif\n";
    echo "Verifikasi akun pengujian: 0 tersisa\n";
    echo "\nPEMBERSIHAN SELESAI!\n";

} catch (Throwable $exception) {

    if ($pdo->inTransaction()) {
        $pdo->rollBack();
    }

    echo "\nPEMBERSIHAN DIBATALKAN!\n";
    echo $exception->getMessage() . "\n";

    exit(1);
}