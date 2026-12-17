<?php

declare(strict_types=1);

// Header standar respons API.
header('Content-Type: application/json; charset=utf-8');
header('X-Content-Type-Options: nosniff');
header('Cache-Control: no-store');

$backendRoot = dirname(__DIR__);

// Mengambil metode HTTP dan alamat endpoint.
$method = strtoupper($_SERVER['REQUEST_METHOD'] ?? 'GET');
$path = parse_url($_SERVER['REQUEST_URI'] ?? '/', PHP_URL_PATH);

if (!is_string($path)) {
    $path = '/';
}

$allowedOrigin = 'http://localhost:8080';
$origin = $_SERVER['HTTP_ORIGIN'] ?? '';

if ($origin === $allowedOrigin && str_starts_with($path, '/api/')) {
    header('Access-Control-Allow-Origin: ' . $allowedOrigin);
    header('Access-Control-Allow-Methods: GET, HEAD, POST, PUT, DELETE, OPTIONS');
    header('Access-Control-Allow-Headers: Content-Type, Authorization');
    header('Vary: Origin');
}

if ($method === 'OPTIONS' && str_starts_with($path, '/api/')) {
    $requestedMethod = strtoupper(
        $_SERVER['HTTP_ACCESS_CONTROL_REQUEST_METHOD'] ?? ''
    );

    if (
        $origin !== $allowedOrigin ||
        !in_array($requestedMethod, ['GET', 'HEAD', 'POST', 'PUT', 'DELETE'], true)
    ) {
        http_response_code(403);
        exit;
    }

    http_response_code(204);
    exit;
}

// Membentuk identitas endpoint.
$routeKey = $method . ' ' . $path;

// Memuat daftar route API.
$routes = require $backendRoot . '/routes/api.php';

// Memastikan endpoint tersedia.
if (!isset($routes[$routeKey])) {
    http_response_code(404);

    echo json_encode([
        'success' => false,
        'message' => 'Endpoint tidak ditemukan.',
    ], JSON_UNESCAPED_UNICODE);

    exit;
}

try {

    // Membuat koneksi database.
    $pdo = require $backendRoot . '/config/database.php';

    // Memuat konfigurasi hak akses.
    $permissions = require $backendRoot . '/config/permissions.php';

    if (!is_array($permissions)) {
        throw new RuntimeException(
            'Konfigurasi hak akses tidak valid.'
        );
    }

    // Endpoint yang boleh diakses tanpa login.
    $publicRoutes = [
        'GET /api/health',
        'POST /api/auth/login',
        'POST /api/auth/register',
        'GET /api/material-media/stream',
        'HEAD /api/material-media/stream',
    ];

    // Menyiapkan identitas pengguna.
    $authenticatedUser = null;

    // Memeriksa autentikasi untuk endpoint privat.
    if (!in_array($routeKey, $publicRoutes, true)) {

        $authConfig = require $backendRoot . '/config/auth.php';

        $authMiddleware = new \IsyaratQu\Middleware\AuthMiddleware(
            $pdo,
            $authConfig
        );

        $authenticatedUser = $authMiddleware->authenticate();

        // Menolak token yang tidak valid.
        if ($authenticatedUser === null) {
            http_response_code(401);

            echo json_encode([
                'success' => false,
                'message' => 'Autentikasi diperlukan atau token tidak valid.',
            ], JSON_UNESCAPED_UNICODE);

            exit;
        }

        // Mengambil daftar role yang diperbolehkan.
        $allowedRoles = $permissions[$routeKey] ?? null;

        // Endpoint tanpa konfigurasi izin ditolak.
        if (
            !is_array($allowedRoles) ||
            empty($allowedRoles)
        ) {
            http_response_code(403);

            echo json_encode([
                'success' => false,
                'message' => 'Hak akses endpoint belum dikonfigurasi.',
            ], JSON_UNESCAPED_UNICODE);

            exit;
        }

        // Memeriksa hak akses pengguna.
        $roleMiddleware = new \IsyaratQu\Middleware\RoleMiddleware();

        $hasAccess = $roleMiddleware->allows(
            $authenticatedUser,
            $allowedRoles
        );

        // Menolak pengguna yang tidak memiliki hak akses.
        if (!$hasAccess) {
            http_response_code(403);

            echo json_encode([
                'success' => false,
                'message' => 'Anda tidak memiliki hak akses ke endpoint ini.',
            ], JSON_UNESCAPED_UNICODE);

            exit;
        }
    }

    // Memastikan handler endpoint dapat dijalankan.
    if (!is_callable($routes[$routeKey])) {
        throw new RuntimeException(
            'Handler endpoint tidak valid.'
        );
    }

    // Menjalankan endpoint setelah pemeriksaan keamanan.
    $response = $routes[$routeKey](
        $pdo,
        $authenticatedUser
    );

    // Menyalurkan file privat (gambar/video) setelah middleware autentikasi.
    if (isset($response['_file_response']) && is_array($response['_file_response'])) {
        $fileResponse = $response['_file_response'];
        $filePath = $fileResponse['path'] ?? null;
        $mimeType = $fileResponse['mime'] ?? 'application/octet-stream';
        $downloadName = $fileResponse['filename'] ?? 'isyaratqu-media';

        if (!is_string($filePath) || !is_file($filePath) || !is_readable($filePath)) {
            http_response_code(404);
            header('Content-Type: application/json; charset=utf-8');
            echo json_encode(['success' => false, 'message' => 'File media tidak ditemukan.']);
            exit;
        }

        $fileSize = filesize($filePath);
        if (!is_int($fileSize) || $fileSize < 0) {
            throw new RuntimeException('Ukuran file media tidak dapat dibaca.');
        }

        $range = \IsyaratQu\Support\MediaRange::resolve(
            $fileSize,
            $_SERVER['HTTP_RANGE'] ?? ''
        );
        if ($range === null) {
            http_response_code(416);
            header('Content-Range: bytes */' . $fileSize);
            header('Accept-Ranges: bytes');
            exit;
        }

        http_response_code($range['status']);
        header('Content-Type: ' . $mimeType);
        header('Content-Disposition: inline; filename="' . basename((string) $downloadName) . '"');
        header('X-Content-Type-Options: nosniff');
        header('Cache-Control: private, no-store');
        header('Accept-Ranges: bytes');
        header('Content-Length: ' . $range['length']);
        header('Referrer-Policy: no-referrer');

        if ($range['content_range'] !== null) {
            header('Content-Range: ' . $range['content_range']);
        }

        if ($method === 'HEAD') exit;

        $handle = fopen($filePath, 'rb');
        if ($handle === false) {
            throw new RuntimeException('File media gagal dibuka.');
        }
        if ($range['start'] > 0) {
            fseek($handle, $range['start']);
        }

        $remaining = $range['length'];
        while ($remaining > 0 && !feof($handle)) {
            $chunk = fread($handle, min(8192, $remaining));
            if ($chunk === false || $chunk === '') {
                break;
            }
            echo $chunk;
            $remaining -= strlen($chunk);
        }
        fclose($handle);
        exit;
    }

    // Mengambil HTTP status respons.
    $statusCode = $response['_http_status'] ?? 200;

    unset($response['_http_status']);

    if (
        !is_int($statusCode) ||
        $statusCode < 200 ||
        $statusCode > 599
    ) {
        throw new RuntimeException(
            'HTTP status respons tidak valid.'
        );
    }

    http_response_code($statusCode);

    echo json_encode(
        $response,
        JSON_UNESCAPED_UNICODE |
        JSON_UNESCAPED_SLASHES |
        JSON_INVALID_UTF8_SUBSTITUTE
    );

} catch (Throwable $exception) {

    // Menyimpan detail kesalahan di log server.
    error_log($exception->__toString());

    http_response_code(500);

    echo json_encode([
        'success' => false,
        'message' => 'Terjadi kesalahan pada server.',
    ], JSON_UNESCAPED_UNICODE);
}
