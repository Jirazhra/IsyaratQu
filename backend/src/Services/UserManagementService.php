<?php

declare(strict_types=1);

namespace IsyaratQu\Services;

use PDO;

/**
 * Mengelola data pengguna untuk kebutuhan Admin.
 */
final class UserManagementService
{
    public function __construct(
        private readonly PDO $pdo
    ) {
    }

    /**
     * Mengambil seluruh data pengguna beserta role.
     *
     * Password hash dan token tidak disertakan
     * dalam hasil query.
     */
    public function getAllUsers(): array
    {
        // Mengambil identitas pengguna dan role.
        $statement = $this->pdo->query(
            "SELECT
                u.id,
                u.display_name,
                u.username,
                u.avatar_path,
                u.account_status,
                u.created_at,
                GROUP_CONCAT(
                    DISTINCT r.name
                    ORDER BY r.name ASC
                    SEPARATOR ','
                ) AS roles
            FROM users u
            LEFT JOIN user_roles ur
                ON ur.user_id = u.id
            LEFT JOIN roles r
                ON r.id = ur.role_id
            GROUP BY
                u.id,
                u.display_name,
                u.username,
                u.avatar_path,
                u.account_status,
                u.created_at
            ORDER BY
                u.created_at DESC,
                u.id DESC"
        );

        $rows = $statement->fetchAll(PDO::FETCH_ASSOC);

        $users = [];

        // Menyusun data agar siap dikirim sebagai JSON.
        foreach ($rows as $row) {
            $roleData = $row['roles'] ?? '';

            $roles = $roleData === ''
                ? []
                : explode(',', $roleData);

            $users[] = [
                'id' => (int) $row['id'],
                'display_name' => $row['display_name'],
                'username' => $row['username'],
                'avatar_path' => $row['avatar_path'],
                'roles' => $roles,
                'account_status' => $row['account_status'],
                'created_at' => $row['created_at'],
            ];
        }

        // Mengembalikan hasil pengambilan data.
        return [
            '_http_status' => 200,
            'success' => true,
            'message' => 'Data pengguna berhasil diambil.',
            'data' => [
                'users' => $users,
                'total' => count($users),
            ],
        ];
    }
}