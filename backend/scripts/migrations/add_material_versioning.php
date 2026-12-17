<?php

declare(strict_types=1);

// Memuat koneksi database PDO.
$pdo = require dirname(__DIR__, 2) . '/config/database.php';

// Memeriksa engine kedua tabel.
$engineQuery = $pdo->query(
    "SELECT TABLE_NAME, ENGINE
     FROM information_schema.TABLES
     WHERE TABLE_SCHEMA = DATABASE()
     AND TABLE_NAME IN ('materials', 'material_reviews')"
);

$engines = $engineQuery->fetchAll();

if (count($engines) !== 2) {
    throw new RuntimeException(
        'Tabel materials atau material_reviews tidak ditemukan.'
    );
}

foreach ($engines as $table) {
    if ($table['ENGINE'] !== 'InnoDB') {
        throw new RuntimeException(
            "Tabel {$table['TABLE_NAME']} harus menggunakan InnoDB."
        );
    }
}

// Memeriksa keberadaan kolom.
$columnExists = static function (
    string $table,
    string $column
) use ($pdo): bool {

    $query = $pdo->prepare(
        "SELECT COUNT(*)
         FROM information_schema.COLUMNS
         WHERE TABLE_SCHEMA = DATABASE()
         AND TABLE_NAME = :table
         AND COLUMN_NAME = :column"
    );

    $query->execute([
        'table' => $table,
        'column' => $column,
    ]);

    return (int) $query->fetchColumn() > 0;
};

// Memeriksa definisi kolom yang sudah tersedia.
$verifyColumn = static function (
    string $table,
    string $column,
    string $default
) use ($pdo): void {

    $query = $pdo->prepare(
        "SELECT COLUMN_TYPE, IS_NULLABLE, COLUMN_DEFAULT
         FROM information_schema.COLUMNS
         WHERE TABLE_SCHEMA = DATABASE()
         AND TABLE_NAME = :table
         AND COLUMN_NAME = :column"
    );

    $query->execute([
        'table' => $table,
        'column' => $column,
    ]);

    $definition = $query->fetch();

    if (
        !$definition ||
        $definition['COLUMN_TYPE'] !== 'int unsigned' ||
        $definition['IS_NULLABLE'] !== 'NO' ||
        (string) $definition['COLUMN_DEFAULT'] !== $default
    ) {
        throw new RuntimeException(
            "Definisi kolom $table.$column tidak sesuai."
        );
    }
};

try {

    echo "=== MIGRASI VERSIONING MATERI ===\n";

    // Menambahkan versi konten materi.
    if (!$columnExists('materials', 'content_version')) {

        $pdo->exec(
            "ALTER TABLE materials
             ADD COLUMN content_version
             INT UNSIGNED NOT NULL DEFAULT 1
             AFTER publication_status"
        );

        echo "[BERHASIL] materials.content_version ditambahkan.\n";

    } else {
        echo "[SKIP] materials.content_version sudah tersedia.\n";
    }

    $verifyColumn(
        'materials',
        'content_version',
        '1'
    );

    // Menambahkan versi yang diperiksa.
    if (!$columnExists('material_reviews', 'reviewed_version')) {

        $pdo->exec(
            "ALTER TABLE material_reviews
             ADD COLUMN reviewed_version
             INT UNSIGNED NOT NULL DEFAULT 0
             AFTER review_status"
        );

        echo "[BERHASIL] material_reviews.reviewed_version ditambahkan.\n";

    } else {
        echo "[SKIP] material_reviews.reviewed_version sudah tersedia.\n";
    }

    $verifyColumn(
        'material_reviews',
        'reviewed_version',
        '0'
    );

    // Memeriksa jumlah data setelah migrasi.
    $materialCount = (int) $pdo
        ->query("SELECT COUNT(*) FROM materials")
        ->fetchColumn();

    $reviewCount = (int) $pdo
        ->query("SELECT COUNT(*) FROM material_reviews")
        ->fetchColumn();

    echo "\n====================================\n";
    echo " MIGRASI VERSIONING BERHASIL\n";
    echo "====================================\n";

    echo "materials.content_version = INT UNSIGNED DEFAULT 1\n";
    echo "material_reviews.reviewed_version = INT UNSIGNED DEFAULT 0\n";

    echo "Total materi: $materialCount\n";
    echo "Total review: $reviewCount\n";

    echo "\nVerifikasi definisi kolom: BERHASIL\n";

} catch (Throwable $exception) {

    echo "\nMIGRASI GAGAL!\n";
    echo "Alasan: " . $exception->getMessage() . "\n";

    exit(1);
}