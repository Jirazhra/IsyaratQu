<?php

declare(strict_types=1);

namespace IsyaratQu\Services;

use DateTimeImmutable;
use DateTimeZone;
use InvalidArgumentException;
use PDO;
use RuntimeException;

final class AuthService
{
    private readonly int $tokenTtlMinutes;
    private readonly int $tokenBytes;
    private readonly string $hashAlgorithm;

    public function __construct(
        private readonly PDO $pdo,
        array $config
    ) {
        $this->tokenTtlMinutes = $config['token_ttl_minutes'] ?? 0;
        $this->tokenBytes = $config['token_bytes'] ?? 0;
        $this->hashAlgorithm = $config['token_hash_algorithm'] ?? '';

        if (
            $this->tokenTtlMinutes < 5 ||
            $this->tokenTtlMinutes > 43200
        ) {
            throw new InvalidArgumentException(
                'Masa berlaku token tidak valid.'
            );
        }

        if ($this->tokenBytes < 16 || $this->tokenBytes > 64) {
            throw new InvalidArgumentException(
                'Ukuran token tidak valid.'
            );
        }

        if (
            $this->hashAlgorithm !== 'sha256' ||
            !in_array($this->hashAlgorithm, hash_algos(), true)
        ) {
            throw new InvalidArgumentException(
                'Algoritma hash token tidak valid.'
            );
        }
    }

    /**
     * Membuat token baru untuk pengguna aktif.
     */
    public function issueToken(
        int $userId,
        ?string $ipAddress = null,
        ?string $userAgent = null
    ): array {
        if ($userId <= 0) {
            throw new InvalidArgumentException('ID pengguna tidak valid.');
        }

        // Memastikan akun masih aktif.
        $userQuery = $this->pdo->prepare(
            "SELECT id FROM users
             WHERE id = :user_id
             AND account_status = 'active'
             LIMIT 1"
        );

        $userQuery->execute(['user_id' => $userId]);

        if (!$userQuery->fetch()) {
            throw new RuntimeException(
                'Akun tidak ditemukan atau tidak aktif.'
            );
        }

        // Membuat token acak yang sulit ditebak.
        $plainToken = bin2hex(random_bytes($this->tokenBytes));

        // Database hanya menyimpan hash token.
        $tokenHash = hash(
            $this->hashAlgorithm,
            $plainToken
        );

        // Menghitung masa berlaku menggunakan waktu UTC.
        $now = new DateTimeImmutable(
            'now',
            new DateTimeZone('UTC')
        );

        $expiresAt = $now->modify(
            '+' . $this->tokenTtlMinutes . ' minutes'
        );

        // Menyimpan hash token ke database.
        $statement = $this->pdo->prepare(
            'INSERT INTO user_tokens (
                user_id,
                token_hash,
                expires_at,
                ip_address,
                user_agent
            ) VALUES (
                :user_id,
                :token_hash,
                :expires_at,
                :ip_address,
                :user_agent
            )'
        );

        $statement->execute([
            'user_id' => $userId,
            'token_hash' => $tokenHash,
            'expires_at' => $expiresAt->format('Y-m-d H:i:s'),
            'ip_address' => filter_var(
                $ipAddress,
                FILTER_VALIDATE_IP
            ) !== false ? $ipAddress : null,
            'user_agent' => $userAgent !== null
                ? substr($userAgent, 0, 512)
                : null,
        ]);

        // Token asli hanya diberikan kepada pemanggil.
        return [
            'access_token' => $plainToken,
            'token_type' => 'Bearer',
            'expires_at' => $expiresAt->format('Y-m-d\TH:i:s\Z'),
        ];
    }

    /**
     * Memeriksa token dan mengambil identitas pengguna.
     */
    public function authenticateToken(string $token): ?array
    {
        // Memastikan format token sesuai.
        $expectedLength = $this->tokenBytes * 2;

        if (
            strlen($token) !== $expectedLength ||
            !preg_match('/^[a-f0-9]+$/D', $token)
        ) {
            return null;
        }

        $tokenHash = hash(
            $this->hashAlgorithm,
            $token
        );

        // Memeriksa token, masa berlaku, dan status akun.
        $statement = $this->pdo->prepare(
            "SELECT
                ut.id AS token_id,
                u.id AS user_id,
                u.username,
                u.display_name,
                u.avatar_path,
                u.account_status
            FROM user_tokens ut
            INNER JOIN users u ON u.id = ut.user_id
            WHERE ut.token_hash = :token_hash
            AND ut.revoked_at IS NULL
            AND ut.expires_at > UTC_TIMESTAMP()
            AND u.account_status = 'active'
            LIMIT 1"
        );

        $statement->execute([
            'token_hash' => $tokenHash,
        ]);

        $user = $statement->fetch();

        if (!$user) {
            return null;
        }

        // Memperbarui waktu terakhir token digunakan.
        $update = $this->pdo->prepare(
            'UPDATE user_tokens
             SET last_used_at = UTC_TIMESTAMP()
             WHERE id = :token_id'
        );

        $update->execute([
            'token_id' => $user['token_id'],
        ]);

        // Mengambil semua role yang dimiliki pengguna.
        $roleQuery = $this->pdo->prepare(
            'SELECT r.name
             FROM user_roles ur
             INNER JOIN roles r ON r.id = ur.role_id
             WHERE ur.user_id = :user_id
             ORDER BY r.name ASC'
        );

        $roleQuery->execute([
            'user_id' => $user['user_id'],
        ]);

        $roles = $roleQuery->fetchAll(PDO::FETCH_COLUMN);

        return [
            'token_id' => (int) $user['token_id'],
            'id' => (int) $user['user_id'],
            'username' => $user['username'],
            'display_name' => $user['display_name'],
            'avatar_path' => $user['avatar_path'],
            'roles' => $roles,
        ];
    }

    /**
     * Mencabut token ketika pengguna logout.
     */
    public function revokeToken(string $token): bool
    {
        $expectedLength = $this->tokenBytes * 2;

        if (
            strlen($token) !== $expectedLength ||
            !preg_match('/^[a-f0-9]+$/D', $token)
        ) {
            return false;
        }

        $tokenHash = hash(
            $this->hashAlgorithm,
            $token
        );

        $statement = $this->pdo->prepare(
            'UPDATE user_tokens
             SET revoked_at = UTC_TIMESTAMP()
             WHERE token_hash = :token_hash
             AND revoked_at IS NULL'
        );

        $statement->execute([
            'token_hash' => $tokenHash,
        ]);

        return $statement->rowCount() > 0;
    }
}