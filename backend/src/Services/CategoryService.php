<?php

declare(strict_types=1);

namespace IsyaratQu\Services;

use PDO;
use PDOException;
use Throwable;

/**
 * Mengelola kategori pembelajaran IsyaratQu.
 */
final class CategoryService
{
    public function __construct(
        private readonly PDO $pdo
    ) {
    }

    /**
     * Mengambil kategori untuk halaman Belajar.
     * Hanya menghitung materi yang sudah diterbitkan.
     */
    public function getLearningCategories(): array
    {
        $statement = $this->pdo->query(
            "SELECT
                c.id,
                c.parent_id,
                c.name,
                c.slug,
                c.description,
                c.display_order,
                COUNT(
                    CASE
                        WHEN m.publication_status = 'published'
                        THEN m.id
                    END
                ) AS published_material_count
            FROM categories c
            LEFT JOIN materials m
                ON m.category_id = c.id
            GROUP BY
                c.id,
                c.parent_id,
                c.name,
                c.slug,
                c.description,
                c.display_order
            ORDER BY
                c.display_order ASC,
                c.id ASC"
        );

        $rows = $statement->fetchAll(PDO::FETCH_ASSOC);

        $categories = [];

        foreach ($rows as $row) {
            $categories[] = [
                'id' => (int) $row['id'],
                'parent_id' => $row['parent_id'] === null
                    ? null
                    : (int) $row['parent_id'],
                'name' => $row['name'],
                'slug' => $row['slug'],
                'description' => $row['description'],
                'display_order' => (int) $row['display_order'],
                'published_material_count' =>
                    (int) $row['published_material_count'],
            ];
        }

        return [
            '_http_status' => 200,
            'success' => true,
            'message' => 'Kategori berhasil diambil.',
            'data' => [
                'categories' => $categories,
                'total' => count($categories),
            ],
        ];
    }

    /**
     * Mengambil seluruh kategori untuk dashboard Admin.
     * Jumlah materi dipisahkan berdasarkan status publikasi.
     */
    public function getAdminCategories(): array
    {
        $statement = $this->pdo->query(
            "SELECT
                c.id,
                c.parent_id,
                c.name,
                c.slug,
                c.description,
                c.display_order,
                c.created_at,
                c.updated_at,
                p.id AS parent_category_id,
                p.name AS parent_category_name,
                COUNT(
                    CASE
                        WHEN m.publication_status = 'draft'
                        THEN m.id
                    END
                ) AS draft_material_count,
                COUNT(
                    CASE
                        WHEN m.publication_status = 'published'
                        THEN m.id
                    END
                ) AS published_material_count,
                COUNT(
                    CASE
                        WHEN m.publication_status = 'withdrawn'
                        THEN m.id
                    END
                ) AS withdrawn_material_count
            FROM categories c
            LEFT JOIN categories p
                ON p.id = c.parent_id
            LEFT JOIN materials m
                ON m.category_id = c.id
            GROUP BY
                c.id,
                c.parent_id,
                c.name,
                c.slug,
                c.description,
                c.display_order,
                c.created_at,
                c.updated_at,
                p.id,
                p.name
            ORDER BY
                c.display_order ASC,
                c.id ASC"
        );

        $rows = $statement->fetchAll(PDO::FETCH_ASSOC);

        $categories = [];

        foreach ($rows as $row) {
            $parentCategory = null;

            if ($row['parent_category_id'] !== null) {
                $parentCategory = [
                    'id' => (int) $row['parent_category_id'],
                    'name' => $row['parent_category_name'],
                ];
            }

            $categories[] = [
                'id' => (int) $row['id'],
                'parent_id' => $row['parent_id'] === null
                    ? null
                    : (int) $row['parent_id'],
                'parent_category' => $parentCategory,
                'name' => $row['name'],
                'slug' => $row['slug'],
                'description' => $row['description'],
                'display_order' => (int) $row['display_order'],
                'draft_material_count' =>
                    (int) $row['draft_material_count'],
                'published_material_count' =>
                    (int) $row['published_material_count'],
                'withdrawn_material_count' =>
                    (int) $row['withdrawn_material_count'],
                'created_at' => $row['created_at'],
                'updated_at' => $row['updated_at'],
            ];
        }

        return [
            '_http_status' => 200,
            'success' => true,
            'message' => 'Data kategori Admin berhasil diambil.',
            'data' => [
                'categories' => $categories,
                'total' => count($categories),
            ],
        ];
    }

    /**
     * Membuat kategori baru.
     */
    public function createCategory(
        array $input,
        int $adminId
    ): array {
        if ($adminId <= 0) {
            return $this->failure(
                401,
                'Identitas Admin tidak valid.'
            );
        }

        $validation = $this->validateCategoryInput($input);

        if (!empty($validation['errors'])) {
            return $this->failure(
                422,
                'Validasi kategori gagal.',
                $validation['errors']
            );
        }

        $category = $validation['values'];

        // Memastikan kategori induk tersedia dan valid.
        if (!$this->isValidParent($category['parent_id'], null)) {
            return $this->failure(
                422,
                'Kategori induk tidak valid.',
                [
                    'parent_id' => [
                        'Kategori induk tidak ditemukan atau memiliki hubungan yang tidak valid.',
                    ],
                ]
            );
        }

        // Memeriksa slug sebelum menyimpan data.
        if ($this->isSlugTaken($category['slug'])) {
            return $this->failure(
                409,
                'Slug kategori sudah digunakan.',
                [
                    'slug' => [
                        'Silakan gunakan slug yang berbeda.',
                    ],
                ]
            );
        }

        try {
            $this->pdo->beginTransaction();

            // Menyimpan kategori baru.
            $statement = $this->pdo->prepare(
                "INSERT INTO categories (
                    parent_id,
                    name,
                    slug,
                    description,
                    display_order
                ) VALUES (
                    :parent_id,
                    :name,
                    :slug,
                    :description,
                    :display_order
                )"
            );

            $statement->execute([
                'parent_id' => $category['parent_id'],
                'name' => $category['name'],
                'slug' => $category['slug'],
                'description' => $category['description'],
                'display_order' => $category['display_order'],
            ]);

            $categoryId = (int) $this->pdo->lastInsertId();

            // Mencatat aktivitas Admin.
            $this->logAdminActivity(
                $adminId,
                'category.created',
                $categoryId,
                'Membuat kategori: ' . $category['name']
            );

            $this->pdo->commit();

            return [
                '_http_status' => 201,
                'success' => true,
                'message' => 'Kategori berhasil dibuat.',
                'data' => [
                    'category' => [
                        'id' => $categoryId,
                        'parent_id' => $category['parent_id'],
                        'name' => $category['name'],
                        'slug' => $category['slug'],
                        'description' => $category['description'],
                        'display_order' => $category['display_order'],
                    ],
                ],
            ];

        } catch (PDOException $exception) {
            $this->rollbackTransaction();

            if ($this->isDuplicateEntry($exception)) {
                return $this->duplicateSlugFailure();
            }

            throw $exception;

        } catch (Throwable $exception) {
            $this->rollbackTransaction();
            throw $exception;
        }
    }

    /**
     * Memperbarui kategori yang sudah tersedia.
     */
    public function updateCategory(
        array $input,
        int $adminId
    ): array {
        if ($adminId <= 0) {
            return $this->failure(
                401,
                'Identitas Admin tidak valid.'
            );
        }

        $categoryId = $input['category_id'] ?? null;

        if (!is_int($categoryId) || $categoryId <= 0) {
            return $this->failure(
                422,
                'ID kategori tidak valid.',
                [
                    'category_id' => [
                        'ID kategori wajib berupa bilangan bulat positif.',
                    ],
                ]
            );
        }

        // Memastikan kategori yang akan diperbarui tersedia.
        $categoryCheck = $this->pdo->prepare(
            'SELECT id FROM categories WHERE id = :id LIMIT 1'
        );

        $categoryCheck->execute([
            'id' => $categoryId,
        ]);

        if ($categoryCheck->fetchColumn() === false) {
            return $this->failure(
                404,
                'Kategori tidak ditemukan.'
            );
        }

        $validation = $this->validateCategoryInput($input);

        if (!empty($validation['errors'])) {
            return $this->failure(
                422,
                'Validasi kategori gagal.',
                $validation['errors']
            );
        }

        $category = $validation['values'];

        // Mencegah kategori menjadi induk dirinya sendiri
        // atau salah satu turunannya.
        if (
            !$this->isValidParent(
                $category['parent_id'],
                $categoryId
            )
        ) {
            return $this->failure(
                422,
                'Hubungan kategori induk tidak valid.',
                [
                    'parent_id' => [
                        'Kategori tidak boleh menjadi induk dirinya sendiri atau turunannya.',
                    ],
                ]
            );
        }

        // Memastikan slug tidak digunakan kategori lain.
        if ($this->isSlugTaken($category['slug'], $categoryId)) {
            return $this->failure(
                409,
                'Slug kategori sudah digunakan.',
                [
                    'slug' => [
                        'Silakan gunakan slug yang berbeda.',
                    ],
                ]
            );
        }

        try {
            $this->pdo->beginTransaction();

            $statement = $this->pdo->prepare(
                "UPDATE categories SET
                    parent_id = :parent_id,
                    name = :name,
                    slug = :slug,
                    description = :description,
                    display_order = :display_order
                WHERE id = :category_id"
            );

            $statement->execute([
                'parent_id' => $category['parent_id'],
                'name' => $category['name'],
                'slug' => $category['slug'],
                'description' => $category['description'],
                'display_order' => $category['display_order'],
                'category_id' => $categoryId,
            ]);

            // Mencatat perubahan kategori.
            $this->logAdminActivity(
                $adminId,
                'category.updated',
                $categoryId,
                'Memperbarui kategori: ' . $category['name']
            );

            $this->pdo->commit();

            return [
                '_http_status' => 200,
                'success' => true,
                'message' => 'Kategori berhasil diperbarui.',
                'data' => [
                    'category' => [
                        'id' => $categoryId,
                        'parent_id' => $category['parent_id'],
                        'name' => $category['name'],
                        'slug' => $category['slug'],
                        'description' => $category['description'],
                        'display_order' => $category['display_order'],
                    ],
                ],
            ];

        } catch (PDOException $exception) {
            $this->rollbackTransaction();

            if ($this->isDuplicateEntry($exception)) {
                return $this->duplicateSlugFailure();
            }

            throw $exception;

        } catch (Throwable $exception) {
            $this->rollbackTransaction();
            throw $exception;
        }
    }

    /**
     * Memeriksa dan memvalidasi input kategori.
     */
    private function validateCategoryInput(array $input): array
    {
        $errors = [];

        $name = $input['name'] ?? null;
        $slug = $input['slug'] ?? null;

        if (!is_string($name) || trim($name) === '') {
            $errors['name'][] = 'Nama kategori wajib diisi.';
        } elseif (mb_strlen(trim($name), 'UTF-8') > 100) {
            $errors['name'][] = 'Nama kategori maksimal 100 karakter.';
        }

        if (!is_string($slug) || trim($slug) === '') {
            $errors['slug'][] = 'Slug kategori wajib diisi.';
        } elseif (mb_strlen(trim($slug), 'UTF-8') > 120) {
            $errors['slug'][] = 'Slug kategori maksimal 120 karakter.';
        }

        $parentId = null;

        if (!array_key_exists('parent_id', $input)) {
            $errors['parent_id'][] = 'Parent ID wajib disertakan.';
        } elseif ($input['parent_id'] !== null) {
            if (
                !is_int($input['parent_id']) ||
                $input['parent_id'] <= 0
            ) {
                $errors['parent_id'][] =
                    'Parent ID harus berupa bilangan bulat positif atau null.';
            } else {
                $parentId = $input['parent_id'];
            }
        }

        $displayOrder = $input['display_order'] ?? null;

        if (!is_int($displayOrder) || $displayOrder < 0) {
            $errors['display_order'][] =
                'Urutan tampilan harus berupa bilangan bulat tidak negatif.';
        }

        $description = $input['description'] ?? null;

        if (
            $description !== null &&
            !is_string($description)
        ) {
            $errors['description'][] =
                'Deskripsi harus berupa teks atau null.';
        } elseif (
            is_string($description) &&
            strlen($description) > 65535
        ) {
            $errors['description'][] =
                'Deskripsi melebihi kapasitas kolom database.';
        }

        return [
            'values' => [
                'name' => is_string($name) ? trim($name) : '',
                'slug' => is_string($slug) ? trim($slug) : '',
                'parent_id' => $parentId,
                'description' => $description,
                'display_order' => $displayOrder,
            ],
            'errors' => $errors,
        ];
    }

    /**
     * Memastikan kategori induk tersedia dan tidak
     * menyebabkan hubungan kategori melingkar.
     */
    private function isValidParent(
        ?int $parentId,
        ?int $categoryId
    ): bool {
        if ($parentId === null) {
            return true;
        }

        $visited = [];
        $currentId = $parentId;

        $statement = $this->pdo->prepare(
            'SELECT parent_id FROM categories WHERE id = :id LIMIT 1'
        );

        while ($currentId !== null) {
            if (
                $categoryId !== null &&
                $currentId === $categoryId
            ) {
                return false;
            }

            if (isset($visited[$currentId])) {
                return false;
            }

            $visited[$currentId] = true;

            $statement->execute([
                'id' => $currentId,
            ]);

            $parent = $statement->fetchColumn();

            if ($parent === false) {
                return false;
            }

            $currentId = $parent === null
                ? null
                : (int) $parent;
        }

        return true;
    }

    /**
     * Memeriksa keunikan slug kategori.
     */
    private function isSlugTaken(
        string $slug,
        ?int $excludeCategoryId = null
    ): bool {
        $sql = 'SELECT id FROM categories WHERE slug = :slug';

        $parameters = [
            'slug' => $slug,
        ];

        if ($excludeCategoryId !== null) {
            $sql .= ' AND id <> :category_id';

            $parameters['category_id'] = $excludeCategoryId;
        }

        $sql .= ' LIMIT 1';

        $statement = $this->pdo->prepare($sql);
        $statement->execute($parameters);

        return $statement->fetchColumn() !== false;
    }

    /**
     * Menyimpan catatan aktivitas Admin.
     */
    private function logAdminActivity(
        int $adminId,
        string $action,
        int $categoryId,
        string $description
    ): void {
        $statement = $this->pdo->prepare(
            "INSERT INTO admin_activity_logs (
                admin_id,
                action,
                target_type,
                target_id,
                description
            ) VALUES (
                :admin_id,
                :action,
                'category',
                :target_id,
                :description
            )"
        );

        $statement->execute([
            'admin_id' => $adminId,
            'action' => $action,
            'target_id' => $categoryId,
            'description' => $description,
        ]);
    }

    /**
     * Mengenali kesalahan data duplikat MySQL.
     */
    private function isDuplicateEntry(
        PDOException $exception
    ): bool {
        return (
            $exception->getCode() === '23000' &&
            isset($exception->errorInfo[1]) &&
            (int) $exception->errorInfo[1] === 1062
        );
    }

    /**
     * Membuat respons ketika slug sudah digunakan.
     */
    private function duplicateSlugFailure(): array
    {
        return $this->failure(
            409,
            'Slug kategori sudah digunakan.',
            [
                'slug' => [
                    'Silakan gunakan slug yang berbeda.',
                ],
            ]
        );
    }

    /**
     * Membatalkan transaksi jika terjadi kegagalan.
     */
    private function rollbackTransaction(): void
    {
        if ($this->pdo->inTransaction()) {
            $this->pdo->rollBack();
        }
    }

    /**
     * Membuat format respons kegagalan.
     */
    private function failure(
        int $status,
        string $message,
        array $errors = []
    ): array {
        return [
            '_http_status' => $status,
            'success' => false,
            'message' => $message,
            'errors' => $errors,
        ];
    }
}
