<?php

declare(strict_types=1);

namespace IsyaratQu\Services;

use PDO;
use PDOException;
use RuntimeException;
use Throwable;

final class RegistrationService
{
    public function __construct(
        private readonly PDO $pdo
    ) {
    }

    /**
     * Membuat akun Learner baru.
     */
    public function register(array $input): array
    {
        $displayName = $input['display_name'] ?? null;
        $username = $input['username'] ?? null;
        $password = $input['password'] ?? null;

        // Memastikan seluruh input berupa teks.
        if (
            !is_string($displayName) ||
            !is_string($username) ||
            !is_string($password)
        ) {
            return $this->failure(
                422,
                'Semua kolom registrasi wajib diisi.'
            );
        }

        // Membersihkan spasi pada nama dan username.
        $displayName = trim($displayName);
        $username = trim($username);

        // Memvalidasi nama panggilan.
        if (
            $displayName === '' ||
            mb_strlen($displayName, 'UTF-8') > 100
        ) {
            return $this->failure(
                422,
                'Nama panggilan wajib diisi dan maksimal 100 karakter.'
            );
        }

        // Memvalidasi panjang username.
        $usernameLength = strlen($username);

        if (
            $usernameLength < 3 ||
            $usernameLength > 50
        ) {
            return $this->failure(
                422,
                'Username harus terdiri dari 3 sampai 50 karakter.'
            );
        }

        // Username hanya menggunakan huruf, angka, titik,
        // garis bawah, dan tanda hubung.
        if (!preg_match('/^[A-Za-z0-9._-]+$/D', $username)) {
            return $this->failure(
                422,
                'Username hanya boleh menggunakan huruf, angka, titik, dan tanda hubung.'
            );
        }

        // Memvalidasi password.
        $passwordLength = mb_strlen($password, 'UTF-8');

        if ($passwordLength < 8) {
            return $this->failure(
                422,
                'Password minimal 8 karakter.'
            );
        }

        // PASSWORD_DEFAULT menggunakan bcrypt pada
        // lingkungan PHP saat ini, dengan batas 72 byte.
        if (strlen($password) > 72) {
            return $this->failure(
                422,
                'Password terlalu panjang. Maksimal 72 byte.'
            );
        }

        // Mengambil ID role Learner dari database.
        $roleQuery = $this->pdo->prepare(
            "SELECT id FROM roles WHERE name = 'learner' LIMIT 1"
        );

        $roleQuery->execute();

        $roleId = $roleQuery->fetchColumn();

        if ($roleId === false) {
            throw new RuntimeException(
                'Role learner tidak ditemukan.'
            );
        }

        // Membuat hash password.
        $passwordHash = password_hash(
            $password,
            PASSWORD_DEFAULT
        );

        if ($passwordHash === false) {
            throw new RuntimeException(
                'Password gagal diproses.'
            );
        }

        try {
            // Memulai transaksi database.
            $this->pdo->beginTransaction();

            // Menyimpan akun Learner dalam keadaan aktif.
            $userQuery = $this->pdo->prepare(
                "INSERT INTO users (
                    username,
                    password_hash,
                    display_name,
                    account_status
                ) VALUES (
                    :username,
                    :password_hash,
                    :display_name,
                    'active'
                )"
            );

            $userQuery->execute([
                'username' => $username,
                'password_hash' => $passwordHash,
                'display_name' => $displayName,
            ]);

            $userId = (int) $this->pdo->lastInsertId();

            // Menghubungkan akun dengan role Learner.
            $roleInsert = $this->pdo->prepare(
                'INSERT INTO user_roles (
                    user_id,
                    role_id
                ) VALUES (
                    :user_id,
                    :role_id
                )'
            );

            $roleInsert->execute([
                'user_id' => $userId,
                'role_id' => $roleId,
            ]);

            // Menyimpan seluruh perubahan.
            $this->pdo->commit();

            return [
                '_http_status' => 201,
                'success' => true,
                'message' => 'Registrasi berhasil. Silakan login.',
                'data' => [
                    'user' => [
                        'id' => $userId,
                        'display_name' => $displayName,
                        'username' => $username,
                        'role' => 'learner',
                        'account_status' => 'active',
                    ],
                ],
            ];

        } catch (PDOException $exception) {

            if ($this->pdo->inTransaction()) {
                $this->pdo->rollBack();
            }

            // Menangani username yang sudah digunakan.
            if (
                $exception->getCode() === '23000' &&
                isset($exception->errorInfo[1]) &&
                (int) $exception->errorInfo[1] === 1062
            ) {
                return $this->failure(
                    409,
                    'Username sudah digunakan. Silakan pilih username lain.'
                );
            }

            throw $exception;

        } catch (Throwable $exception) {

            if ($this->pdo->inTransaction()) {
                $this->pdo->rollBack();
            }

            throw $exception;
        }
    }

    /**
     * Membuat respons ketika validasi gagal.
     */
    private function failure(
        int $status,
        string $message
    ): array {
        return [
            '_http_status' => $status,
            'success' => false,
            'message' => $message,
        ];
    }
}