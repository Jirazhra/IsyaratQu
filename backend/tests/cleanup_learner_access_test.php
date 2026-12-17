<?php

declare(strict_types=1);

require dirname(__DIR__) . '/vendor/autoload.php';

$pdo = require dirname(__DIR__) . '/config/database.php';

// Identitas akun yang secara khusus akan dihapus.
$expectedId = 9;
$expectedUsername = 'learner_access_20261212143223';
$expectedName = 'Learner Uji Akses';

try {

    $pdo->beginTransaction();

    // Mengunci dan memeriksa identitas akun.
    $accountQuery = $pdo->prepare(
        "SELECT id, username, display_name, account_status
         FROM users
         WHERE id = ?
         FOR UPDATE"
    );

    $accountQuery->execute([$expectedId]);

    $account = $accountQuery->fetch(PDO::FETCH_ASSOC);

    if (
        !$account ||
        $account['username'] !== $expectedUsername ||
        $account['display_name'] !== $expectedName ||
        $account['account_status'] !== 'active'
    ) {
        throw new RuntimeException(
            'Identitas akun tidak sesuai. Penghapusan dibatalkan.'
        );
    }

    // Memastikan akun hanya memiliki role Learner.
    $roleQuery = $pdo->prepare(
        "SELECT r.name
         FROM user_roles ur
         INNER JOIN roles r ON r.id = ur.role_id
         WHERE ur.user_id = ?
         ORDER BY r.name"
    );

    $roleQuery->execute([$expectedId]);

    $roles = $roleQuery->fetchAll(PDO::FETCH_COLUMN);

    if ($roles !== ['learner']) {
        throw new RuntimeException(
            'Role akun tidak sesuai. Penghapusan dibatalkan.'
        );
    }

    echo "Identitas akun: BERHASIL\n";
    echo "Perlindungan role Learner: BERHASIL\n";

    // Memeriksa seluruh foreign key yang merujuk ke users.
    $dependencyQuery = $pdo->query(
        "SELECT
            k.TABLE_NAME,
            k.COLUMN_NAME,
            r.DELETE_RULE
         FROM information_schema.KEY_COLUMN_USAGE k
         INNER JOIN information_schema.REFERENTIAL_CONSTRAINTS r
            ON r.CONSTRAINT_SCHEMA = k.CONSTRAINT_SCHEMA
            AND r.TABLE_NAME = k.TABLE_NAME
            AND r.CONSTRAINT_NAME = k.CONSTRAINT_NAME
         WHERE k.CONSTRAINT_SCHEMA = DATABASE()
           AND k.REFERENCED_TABLE_NAME = 'users'
           AND k.REFERENCED_COLUMN_NAME = 'id'
         ORDER BY k.TABLE_NAME, k.COLUMN_NAME"
    );

    $dependencies = $dependencyQuery->fetchAll(PDO::FETCH_ASSOC);

    $cascadeCounts = [];

    foreach ($dependencies as $dependency) {

        $table = $dependency['TABLE_NAME'];
        $column = $dependency['COLUMN_NAME'];
        $deleteRule = strtoupper($dependency['DELETE_RULE']);

        // Memastikan nama tabel dan kolom valid.
        if (
            !preg_match('/^[A-Za-z0-9_]+$/D', $table) ||
            !preg_match('/^[A-Za-z0-9_]+$/D', $column)
        ) {
            throw new RuntimeException(
                'Identitas tabel atau kolom tidak valid.'
            );
        }

        $countQuery = $pdo->prepare(
            "SELECT COUNT(*) FROM `$table` WHERE `$column` = ?"
        );

        $countQuery->execute([$expectedId]);

        $count = (int) $countQuery->fetchColumn();

        echo "[PERIKSA] $table: $count data\n";

        // Data dengan RESTRICT harus kosong.
        if ($count > 0 && $deleteRule !== 'CASCADE') {
            throw new RuntimeException(
                "Penghapusan dibatalkan. $table masih memiliki data terkait."
            );
        }

        if ($deleteRule === 'CASCADE') {
            $cascadeCounts[$table] = $count;
        }
    }

    // Memastikan Admin utama tetap tersedia.
    $adminCheck = $pdo->prepare(
        "SELECT COUNT(*)
         FROM users
         WHERE id = 5 AND username = 'admin'"
    );

    $adminCheck->execute();

    if ((int) $adminCheck->fetchColumn() !== 1) {
        throw new RuntimeException(
            'Admin utama tidak ditemukan. Penghapusan dibatalkan.'
        );
    }

    // Menghapus hanya akun pengujian yang sudah diverifikasi.
    $deleteQuery = $pdo->prepare(
        "DELETE FROM users
         WHERE id = ? AND username = ?"
    );

    $deleteQuery->execute([
        $expectedId,
        $expectedUsername,
    ]);

    if ($deleteQuery->rowCount() !== 1) {
        throw new RuntimeException(
            'Jumlah akun yang dihapus tidak sesuai.'
        );
    }

    // Memverifikasi seluruh relasi setelah CASCADE.
    foreach ($dependencies as $dependency) {

        $table = $dependency['TABLE_NAME'];
        $column = $dependency['COLUMN_NAME'];

        $verifyQuery = $pdo->prepare(
            "SELECT COUNT(*) FROM `$table` WHERE `$column` = ?"
        );

        $verifyQuery->execute([$expectedId]);

        if ((int) $verifyQuery->fetchColumn() !== 0) {
            throw new RuntimeException(
                "Verifikasi penghapusan $table gagal."
            );
        }
    }

    // Memastikan Admin tetap tersedia.
    $adminCheck->execute();

    if ((int) $adminCheck->fetchColumn() !== 1) {
        throw new RuntimeException(
            'Verifikasi Admin utama gagal.'
        );
    }

    $pdo->commit();

    echo "\n====================================\n";
    echo " CLEANUP LEARNER BERHASIL\n";
    echo "====================================\n";

    echo "Akun dihapus: 1\n";

    foreach ($cascadeCounts as $table => $count) {
        echo "$table melalui CASCADE: $count\n";
    }

    echo "Admin ID 5: tetap tersedia\n";
    echo "Verifikasi seluruh relasi: BERHASIL\n";

    echo "\nPEMBERSIHAN DATABASE SELESAI!\n";

} catch (Throwable $exception) {

    if ($pdo->inTransaction()) {
        $pdo->rollBack();
    }

    echo "\nPEMBERSIHAN DIBATALKAN!\n";
    echo "Alasan: " . $exception->getMessage() . "\n";

    exit(1);
}