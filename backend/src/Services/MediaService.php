<?php

declare(strict_types=1);

namespace IsyaratQu\Services;

use IsyaratQu\Support\MaterialContentSupport as Support;
use PDO;
use RuntimeException;
use Throwable;

/** Handles private image/video uploads and authenticated media delivery. */
final class MediaService
{
    private const IMAGE_MAX_BYTES = 5 * 1024 * 1024;
    private const VIDEO_MAX_BYTES = 50 * 1024 * 1024;

    private const MIME_EXTENSIONS = [
        'image/jpeg' => ['extension' => 'jpg', 'type' => 'image'],
        'image/png' => ['extension' => 'png', 'type' => 'image'],
        'video/mp4' => ['extension' => 'mp4', 'type' => 'video'],
    ];

    public function __construct(private readonly PDO $pdo)
    {
    }

    public function getLearnerMedia(mixed $materialId): array
    {
        $id = Support::validPositiveId($materialId);
        if ($id === null) {
            return Support::failure(422, 'ID materi tidak valid.');
        }

        $query = $this->pdo->prepare(
            "SELECT id FROM materials
             WHERE id = :id AND publication_status = 'published' LIMIT 1"
        );
        $query->execute(['id' => $id]);
        if ($query->fetchColumn() === false) {
            return Support::failure(404, 'Materi tidak ditemukan.');
        }

        $media = Support::materialMediaRows($this->pdo, $id);
        return [
            '_http_status' => 200,
            'success' => true,
            'message' => 'Media berhasil diambil.',
            'data' => ['media' => $media, 'total' => count($media)],
        ];
    }

    public function getAdminMedia(mixed $materialId): array
    {
        $id = Support::validPositiveId($materialId);
        if ($id === null) {
            return Support::failure(422, 'ID materi tidak valid.');
        }
        if (!Support::materialExists($this->pdo, $id)) {
            return Support::failure(404, 'Materi tidak ditemukan.');
        }

        $media = Support::materialMediaRows($this->pdo, $id);
        return [
            '_http_status' => 200,
            'success' => true,
            'message' => 'Media materi berhasil diambil.',
            'data' => ['media' => $media, 'total' => count($media)],
        ];
    }

    public function uploadMedia(array $input, array $file, int $adminId): array
    {
        if ($adminId <= 0) {
            return Support::failure(401, 'Identitas Admin tidak valid.');
        }

        $materialId = Support::validPositiveId($input['material_id'] ?? null);
        if ($materialId === null) {
            return Support::failure(422, 'ID materi tidak valid.', [
                'material_id' => ['material_id wajib berupa ID positif.'],
            ]);
        }
        if (!Support::materialExists($this->pdo, $materialId)) {
            return Support::failure(404, 'Materi tidak ditemukan.');
        }

        $fileError = $file['error'] ?? UPLOAD_ERR_NO_FILE;
        if ($fileError !== UPLOAD_ERR_OK) {
            $status = in_array($fileError, [UPLOAD_ERR_INI_SIZE, UPLOAD_ERR_FORM_SIZE], true)
                ? 413
                : 422;
            return Support::failure($status, $this->uploadErrorMessage((int) $fileError));
        }

        $temporaryPath = $file['tmp_name'] ?? null;
        if (!is_string($temporaryPath) || !is_uploaded_file($temporaryPath)) {
            return Support::failure(422, 'File upload tidak valid.');
        }

        $actualSize = filesize($temporaryPath);
        if (!is_int($actualSize) || $actualSize <= 0) {
            return Support::failure(422, 'File kosong atau tidak dapat dibaca.');
        }

        $finfo = new \finfo(FILEINFO_MIME_TYPE);
        $mimeType = $finfo->file($temporaryPath);
        if (!is_string($mimeType) || !isset(self::MIME_EXTENSIONS[$mimeType])) {
            return Support::failure(415, 'Format file tidak didukung. Gunakan JPG, PNG, atau MP4.');
        }

        $fileDefinition = self::MIME_EXTENSIONS[$mimeType];
        $mediaType = $fileDefinition['type'];
        $maxBytes = $mediaType === 'video' ? self::VIDEO_MAX_BYTES : self::IMAGE_MAX_BYTES;
        if ($actualSize > $maxBytes) {
            return Support::failure(413, $mediaType === 'video'
                ? 'Ukuran video maksimal 50 MB.'
                : 'Ukuran gambar maksimal 5 MB.');
        }

        if ($mediaType === 'image') {
            $imageInfo = @getimagesize($temporaryPath);
            if (!is_array($imageInfo) || ($imageInfo['mime'] ?? null) !== $mimeType) {
                return Support::failure(415, 'Isi file gambar tidak valid.');
            }
        } else {
            $handle = fopen($temporaryPath, 'rb');
            $header = $handle !== false ? fread($handle, 12) : false;
            if (is_resource($handle)) {
                fclose($handle);
            }
            if (!is_string($header) || strlen($header) < 12 || substr($header, 4, 4) !== 'ftyp') {
                return Support::failure(415, 'File bukan video MP4 yang valid.');
            }
        }

        $caption = $this->optionalText($input['caption'] ?? null, 255, 'caption');
        $altText = $this->optionalText($input['alt_text'] ?? null, 255, 'alt_text');
        $displayOrder = Support::validUnsignedInt($input['display_order'] ?? 0);
        $isPrimary = $this->parseBoolean($input['is_primary'] ?? false);

        if (isset($caption['error']) || isset($altText['error']) || $displayOrder === null || $isPrimary === null) {
            $errors = [];
            if (isset($caption['error'])) {
                $errors['caption'] = [$caption['error']];
            }
            if (isset($altText['error'])) {
                $errors['alt_text'] = [$altText['error']];
            }
            if ($displayOrder === null) {
                $errors['display_order'] = ['Urutan harus bilangan bulat tidak negatif.'];
            }
            if ($isPrimary === null) {
                $errors['is_primary'] = ['is_primary harus boolean.'];
            }
            return Support::failure(422, 'Metadata media tidak valid.', $errors);
        }

        $storageRoot = dirname(__DIR__, 2) . DIRECTORY_SEPARATOR . 'storage' . DIRECTORY_SEPARATOR . 'materials';
        $materialDirectory = $storageRoot . DIRECTORY_SEPARATOR . $materialId;
        if (!is_dir($materialDirectory) && !mkdir($materialDirectory, 0750, true) && !is_dir($materialDirectory)) {
            throw new RuntimeException('Direktori penyimpanan media tidak dapat dibuat.');
        }

        $filename = bin2hex(random_bytes(16)) . '.' . $fileDefinition['extension'];
        $absolutePath = $materialDirectory . DIRECTORY_SEPARATOR . $filename;
        $relativePath = 'materials/' . $materialId . '/' . $filename;
        $fileMoved = false;

        try {
            $this->pdo->beginTransaction();

            if ($isPrimary) {
                $clearPrimary = $this->pdo->prepare(
                    'UPDATE material_media SET is_primary = 0 WHERE material_id = :material_id'
                );
                $clearPrimary->execute(['material_id' => $materialId]);
            }

            if (!move_uploaded_file($temporaryPath, $absolutePath)) {
                throw new RuntimeException('File gagal dipindahkan ke penyimpanan privat.');
            }
            $fileMoved = true;
            @chmod($absolutePath, 0640);

            $insert = $this->pdo->prepare(
                'INSERT INTO material_media (
                    material_id, media_type, file_path, caption, alt_text,
                    display_order, is_primary
                 ) VALUES (
                    :material_id, :media_type, :file_path, :caption, :alt_text,
                    :display_order, :is_primary
                 )'
            );
            $insert->execute([
                'material_id' => $materialId,
                'media_type' => $mediaType,
                'file_path' => $relativePath,
                'caption' => $caption['value'],
                'alt_text' => $altText['value'],
                'display_order' => $displayOrder,
                'is_primary' => $isPrimary ? 1 : 0,
            ]);
            $mediaId = (int) $this->pdo->lastInsertId();

            Support::markContentChanged($this->pdo, $materialId);
            $publication = Support::publishMaterialIfComplete(
                $this->pdo,
                $materialId,
                $adminId
            );
            if ($publication['publication_status'] === 'published' && $publication['errors'] !== []) {
                $this->pdo->rollBack();
                if (is_file($absolutePath)) {
                    @unlink($absolutePath);
                }
                return Support::failure(
                    422,
                    'Media tidak dapat disimpan karena kelengkapan materi terbit tidak terpenuhi.',
                    $publication['errors']
                );
            }
            Support::logAdminActivity(
                $this->pdo,
                $adminId,
                'material_media_updated',
                'material',
                $materialId,
                'Menambahkan ' . $mediaType . ' pada materi ID ' . $materialId
            );

            $this->pdo->commit();

            return [
                '_http_status' => 201,
                'success' => true,
                'message' => $publication['publication_status'] === 'published'
                    ? 'Media tersimpan dan materi tersedia untuk pelajar.'
                    : 'Media tersimpan. Materi akan tersedia setelah seluruh persyaratan lengkap.',
                'data' => ['media' => [
                    'id' => $mediaId,
                    'material_id' => $materialId,
                    'media_type' => $mediaType,
                    'file_path' => '/api/material-media/file?id=' . $mediaId,
                    'caption' => $caption['value'],
                    'alt_text' => $altText['value'],
                    'display_order' => $displayOrder,
                    'is_primary' => $isPrimary,
                    'content_version_changed' => true,
                ], 'publication_status' => $publication['publication_status'],
                    'publication_errors' => $publication['errors']],
            ];
        } catch (Throwable $exception) {
            Support::rollback($this->pdo);
            if ($fileMoved && is_file($absolutePath)) {
                @unlink($absolutePath);
            }
            throw $exception;
        }
    }

    public function updateMedia(array $input, int $adminId): array
    {
        if ($adminId <= 0) {
            return Support::failure(401, 'Identitas Admin tidak valid.');
        }
        $mediaId = Support::validPositiveId($input['media_id'] ?? null);
        if ($mediaId === null) {
            return Support::failure(422, 'ID media tidak valid.');
        }

        try {
            $this->pdo->beginTransaction();
            $query = $this->pdo->prepare(
                'SELECT id, material_id, caption, alt_text, display_order, is_primary
                 FROM material_media WHERE id = :id FOR UPDATE'
            );
            $query->execute(['id' => $mediaId]);
            $current = $query->fetch(PDO::FETCH_ASSOC);
            if (!$current) {
                $this->pdo->rollBack();
                return Support::failure(404, 'Media tidak ditemukan.');
            }

            $caption = array_key_exists('caption', $input)
                ? $this->optionalText($input['caption'], 255, 'caption')
                : ['value' => $current['caption']];
            $altText = array_key_exists('alt_text', $input)
                ? $this->optionalText($input['alt_text'], 255, 'alt_text')
                : ['value' => $current['alt_text']];
            $displayOrder = array_key_exists('display_order', $input)
                ? Support::validUnsignedInt($input['display_order'])
                : (int) $current['display_order'];
            $isPrimary = array_key_exists('is_primary', $input)
                ? $this->parseBoolean($input['is_primary'])
                : (bool) $current['is_primary'];

            if (isset($caption['error']) || isset($altText['error']) || $displayOrder === null || $isPrimary === null) {
                $this->pdo->rollBack();
                return Support::failure(422, 'Metadata media tidak valid.');
            }

            $changed = $caption['value'] !== $current['caption']
                || $altText['value'] !== $current['alt_text']
                || $displayOrder !== (int) $current['display_order']
                || $isPrimary !== (bool) $current['is_primary'];

            if (!$changed) {
                $this->pdo->commit();
                return [
                    '_http_status' => 200,
                    'success' => true,
                    'message' => 'Tidak ada perubahan metadata media.',
                    'data' => ['media_id' => $mediaId],
                ];
            }

            if ($isPrimary) {
                $clear = $this->pdo->prepare(
                    'UPDATE material_media SET is_primary = 0 WHERE material_id = :material_id AND id <> :id'
                );
                $clear->execute([
                    'material_id' => (int) $current['material_id'],
                    'id' => $mediaId,
                ]);
            }

            $update = $this->pdo->prepare(
                'UPDATE material_media SET caption = :caption,
                    alt_text = :alt_text, display_order = :display_order,
                    is_primary = :is_primary WHERE id = :id'
            );
            $update->execute([
                'caption' => $caption['value'],
                'alt_text' => $altText['value'],
                'display_order' => $displayOrder,
                'is_primary' => $isPrimary ? 1 : 0,
                'id' => $mediaId,
            ]);

            $materialId = (int) $current['material_id'];
            Support::markContentChanged($this->pdo, $materialId);
            $publication = Support::publishMaterialIfComplete(
                $this->pdo,
                $materialId,
                $adminId
            );
            if ($publication['publication_status'] === 'published' && $publication['errors'] !== []) {
                $this->pdo->rollBack();
                return Support::failure(
                    422,
                    'Media tidak dapat diperbarui karena kelengkapan materi terbit tidak terpenuhi.',
                    $publication['errors']
                );
            }
            Support::logAdminActivity(
                $this->pdo,
                $adminId,
                'material_media_updated',
                'material',
                $materialId,
                'Memperbarui metadata media ID ' . $mediaId
            );
            $this->pdo->commit();

            return [
                '_http_status' => 200,
                'success' => true,
                'message' => $publication['publication_status'] === 'published'
                    ? 'Metadata media diperbarui dan materi tersedia untuk pelajar.'
                    : 'Metadata media diperbarui. Materi akan tersedia setelah seluruh persyaratan lengkap.',
                'data' => [
                    'media_id' => $mediaId,
                    'publication_status' => $publication['publication_status'],
                    'publication_errors' => $publication['errors'],
                ],
            ];
        } catch (Throwable $exception) {
            Support::rollback($this->pdo);
            throw $exception;
        }
    }

    /** Returns a private file descriptor for public/index.php to stream. */
    public function getFileForStreaming(mixed $mediaId, bool $isAdmin, ?int $userId = null): array
    {
        $id = Support::validPositiveId($mediaId);
        if ($id === null) {
            return Support::failure(422, 'ID media tidak valid.');
        }

        $sql = 'SELECT mm.id, mm.material_id, mm.file_path, mm.media_type,
                       m.publication_status
                FROM material_media mm
                INNER JOIN materials m ON m.id = mm.material_id
                WHERE mm.id = :id';
        if (!$isAdmin) {
            // Media dari materi withdrawn tetap dapat ditampilkan jika masih
            // dipakai oleh pertanyaan/opsi pada versi kuis yang published.
            $sql .= " AND (
                m.publication_status = 'published'
                OR (
                    mm.media_type = 'image'
                    AND EXISTS (
                        SELECT 1
                        FROM questions q
                        INNER JOIN quiz_versions qv
                            ON qv.id = q.quiz_version_id
                           AND qv.publication_status = 'published'
                        WHERE q.media_id = mm.id
                    )
                )
                OR (
                    mm.media_type = 'image'
                    AND EXISTS (
                        SELECT 1
                        FROM question_options qo
                        INNER JOIN questions q
                            ON q.id = qo.question_id
                        INNER JOIN quiz_versions qv
                            ON qv.id = q.quiz_version_id
                           AND qv.publication_status = 'published'
                        WHERE qo.media_id = mm.id
                    )
                )
                OR (
                    mm.media_type = 'image'
                    AND EXISTS (
                        SELECT 1
                        FROM questions q
                        INNER JOIN quiz_attempts qa
                            ON qa.quiz_version_id = q.quiz_version_id
                        WHERE q.media_id = mm.id
                          AND qa.user_id = :quiz_question_user_id
                    )
                )
                OR (
                    mm.media_type = 'image'
                    AND EXISTS (
                        SELECT 1
                        FROM question_options qo
                        INNER JOIN questions q
                            ON q.id = qo.question_id
                        INNER JOIN quiz_attempts qa
                            ON qa.quiz_version_id = q.quiz_version_id
                        WHERE qo.media_id = mm.id
                          AND qa.user_id = :quiz_option_user_id
                    )
                )
            )";
        }
        $sql .= ' LIMIT 1';

        $query = $this->pdo->prepare($sql);
        $parameters = ['id' => $id];
        if (!$isAdmin) {
            $parameters['quiz_question_user_id'] = max(0, $userId ?? 0);
            $parameters['quiz_option_user_id'] = max(0, $userId ?? 0);
        }
        $query->execute($parameters);
        $media = $query->fetch(PDO::FETCH_ASSOC);
        if (!$media) {
            return Support::failure(404, 'Media tidak ditemukan.');
        }

        $relativePath = (string) $media['file_path'];
        if (!preg_match('#^materials/[1-9][0-9]*/[a-f0-9]{32}\.(jpg|png|webp|mp4)$#D', $relativePath)) {
            return Support::failure(404, 'File media tidak ditemukan.');
        }

        $storageRoot = realpath(dirname(__DIR__, 2) . DIRECTORY_SEPARATOR . 'storage' . DIRECTORY_SEPARATOR . 'materials');
        $absolutePath = realpath(dirname(__DIR__, 2) . DIRECTORY_SEPARATOR . 'storage' . DIRECTORY_SEPARATOR . str_replace('/', DIRECTORY_SEPARATOR, $relativePath));
        if (
            $storageRoot === false ||
            $absolutePath === false ||
            !str_starts_with($absolutePath, $storageRoot . DIRECTORY_SEPARATOR) ||
            !is_file($absolutePath)
        ) {
            return Support::failure(404, 'File media tidak ditemukan.');
        }

        $extension = strtolower(pathinfo($absolutePath, PATHINFO_EXTENSION));
        $mime = match ($extension) {
            'jpg' => 'image/jpeg',
            'png' => 'image/png',
            'webp' => 'image/webp',
            'mp4' => 'video/mp4',
            default => 'application/octet-stream',
        };

        return [
            '_http_status' => 200,
            '_file_response' => [
                'path' => $absolutePath,
                'mime' => $mime,
                'filename' => 'isyaratqu-media-' . $id . '.' . $extension,
            ],
        ];
    }

    /** Rechecks the signed ticket owner's active role and current media access. */
    public function getFileForSignedStreaming(array $claims): array
    {
        $userId = (int) ($claims['user_id'] ?? 0);
        $role = ($claims['admin'] ?? 0) === 1 ? 'admin' : 'learner';
        if ($userId <= 0) {
            return Support::failure(401, 'Akses streaming tidak valid.');
        }

        $query = $this->pdo->prepare(
            'SELECT 1 FROM users u
             INNER JOIN user_roles ur ON ur.user_id = u.id
             INNER JOIN roles r ON r.id = ur.role_id
             WHERE u.id = :user_id AND u.account_status = \'active\'
               AND r.name = :role LIMIT 1'
        );
        $query->execute(['user_id' => $userId, 'role' => $role]);
        if ($query->fetchColumn() === false) {
            return Support::failure(401, 'Sesi pengguna tidak lagi aktif.');
        }

        return $this->getFileForStreaming(
            $claims['id'] ?? null,
            $role === 'admin',
            $userId
        );
    }

    private function optionalText(mixed $value, int $maxLength, string $field): array
    {
        if ($value === null || $value === '') {
            return ['value' => null];
        }
        if (!is_string($value) || Support::textLength(trim($value)) > $maxLength) {
            return ['error' => $field . ' maksimal ' . $maxLength . ' karakter.'];
        }
        return ['value' => trim($value)];
    }

    private function parseBoolean(mixed $value): ?bool
    {
        if (is_bool($value)) {
            return $value;
        }
        if ($value === 1 || $value === '1' || $value === 'true') {
            return true;
        }
        if ($value === 0 || $value === '0' || $value === 'false' || $value === null || $value === '') {
            return false;
        }
        return null;
    }

    private function uploadErrorMessage(int $error): string
    {
        return match ($error) {
            UPLOAD_ERR_INI_SIZE, UPLOAD_ERR_FORM_SIZE => 'Ukuran file melebihi batas upload server.',
            UPLOAD_ERR_PARTIAL => 'File hanya terunggah sebagian.',
            UPLOAD_ERR_NO_FILE => 'File media wajib dipilih.',
            UPLOAD_ERR_NO_TMP_DIR => 'Folder sementara upload tidak tersedia.',
            UPLOAD_ERR_CANT_WRITE => 'Server gagal menyimpan file sementara.',
            UPLOAD_ERR_EXTENSION => 'Upload dihentikan oleh konfigurasi PHP.',
            default => 'Terjadi kesalahan saat upload file.',
        };
    }
}
