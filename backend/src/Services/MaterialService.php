<?php

declare(strict_types=1);

namespace IsyaratQu\Services;

use IsyaratQu\Support\MaterialContentSupport as Support;
use PDO;
use Throwable;

/** Manages learning materials and their learner/admin visibility. */
final class MaterialService
{
    public function __construct(private readonly PDO $pdo)
    {
    }

    public function getLearningMaterials(mixed $categoryId = null): array
    {
        $filter = $this->validateCategoryFilter($categoryId);
        if (isset($filter['error'])) {
            return $filter['error'];
        }

        $sql = "SELECT id, category_id, title, arabic_text, description,
                       instruction, display_order, publication_status, published_at
                FROM materials
                WHERE publication_status = 'published'";
        $parameters = [];

        if ($filter['category_id'] !== null) {
            $sql .= ' AND category_id = :category_id';
            $parameters['category_id'] = $filter['category_id'];
        }

        $sql .= ' ORDER BY display_order ASC, id ASC';
        $query = $this->pdo->prepare($sql);
        $query->execute($parameters);

        $materials = array_map([$this, 'formatLearnerMaterial'], $query->fetchAll(PDO::FETCH_ASSOC));

        return [
            '_http_status' => 200,
            'success' => true,
            'message' => 'Materi berhasil diambil.',
            'data' => ['materials' => $materials, 'total' => count($materials)],
        ];
    }

    public function getLearningMaterialDetail(mixed $materialId): array
    {
        $id = Support::validPositiveId($materialId);
        if ($id === null) {
            return Support::failure(422, 'ID materi tidak valid.', [
                'id' => ['ID materi wajib berupa bilangan bulat positif.'],
            ]);
        }

        $query = $this->pdo->prepare(
            "SELECT id, category_id, title, arabic_text, description,
                    instruction, display_order, publication_status, published_at
             FROM materials
             WHERE id = :id AND publication_status = 'published'
             LIMIT 1"
        );
        $query->execute(['id' => $id]);
        $material = $query->fetch(PDO::FETCH_ASSOC);

        if (!$material) {
            return Support::failure(404, 'Materi tidak ditemukan.');
        }

        return [
            '_http_status' => 200,
            'success' => true,
            'message' => 'Detail materi berhasil diambil.',
            'data' => [
                'material' => $this->formatLearnerMaterial($material),
                'media' => Support::materialMediaRows($this->pdo, $id),
                'references' => Support::materialReferenceRows($this->pdo, $id),
            ],
        ];
    }

    public function getAdminMaterials(mixed $categoryId = null, mixed $status = null): array
    {
        $filter = $this->validateCategoryFilter($categoryId);
        if (isset($filter['error'])) {
            return $filter['error'];
        }

        $allowedStatuses = ['draft', 'published', 'withdrawn'];
        if ($status !== null && $status !== '') {
            if (!is_string($status) || !in_array($status, $allowedStatuses, true)) {
                return Support::failure(422, 'Status publikasi tidak valid.', [
                    'publication_status' => ['Status harus draft, published, atau withdrawn.'],
                ]);
            }
        }

        $sql = "SELECT m.id, m.category_id, c.name AS category_name,
                       m.created_by, m.title, m.arabic_text, m.description,
                       m.instruction, m.display_order, m.publication_status,
                       m.content_version, m.published_at, m.created_at, m.updated_at
                FROM materials m
                INNER JOIN categories c ON c.id = m.category_id
                WHERE 1 = 1";
        $parameters = [];

        if ($filter['category_id'] !== null) {
            $sql .= ' AND m.category_id = :category_id';
            $parameters['category_id'] = $filter['category_id'];
        }
        if ($status !== null && $status !== '') {
            $sql .= ' AND m.publication_status = :publication_status';
            $parameters['publication_status'] = $status;
        }

        $sql .= ' ORDER BY m.display_order ASC, m.id ASC';
        $query = $this->pdo->prepare($sql);
        $query->execute($parameters);
        $materials = array_map([$this, 'formatAdminMaterial'], $query->fetchAll(PDO::FETCH_ASSOC));
        foreach ($materials as &$material) {
            $media = Support::materialMediaRows($this->pdo, $material['id']);
            $types = [];
            foreach ($media as $mediaRow) {
                $type = $mediaRow['media_type'];
                $index = array_search($type, array_column($types, 'media_type'), true);
                if ($index === false) {
                    $types[] = ['media_type' => $type, 'total' => 1];
                } else {
                    $types[$index]['total']++;
                }
            }
            $material['media_summary'] = $types;
            $material['media'] = $media;
        }
        unset($material);

        return [
            '_http_status' => 200,
            'success' => true,
            'message' => 'Data materi Admin berhasil diambil.',
            'data' => ['materials' => $materials, 'total' => count($materials)],
        ];
    }

    public function getAdminMaterialDetail(mixed $materialId): array
    {
        $id = Support::validPositiveId($materialId);
        if ($id === null) {
            return Support::failure(422, 'ID materi tidak valid.');
        }

        $query = $this->pdo->prepare(
            'SELECT m.id, m.category_id, c.name AS category_name,
                    m.created_by, m.title, m.arabic_text, m.description,
                    m.instruction, m.display_order, m.publication_status,
                    m.content_version, m.published_at, m.created_at, m.updated_at
             FROM materials m
             INNER JOIN categories c ON c.id = m.category_id
             WHERE m.id = :id LIMIT 1'
        );
        $query->execute(['id' => $id]);
        $material = $query->fetch(PDO::FETCH_ASSOC);

        if (!$material) {
            return Support::failure(404, 'Materi tidak ditemukan.');
        }

        return [
            '_http_status' => 200,
            'success' => true,
            'message' => 'Detail materi Admin berhasil diambil.',
            'data' => [
                'material' => $this->formatAdminMaterial($material),
                'media' => Support::materialMediaRows($this->pdo, $id),
                'references' => Support::materialReferenceRows($this->pdo, $id),
            ],
        ];
    }

    public function finalizeMaterial(mixed $materialId, int $adminId): array
    {
        $id = Support::validPositiveId($materialId);
        if ($adminId <= 0) return Support::failure(401, 'Identitas Admin tidak valid.');
        if ($id === null) return Support::failure(422, 'ID materi tidak valid.');
        try {
            $this->pdo->beginTransaction();
            $lock = $this->pdo->prepare('SELECT id FROM materials WHERE id = :id FOR UPDATE');
            $lock->execute(['id' => $id]);
            if ($lock->fetchColumn() === false) {
                $this->pdo->rollBack();
                return Support::failure(404, 'Materi tidak ditemukan.');
            }
            $result = Support::finalizeMaterial($this->pdo, $id, $adminId);
            if (($result['_http_status'] ?? 500) !== 200) {
                $this->pdo->rollBack();
                return $result;
            }
            $this->pdo->commit();
            return $result;
        } catch (Throwable $exception) {
            Support::rollback($this->pdo);
            throw $exception;
        }
    }

    public function setAvailability(mixed $materialId, mixed $available, int $adminId): array
    {
        $id = Support::validPositiveId($materialId);
        if ($adminId <= 0) return Support::failure(401, 'Identitas Admin tidak valid.');
        if ($id === null || !is_bool($available)) return Support::failure(422, 'Data ketersediaan tidak valid.');
        try {
            $this->pdo->beginTransaction();
            $lock = $this->pdo->prepare('SELECT publication_status FROM materials WHERE id = :id FOR UPDATE');
            $lock->execute(['id' => $id]);
            $status = $lock->fetchColumn();
            if (!is_string($status)) { $this->pdo->rollBack(); return Support::failure(404, 'Materi tidak ditemukan.'); }
            if ($available) {
                $errors = Support::materialPublicationErrors($this->pdo, $id);
                if ($errors !== []) { $this->pdo->rollBack(); return Support::failure(422, 'Materi belum lengkap untuk diaktifkan.', $errors); }
                $next = 'published';
            } else {
                $next = 'withdrawn';
            }
            $update = $this->pdo->prepare('UPDATE materials SET publication_status = :status, published_at = CASE WHEN :is_published = 1 THEN COALESCE(published_at, CURRENT_TIMESTAMP) ELSE published_at END WHERE id = :id');
            $update->execute(['status' => $next, 'is_published' => $available ? 1 : 0, 'id' => $id]);
            Support::logAdminActivity($this->pdo, $adminId, $available ? 'material_enabled' : 'material_disabled', 'material', $id, $available ? 'Mengaktifkan materi.' : 'Menonaktifkan materi.');
            $this->pdo->commit();
            return ['_http_status' => 200, 'success' => true, 'message' => $available ? 'Materi tersedia bagi pelajar.' : 'Materi dinonaktifkan.', 'data' => ['material_id' => $id, 'publication_status' => $next]];
        } catch (Throwable $exception) { Support::rollback($this->pdo); throw $exception; }
    }

    public function createMaterial(array $input, int $adminId): array
    {
        if ($adminId <= 0) {
            return Support::failure(401, 'Identitas Admin tidak valid.');
        }

        $validation = $this->validateMaterialInput($input);
        if ($validation['errors'] !== []) {
            return Support::failure(422, 'Validasi materi gagal.', $validation['errors']);
        }

        $values = $validation['values'];
        if (!Support::categoryExists($this->pdo, $values['category_id'])) {
            return Support::failure(404, 'Kategori tidak ditemukan.', [
                'category_id' => ['Kategori yang dipilih tidak tersedia.'],
            ]);
        }

        try {
            $this->pdo->beginTransaction();
            $query = $this->pdo->prepare(
                "INSERT INTO materials (
                    category_id, created_by, title, arabic_text, description,
                    instruction, display_order, publication_status, published_at
                 ) VALUES (
                    :category_id, :created_by, :title, :arabic_text, :description,
                    :instruction, :display_order, 'draft', NULL
                 )"
            );
            $query->execute([
                'category_id' => $values['category_id'],
                'created_by' => $adminId,
                'title' => $values['title'],
                'arabic_text' => $values['arabic_text'],
                'description' => $values['description'],
                'instruction' => $values['instruction'],
                'display_order' => $values['display_order'],
            ]);
            $materialId = (int) $this->pdo->lastInsertId();

            Support::logAdminActivity(
                $this->pdo,
                $adminId,
                'material_created',
                'material',
                $materialId,
                'Membuat materi: ' . $values['title']
            );
            $publication = Support::publishMaterialIfComplete(
                $this->pdo,
                $materialId,
                $adminId
            );
            $this->pdo->commit();

            return [
                '_http_status' => 201,
                'success' => true,
                'message' => 'Materi berhasil dibuat.',
                'data' => ['material' => [
                    'id' => $materialId,
                    'category_id' => $values['category_id'],
                    'created_by' => $adminId,
                    'title' => $values['title'],
                    'arabic_text' => $values['arabic_text'],
                    'description' => $values['description'],
                    'instruction' => $values['instruction'],
                    'display_order' => $values['display_order'],
                    'publication_status' => $publication['publication_status'],
                    'content_version' => 1,
                    'publication_errors' => $publication['errors'],
                ]],
            ];
        } catch (Throwable $exception) {
            Support::rollback($this->pdo);
            throw $exception;
        }
    }

    public function updateMaterial(array $input, int $adminId): array
    {
        if ($adminId <= 0) {
            return Support::failure(401, 'Identitas Admin tidak valid.');
        }

        $materialId = Support::validPositiveId($input['material_id'] ?? null);
        if ($materialId === null) {
            return Support::failure(422, 'ID materi tidak valid.', [
                'material_id' => ['ID materi wajib berupa bilangan bulat positif.'],
            ]);
        }

        try {
            $this->pdo->beginTransaction();
            $currentQuery = $this->pdo->prepare(
                'SELECT id, category_id, title, arabic_text, description,
                        instruction, display_order, publication_status,
                        content_version
                 FROM materials WHERE id = :id FOR UPDATE'
            );
            $currentQuery->execute(['id' => $materialId]);
            $current = $currentQuery->fetch(PDO::FETCH_ASSOC);

            if (!$current) {
                $this->pdo->rollBack();
                return Support::failure(404, 'Materi tidak ditemukan.');
            }

            $merged = $input;
            foreach (['category_id', 'title', 'arabic_text', 'description', 'instruction', 'display_order'] as $field) {
                if (!array_key_exists($field, $merged)) {
                    $merged[$field] = $current[$field];
                }
            }

            $validation = $this->validateMaterialInput($merged);
            if ($validation['errors'] !== []) {
                $this->pdo->rollBack();
                return Support::failure(422, 'Validasi materi gagal.', $validation['errors']);
            }
            $values = $validation['values'];

            if (!Support::categoryExists($this->pdo, $values['category_id'])) {
                $this->pdo->rollBack();
                return Support::failure(404, 'Kategori tidak ditemukan.');
            }

            $changed = false;
            foreach ($values as $field => $value) {
                $oldValue = $current[$field];
                if ($field === 'category_id' || $field === 'display_order') {
                    $oldValue = (int) $oldValue;
                }
                if ($oldValue !== $value) {
                    $changed = true;
                    break;
                }
            }

            if (!$changed) {
                $publication = Support::publishMaterialIfComplete(
                    $this->pdo,
                    $materialId,
                    $adminId
                );
                $this->pdo->commit();
                return [
                    '_http_status' => 200,
                    'success' => true,
                    'message' => $publication['publication_status'] === 'published'
                        ? 'Materi tersedia untuk pelajar.'
                        : 'Tidak ada perubahan pada materi.',
                    'data' => [
                        'material_id' => $materialId,
                        'content_version' => (int) $current['content_version'],
                        'publication_status' => $publication['publication_status'],
                        'publication_errors' => $publication['errors'],
                    ],
                ];
            }

            $update = $this->pdo->prepare(
                'UPDATE materials SET
                    category_id = :category_id,
                    title = :title,
                    arabic_text = :arabic_text,
                    description = :description,
                    instruction = :instruction,
                    display_order = :display_order,
                    content_version = content_version + 1
                 WHERE id = :id'
            );
            $update->execute($values + ['id' => $materialId]);

            $publication = Support::publishMaterialIfComplete(
                $this->pdo,
                $materialId,
                $adminId
            );
            if ($current['publication_status'] === 'published' && $publication['errors'] !== []) {
                $this->pdo->rollBack();
                return Support::failure(
                    422,
                    'Materi terbit tidak dapat diubah karena kelengkapan publikasinya tidak terpenuhi.',
                    $publication['errors']
                );
            }

            Support::logAdminActivity(
                $this->pdo,
                $adminId,
                'material_updated',
                'material',
                $materialId,
                'Memperbarui konten materi: ' . $values['title']
            );

            $versionQuery = $this->pdo->prepare('SELECT content_version FROM materials WHERE id = :id');
            $versionQuery->execute(['id' => $materialId]);
            $version = (int) $versionQuery->fetchColumn();

            $this->pdo->commit();

            return [
                '_http_status' => 200,
                'success' => true,
                'message' => $publication['publication_status'] === 'published'
                    ? 'Materi berhasil diperbarui dan tersedia untuk pelajar.'
                    : 'Materi tersimpan. Lengkapi persyaratan agar tersedia untuk pelajar.',
                'data' => [
                    'material_id' => $materialId,
                    'content_version' => $version,
                    'publication_status' => $publication['publication_status'],
                    'publication_errors' => $publication['errors'],
                ],
            ];
        } catch (Throwable $exception) {
            Support::rollback($this->pdo);
            throw $exception;
        }
    }

    private function validateCategoryFilter(mixed $categoryId): array
    {
        if ($categoryId === null || $categoryId === '') {
            return ['category_id' => null];
        }

        $id = Support::validPositiveId($categoryId);
        if ($id === null) {
            return ['error' => Support::failure(422, 'Filter kategori tidak valid.')];
        }
        if (!Support::categoryExists($this->pdo, $id)) {
            return ['error' => Support::failure(404, 'Kategori tidak ditemukan.')];
        }

        return ['category_id' => $id];
    }

    private function validateMaterialInput(array $input): array
    {
        $errors = [];
        $categoryId = Support::validPositiveId($input['category_id'] ?? null);
        if ($categoryId === null) {
            $errors['category_id'][] = 'Kategori wajib berupa ID positif.';
        }

        $title = $input['title'] ?? null;
        if (!is_string($title) || trim($title) === '' || Support::textLength(trim($title)) > 150) {
            $errors['title'][] = 'Judul wajib diisi dan maksimal 150 karakter.';
        }

        $arabicText = $input['arabic_text'] ?? null;
        if ($arabicText !== null && (!is_string($arabicText) || Support::textLength($arabicText) > 100)) {
            $errors['arabic_text'][] = 'Tulisan Arab maksimal 100 karakter.';
        }

        $description = $input['description'] ?? null;
        if ($description !== null && !is_string($description)) {
            $errors['description'][] = 'Deskripsi harus berupa teks.';
        }

        $instruction = $input['instruction'] ?? null;
        if ($instruction !== null && !is_string($instruction)) {
            $errors['instruction'][] = 'Petunjuk harus berupa teks.';
        }

        $displayOrder = Support::validUnsignedInt($input['display_order'] ?? 0);
        if ($displayOrder === null) {
            $errors['display_order'][] = 'Urutan harus berupa bilangan bulat tidak negatif.';
        }

        return [
            'errors' => $errors,
            'values' => [
                'category_id' => $categoryId,
                'title' => is_string($title) ? trim($title) : $title,
                'arabic_text' => is_string($arabicText) ? trim($arabicText) : null,
                'description' => is_string($description) ? trim($description) : null,
                'instruction' => is_string($instruction) ? trim($instruction) : null,
                'display_order' => $displayOrder,
            ],
        ];
    }

    private function formatLearnerMaterial(array $row): array
    {
        return [
            'id' => (int) $row['id'],
            'category_id' => (int) $row['category_id'],
            'title' => $row['title'],
            'arabic_text' => $row['arabic_text'],
            'description' => $row['description'],
            'instruction' => $row['instruction'],
            'display_order' => (int) $row['display_order'],
            'publication_status' => $row['publication_status'],
            'published_at' => $row['published_at'],
        ];
    }

    private function formatAdminMaterial(array $row): array
    {
        return [
            'id' => (int) $row['id'],
            'category_id' => (int) $row['category_id'],
            'category_name' => $row['category_name'],
            'created_by' => (int) $row['created_by'],
            'title' => $row['title'],
            'arabic_text' => $row['arabic_text'],
            'description' => $row['description'],
            'instruction' => $row['instruction'],
            'display_order' => (int) $row['display_order'],
            'publication_status' => $row['publication_status'],
            'content_version' => (int) $row['content_version'],
            'published_at' => $row['published_at'],
            'created_at' => $row['created_at'],
            'updated_at' => $row['updated_at'],
        ];
    }
}
