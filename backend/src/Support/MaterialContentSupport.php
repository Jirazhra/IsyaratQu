<?php

declare(strict_types=1);

namespace IsyaratQu\Support;

use PDO;

/** Shared database rules for material, media, reference and review workflows. */
final class MaterialContentSupport
{
    public static function failure(int $status, string $message, array $errors = []): array
    {
        $response = [
            '_http_status' => $status,
            'success' => false,
            'message' => $message,
        ];

        if ($errors !== []) {
            $response['errors'] = $errors;
        }

        return $response;
    }

    public static function textLength(string $value): int
    {
        if (function_exists('mb_strlen')) {
            return mb_strlen($value, 'UTF-8');
        }

        $matches = [];
        $count = preg_match_all('/./us', $value, $matches);
        return $count === false ? strlen($value) : $count;
    }

    public static function validPositiveId(mixed $value): ?int
    {
        if (is_int($value) && $value > 0) {
            return $value;
        }

        if (is_string($value) && ctype_digit($value) && (int) $value > 0) {
            return (int) $value;
        }

        return null;
    }

    public static function validUnsignedInt(mixed $value): ?int
    {
        if ((!is_int($value) && !(is_string($value) && ctype_digit($value))) || (int) $value < 0) {
            return null;
        }

        $number = (int) $value;

        return $number <= 4294967295 ? $number : null;
    }

    public static function materialExists(PDO $pdo, int $materialId): bool
    {
        $query = $pdo->prepare('SELECT id FROM materials WHERE id = :id LIMIT 1');
        $query->execute(['id' => $materialId]);

        return $query->fetchColumn() !== false;
    }

    public static function categoryExists(PDO $pdo, int $categoryId): bool
    {
        $query = $pdo->prepare('SELECT id FROM categories WHERE id = :id LIMIT 1');
        $query->execute(['id' => $categoryId]);

        return $query->fetchColumn() !== false;
    }

    /** Marks a material's content version after a persisted content change. */
    public static function markContentChanged(PDO $pdo, int $materialId): void
    {
        $query = $pdo->prepare(
            'UPDATE materials
             SET content_version = content_version + 1
             WHERE id = :id'
        );
        $query->execute(['id' => $materialId]);
    }

    /** Publishes a complete material after an Admin content save. */
    public static function publishMaterialIfComplete(
        PDO $pdo,
        int $materialId,
        int $adminId
    ): array {
        $materialQuery = $pdo->prepare(
            'SELECT publication_status FROM materials WHERE id = :id FOR UPDATE'
        );
        $materialQuery->execute(['id' => $materialId]);
        $status = $materialQuery->fetchColumn();
        if (!is_string($status)) {
            return [
                'publication_status' => null,
                'published_now' => false,
                'errors' => ['material' => 'Materi tidak ditemukan.'],
            ];
        }

        $errors = self::materialPublicationErrors($pdo, $materialId);
        if ($errors !== []) {
            return [
                'publication_status' => $status,
                'published_now' => false,
                'errors' => $errors,
            ];
        }

        if ($status === 'published') {
            return [
                'publication_status' => 'published',
                'published_now' => false,
                'errors' => [],
            ];
        }

        $update = $pdo->prepare(
            "UPDATE materials
             SET publication_status = 'published', published_at = CURRENT_TIMESTAMP
             WHERE id = :id"
        );
        $update->execute(['id' => $materialId]);

        self::logAdminActivity(
            $pdo,
            $adminId,
            'material_auto_published',
            'material',
            $materialId,
            'Materi diterbitkan otomatis setelah validasi kelengkapan.'
        );

        return [
            'publication_status' => 'published',
            'published_now' => true,
            'errors' => [],
        ];
    }

    public static function materialPublicationErrors(PDO $pdo, int $materialId): array
    {
        $query = $pdo->prepare(
            'SELECT title, arabic_text, instruction
             FROM materials WHERE id = :id LIMIT 1'
        );
        $query->execute(['id' => $materialId]);
        $material = $query->fetch(PDO::FETCH_ASSOC);
        if (!is_array($material)) {
            return ['material' => 'Materi tidak ditemukan.'];
        }

        $errors = [];
        if (trim((string) $material['title']) === '') {
            $errors['title'] = 'Judul materi wajib diisi.';
        }
        if (trim((string) ($material['arabic_text'] ?? '')) === '') {
            $errors['arabic_text'] = 'Tulisan huruf atau tanda wajib diisi.';
        }
        if (trim((string) ($material['instruction'] ?? '')) === '') {
            $errors['instruction'] = 'Petunjuk pembelajaran wajib diisi.';
        }

        $categoryQuery = $pdo->prepare(
            'SELECT c.slug
             FROM materials m
             INNER JOIN categories c ON c.id = m.category_id
             WHERE m.id = :id
             LIMIT 1'
        );
        $categoryQuery->execute(['id' => $materialId]);
        $categorySlug = $categoryQuery->fetchColumn();
        $acceptsVideo = $categorySlug === 'kenali-harakat';
        $mediaQuery = $pdo->prepare(
            'SELECT media_type, file_path
             FROM material_media
             WHERE material_id = :id'
        );
        $mediaQuery->execute(['id' => $materialId]);
        $hasExpectedMedia = false;
        $hasReadableMedia = false;
        foreach ($mediaQuery->fetchAll(PDO::FETCH_ASSOC) as $media) {
            $allowedType = $media['media_type'] === 'image'
                || ($acceptsVideo && $media['media_type'] === 'video');
            $filePath = trim((string) ($media['file_path'] ?? ''));
            if (!$allowedType || $filePath === '') {
                continue;
            }

            $hasExpectedMedia = true;
            if (self::storedMaterialMediaExists($filePath)) {
                $hasReadableMedia = true;
            }
        }

        if (!$hasReadableMedia) {
            if ($hasExpectedMedia) {
                $errors['media'] = 'File media tercatat, tetapi file tidak ditemukan atau tidak dapat dibaca.';
            } elseif ($acceptsVideo) {
                $errors['media'] = 'Kenali Harakat memerlukan minimal satu gambar JPG/PNG atau video MP4.';
            } else {
                $errors['media'] = 'Kategori ini memerlukan minimal satu gambar JPG/PNG.';
            }
        }

        $referenceQuery = $pdo->prepare(
            "SELECT COUNT(*) FROM material_references
             WHERE material_id = :id
               AND TRIM(COALESCE(source_title, '')) <> ''
               AND TRIM(COALESCE(page_number, '')) <> ''"
        );
        $referenceQuery->execute(['id' => $materialId]);
        if ((int) $referenceQuery->fetchColumn() < 1) {
            $errors['references'] = 'Sumber dan nomor halaman rujukan wajib tersedia.';
        }

        return $errors;
    }

    private static function storedMaterialMediaExists(string $relativePath): bool
    {
        $normalizedPath = str_replace('\\', '/', $relativePath);
        if (
            str_contains($normalizedPath, "\0")
            || preg_match('#(^|/)\.\.?(/|$)#', $normalizedPath) === 1
        ) {
            return false;
        }

        $storageRoot = realpath(dirname(__DIR__, 2) . DIRECTORY_SEPARATOR . 'storage');
        if (!is_string($storageRoot)) {
            return false;
        }

        $candidate = realpath(
            $storageRoot . DIRECTORY_SEPARATOR
                . str_replace('/', DIRECTORY_SEPARATOR, ltrim($normalizedPath, '/'))
        );
        if (!is_string($candidate)) {
            return false;
        }

        return is_file($candidate)
            && is_readable($candidate)
            && str_starts_with($candidate, $storageRoot . DIRECTORY_SEPARATOR);
    }

    public static function finalizeMaterial(PDO $pdo, int $materialId, int $adminId): array
    {
        $errors = self::materialPublicationErrors($pdo, $materialId);
        if ($errors !== []) {
            return self::failure(422, 'Materi belum lengkap untuk tersedia bagi pelajar.', $errors);
        }
        $update = $pdo->prepare(
            "UPDATE materials SET publication_status = 'published', published_at = COALESCE(published_at, CURRENT_TIMESTAMP)
             WHERE id = :id"
        );
        $update->execute(['id' => $materialId]);
        self::logAdminActivity($pdo, $adminId, 'material_auto_published', 'material', $materialId, 'Materi tersedia setelah penyimpanan lengkap.');
        return ['_http_status' => 200, 'success' => true, 'message' => 'Materi berhasil disimpan dan sekarang tersedia di halaman pelajar.', 'data' => ['material_id' => $materialId, 'publication_status' => 'published']];
    }

    public static function logAdminActivity(
        PDO $pdo,
        int $adminId,
        string $action,
        string $targetType,
        int $targetId,
        string $description
    ): void {
        $query = $pdo->prepare(
            'INSERT INTO admin_activity_logs
                (admin_id, action, target_type, target_id, description)
             VALUES
                (:admin_id, :action, :target_type, :target_id, :description)'
        );
        $query->execute([
            'admin_id' => $adminId,
            'action' => $action,
            'target_type' => $targetType,
            'target_id' => $targetId,
            'description' => $description,
        ]);
    }

    public static function rollback(PDO $pdo): void
    {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
    }

    public static function materialMediaRows(PDO $pdo, int $materialId): array
    {
        $query = $pdo->prepare(
            'SELECT id, material_id, media_type, caption, alt_text,
                    display_order, is_primary, created_at
             FROM material_media
             WHERE material_id = :material_id
             ORDER BY display_order ASC, id ASC'
        );
        $query->execute(['material_id' => $materialId]);

        return array_map(
            static fn (array $row): array => [
                'id' => (int) $row['id'],
                'material_id' => (int) $row['material_id'],
                'media_type' => $row['media_type'],
                'file_path' => '/api/material-media/file?id=' . (int) $row['id'],
                'caption' => $row['caption'],
                'alt_text' => $row['alt_text'],
                'display_order' => (int) $row['display_order'],
                'is_primary' => (bool) $row['is_primary'],
                'created_at' => $row['created_at'],
            ],
            $query->fetchAll(PDO::FETCH_ASSOC)
        );
    }

    public static function materialReferenceRows(PDO $pdo, int $materialId): array
    {
        $query = $pdo->prepare(
            'SELECT id, material_id, source_title, institution,
                    publication_year, page_number, notes, created_at
             FROM material_references
             WHERE material_id = :material_id
             ORDER BY id ASC'
        );
        $query->execute(['material_id' => $materialId]);

        return array_map(
            static fn (array $row): array => [
                'id' => (int) $row['id'],
                'material_id' => (int) $row['material_id'],
                'source_title' => $row['source_title'],
                'institution' => $row['institution'],
                'publication_year' => $row['publication_year'] === null
                    ? null
                    : (int) $row['publication_year'],
                'page_number' => $row['page_number'],
                'notes' => $row['notes'],
                'created_at' => $row['created_at'],
            ],
            $query->fetchAll(PDO::FETCH_ASSOC)
        );
    }
}
