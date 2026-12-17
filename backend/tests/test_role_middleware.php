<?php

declare(strict_types=1);

require dirname(__DIR__) . '/vendor/autoload.php';

use IsyaratQu\Middleware\RoleMiddleware;

// Membuat objek RoleMiddleware.
$middleware = new RoleMiddleware();

// Menyiapkan skenario pengujian.
$tests = [
    [
        'Admin mengakses endpoint Admin',
        ['roles' => ['admin']],
        ['admin'],
        true,
    ],
    [
        'Learner mengakses endpoint Learner',
        ['roles' => ['learner']],
        ['learner'],
        true,
    ],
    [
        'Learner ditolak dari endpoint Admin',
        ['roles' => ['learner']],
        ['admin'],
        false,
    ],
    [
        'Admin ditolak dari endpoint Learner',
        ['roles' => ['admin']],
        ['learner'],
        false,
    ],
    [
        'Pengguna dengan beberapa role',
        ['roles' => ['learner', 'admin']],
        ['admin'],
        true,
    ],
    [
        'Pengguna tanpa role',
        ['roles' => []],
        ['admin'],
        false,
    ],
    [
        'Endpoint tanpa role yang diizinkan',
        ['roles' => ['admin']],
        [],
        false,
    ],
    [
        'Role pengguna tidak valid',
        ['roles' => [123, null]],
        ['admin'],
        false,
    ],
];

// Menjalankan seluruh pengujian.
$passed = 0;
$failed = 0;

echo "====================================\n";
echo "    ISYARATQU ROLE MIDDLEWARE TEST  \n";
echo "====================================\n\n";

foreach ($tests as $test) {
    [$name, $user, $allowedRoles, $expected] = $test;

    $actual = $middleware->allows(
        $user,
        $allowedRoles
    );

    if ($actual === $expected) {
        echo "[PASS] {$name}\n";
        $passed++;
    } else {
        echo "[FAIL] {$name}\n";
        $failed++;
    }
}

echo "\n====================================\n";
echo "Total pengujian : " . count($tests) . "\n";
echo "Berhasil        : {$passed}\n";
echo "Gagal           : {$failed}\n";
echo "====================================\n";

if ($failed > 0) {
    exit(1);
}

echo "\nSEMUA PENGUJIAN ROLE MIDDLEWARE BERHASIL!\n";