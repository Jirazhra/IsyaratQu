<?php

declare(strict_types=1);

$backendRoot = dirname(__DIR__);

// Memuat Composer dan konfigurasi environment.
require_once $backendRoot . '/vendor/autoload.php';

\Dotenv\Dotenv::createImmutable($backendRoot)->safeLoad();

// Mengambil konfigurasi database.
$dbConnection = $_ENV['DB_CONNECTION'] ?? 'mysql';
$dbHost = $_ENV['DB_HOST'] ?? '127.0.0.1';
$dbPort = filter_var($_ENV['DB_PORT'] ?? '3306', FILTER_VALIDATE_INT);
$dbName = $_ENV['DB_DATABASE'] ?? '';
$dbUsername = $_ENV['DB_USERNAME'] ?? '';
$dbPassword = $_ENV['DB_PASSWORD'] ?? '';
$dbCharset = $_ENV['DB_CHARSET'] ?? 'utf8mb4';

// Memvalidasi konfigurasi sebelum membuat koneksi.
if ($dbConnection !== 'mysql') {
    throw new RuntimeException('Driver database harus mysql.');
}

if (
    !is_string($dbHost) ||
    !preg_match('/^[A-Za-z0-9_.-]+$/D', $dbHost)
) {
    throw new RuntimeException('Host database tidak valid.');
}

if (
    $dbPort === false ||
    $dbPort < 1 ||
    $dbPort > 65535
) {
    throw new RuntimeException('Port database tidak valid.');
}

if (
    !preg_match('/^[A-Za-z0-9_]+$/D', $dbName) ||
    !preg_match('/^[A-Za-z0-9_]+$/D', $dbCharset) ||
    $dbUsername === ''
) {
    throw new RuntimeException('Konfigurasi database tidak lengkap.');
}

// Membuat alamat koneksi MySQL.
$dsn = sprintf(
    'mysql:host=%s;port=%d;dbname=%s;charset=%s',
    $dbHost,
    $dbPort,
    $dbName,
    $dbCharset
);

// Mengatur keamanan dan perilaku PDO.
$options = [
    PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
    PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
    PDO::ATTR_EMULATE_PREPARES => false,
    PDO::ATTR_STRINGIFY_FETCHES => false,
];

// Mengembalikan koneksi PDO untuk digunakan aplikasi.
return new PDO(
    $dsn,
    $dbUsername,
    $dbPassword,
    $options
);