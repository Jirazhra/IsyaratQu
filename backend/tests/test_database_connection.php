<?php

declare(strict_types=1);

try {
    // Mengambil koneksi PDO.
    $pdo = require dirname(__DIR__) . '/config/database.php';

    // Menguji koneksi dan informasi database.
    $statement = $pdo->query(
        'SELECT DATABASE() AS database_name, VERSION() AS mysql_version'
    );

    $database = $statement->fetch();

    // Menghitung jumlah tabel dalam database.
    $tableQuery = $pdo->query(
        "SELECT COUNT(*) AS total_tables
         FROM information_schema.tables
         WHERE table_schema = DATABASE()
         AND table_type = 'BASE TABLE'"
    );

    $tableCount = $tableQuery->fetch();

    echo "====================================\n";
    echo "       ISYARATQU DATABASE TEST      \n";
    echo "====================================\n";
    echo "Status       : CONNECTED\n";
    echo "Database     : {$database['database_name']}\n";
    echo "MySQL Version: {$database['mysql_version']}\n";
    echo "Total Tables : {$tableCount['total_tables']}\n";
    echo "====================================\n";
    echo "DATABASE CONNECTION SUCCESS!\n";

} catch (Throwable $exception) {
    echo "DATABASE CONNECTION FAILED!\n";
    echo "Error: " . $exception->getMessage() . "\n";

    exit(1);
}