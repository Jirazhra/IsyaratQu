<?php

declare(strict_types=1);

namespace IsyaratQu\Middleware;

use IsyaratQu\Services\AuthService;
use PDO;

final class AuthMiddleware
{
    private readonly AuthService $authService;

    private readonly int $tokenBytes;

    public function __construct(
        PDO $pdo,
        array $config
    ) {
        // Membuat layanan untuk memverifikasi token.
        $this->authService = new AuthService(
            $pdo,
            $config
        );

        $this->tokenBytes = (int) (
            $config['token_bytes'] ?? 0
        );
    }

    /**
     * Memeriksa Bearer Token dari HTTP Request.
     *
     * Mengembalikan data pengguna jika token valid.
     * Mengembalikan null jika token tidak valid.
     */
    public function authenticate(): ?array
    {
        // Mengambil Authorization Header.
        $authorization = $this->getAuthorizationHeader();

        if ($authorization === '') {
            return null;
        }

        // Memastikan format Bearer Token benar.
        if (
            !preg_match(
                '/^Bearer\s+([a-f0-9]+)$/iD',
                $authorization,
                $matches
            )
        ) {
            return null;
        }

        // Menyamakan format token menjadi huruf kecil.
        $token = strtolower($matches[1]);

        // Memastikan panjang token sesuai konfigurasi.
        if (strlen($token) !== $this->tokenBytes * 2) {
            return null;
        }

        // Memverifikasi token melalui AuthService.
        return $this->authService->authenticateToken($token);
    }

    /**
     * Mengambil Authorization Header dari request.
     */
    private function getAuthorizationHeader(): string
    {
        $authorization = $_SERVER['HTTP_AUTHORIZATION']
            ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION']
            ?? '';

        if (is_string($authorization) && trim($authorization) !== '') {
            return trim($authorization);
        }

        // Alternatif untuk server yang tidak meneruskan
        // Authorization Header melalui $_SERVER.
        if (function_exists('getallheaders')) {
            foreach (getallheaders() as $name => $value) {
                if (
                    strtolower($name) === 'authorization' &&
                    is_string($value)
                ) {
                    return trim($value);
                }
            }
        }

        return '';
    }
}