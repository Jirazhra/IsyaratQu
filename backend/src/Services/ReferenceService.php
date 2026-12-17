<?php

declare(strict_types=1);

namespace IsyaratQu\Services;

use IsyaratQu\Support\MaterialContentSupport as Support;
use PDO;
use Throwable;

/** Manages traceable source references for learning materials. */
final class ReferenceService
{
    public function __construct(private readonly PDO $pdo)
    {
    }

    public function getLearnerReferences(mixed $materialId): array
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
        $references = Support::materialReferenceRows($this->pdo, $id);
        return [
            '_http_status' => 200,
            'success' => true,
            'message' => 'Referensi berhasil diambil.',
            'data' => ['references' => $references, 'total' => count($references)],
        ];
    }

    public function getAdminReferences(mixed $materialId): array
    {
        $id = Support::validPositiveId($materialId);
        if ($id === null) {
            return Support::failure(422, 'ID materi tidak valid.');
        }
        if (!Support::materialExists($this->pdo, $id)) {
            return Support::failure(404, 'Materi tidak ditemukan.');
        }
        $references = Support::materialReferenceRows($this->pdo, $id);
        return [
            '_http_status' => 200,
            'success' => true,
            'message' => 'Referensi materi berhasil diambil.',
            'data' => ['references' => $references, 'total' => count($references)],
        ];
    }

    public function createReference(array $input, int $adminId): array
    {
        if ($adminId <= 0) {
            return Support::failure(401, 'Identitas Admin tidak valid.');
        }
        $validation = $this->validateReference($input, false);
        if ($validation['errors'] !== []) {
            return Support::failure(422, 'Validasi referensi gagal.', $validation['errors']);
        }
        $values = $validation['values'];
        if (!Support::materialExists($this->pdo, $values['material_id'])) {
            return Support::failure(404, 'Materi tidak ditemukan.');
        }

        try {
            $this->pdo->beginTransaction();
            $insert = $this->pdo->prepare(
                'INSERT INTO material_references (
                    material_id, source_title, institution, publication_year,
                    page_number, notes
                 ) VALUES (
                    :material_id, :source_title, :institution, :publication_year,
                    :page_number, :notes
                 )'
            );
            $insert->execute($values);
            $referenceId = (int) $this->pdo->lastInsertId();

            Support::markContentChanged($this->pdo, $values['material_id']);
            $publication = Support::publishMaterialIfComplete(
                $this->pdo,
                $values['material_id'],
                $adminId
            );
            if ($publication['publication_status'] === 'published' && $publication['errors'] !== []) {
                $this->pdo->rollBack();
                return Support::failure(
                    422,
                    'Perubahan rujukan tidak memenuhi kelengkapan materi terbit.',
                    $publication['errors']
                );
            }
            Support::logAdminActivity(
                $this->pdo,
                $adminId,
                'material_reference_updated',
                'material',
                $values['material_id'],
                'Menambahkan referensi materi ID ' . $values['material_id']
            );
            $this->pdo->commit();

            return [
                '_http_status' => 201,
                'success' => true,
                'message' => $publication['publication_status'] === 'published'
                    ? 'Referensi tersimpan dan materi tersedia untuk pelajar.'
                    : 'Referensi tersimpan. Materi akan tersedia setelah seluruh persyaratan lengkap.',
                'data' => [
                    'reference' => ['id' => $referenceId] + $values,
                    'publication_status' => $publication['publication_status'],
                    'publication_errors' => $publication['errors'],
                ],
            ];
        } catch (Throwable $exception) {
            Support::rollback($this->pdo);
            throw $exception;
        }
    }

    public function updateReference(array $input, int $adminId): array
    {
        if ($adminId <= 0) {
            return Support::failure(401, 'Identitas Admin tidak valid.');
        }
        $referenceId = Support::validPositiveId($input['reference_id'] ?? null);
        if ($referenceId === null) {
            return Support::failure(422, 'ID referensi tidak valid.');
        }

        try {
            $this->pdo->beginTransaction();
            $currentQuery = $this->pdo->prepare(
                'SELECT id, material_id, source_title, institution,
                        publication_year, page_number, notes
                 FROM material_references WHERE id = :id FOR UPDATE'
            );
            $currentQuery->execute(['id' => $referenceId]);
            $current = $currentQuery->fetch(PDO::FETCH_ASSOC);
            if (!$current) {
                $this->pdo->rollBack();
                return Support::failure(404, 'Referensi tidak ditemukan.');
            }

            $merged = $input;
            foreach (['source_title', 'institution', 'publication_year', 'page_number', 'notes'] as $field) {
                if (!array_key_exists($field, $merged)) {
                    $merged[$field] = $current[$field];
                }
            }
            $merged['material_id'] = (int) $current['material_id'];
            $validation = $this->validateReference($merged, true);
            if ($validation['errors'] !== []) {
                $this->pdo->rollBack();
                return Support::failure(422, 'Validasi referensi gagal.', $validation['errors']);
            }
            $values = $validation['values'];

            $changed = false;
            foreach (['source_title', 'institution', 'publication_year', 'page_number', 'notes'] as $field) {
                $old = $current[$field];
                $new = $values[$field];
                if ($field === 'publication_year' && $old !== null) {
                    $old = (int) $old;
                }
                if ($old !== $new) {
                    $changed = true;
                    break;
                }
            }

            if (!$changed) {
                $this->pdo->commit();
                return [
                    '_http_status' => 200,
                    'success' => true,
                    'message' => 'Tidak ada perubahan pada referensi.',
                    'data' => ['reference_id' => $referenceId],
                ];
            }

            $update = $this->pdo->prepare(
                'UPDATE material_references SET
                    source_title = :source_title,
                    institution = :institution,
                    publication_year = :publication_year,
                    page_number = :page_number,
                    notes = :notes
                 WHERE id = :id'
            );
            $update->execute([
                'source_title' => $values['source_title'],
                'institution' => $values['institution'],
                'publication_year' => $values['publication_year'],
                'page_number' => $values['page_number'],
                'notes' => $values['notes'],
                'id' => $referenceId,
            ]);

            Support::markContentChanged($this->pdo, (int) $current['material_id']);
            $publication = Support::publishMaterialIfComplete(
                $this->pdo,
                (int) $current['material_id'],
                $adminId
            );
            if ($publication['publication_status'] === 'published' && $publication['errors'] !== []) {
                $this->pdo->rollBack();
                return Support::failure(
                    422,
                    'Perubahan rujukan tidak memenuhi kelengkapan materi terbit.',
                    $publication['errors']
                );
            }
            Support::logAdminActivity(
                $this->pdo,
                $adminId,
                'material_reference_updated',
                'material',
                (int) $current['material_id'],
                'Memperbarui referensi ID ' . $referenceId
            );
            $this->pdo->commit();

            return [
                '_http_status' => 200,
                'success' => true,
                'message' => $publication['publication_status'] === 'published'
                    ? 'Referensi diperbarui dan materi tersedia untuk pelajar.'
                    : 'Referensi diperbarui. Materi akan tersedia setelah seluruh persyaratan lengkap.',
                'data' => [
                    'reference_id' => $referenceId,
                    'publication_status' => $publication['publication_status'],
                    'publication_errors' => $publication['errors'],
                ],
            ];
        } catch (Throwable $exception) {
            Support::rollback($this->pdo);
            throw $exception;
        }
    }

    private function validateReference(array $input, bool $update): array
    {
        $errors = [];
        $materialId = Support::validPositiveId($input['material_id'] ?? null);
        if ($materialId === null) {
            $errors['material_id'][] = 'material_id wajib berupa ID positif.';
        }

        $sourceTitle = $input['source_title'] ?? null;
        if (!is_string($sourceTitle) || trim($sourceTitle) === '' || Support::textLength(trim($sourceTitle)) > 255) {
            $errors['source_title'][] = 'Judul sumber wajib diisi dan maksimal 255 karakter.';
        }

        $institution = $input['institution'] ?? null;
        if ($institution !== null && $institution !== '' && (!is_string($institution) || Support::textLength(trim($institution)) > 150)) {
            $errors['institution'][] = 'Institusi maksimal 150 karakter.';
        }

        $year = $input['publication_year'] ?? null;
        if ($year !== null && $year !== '') {
            if ((!is_int($year) && !(is_string($year) && ctype_digit($year))) || (int) $year < 1901 || (int) $year > 2155) {
                $errors['publication_year'][] = 'Tahun terbit harus antara 1901 dan 2155.';
            } else {
                $year = (int) $year;
            }
        } else {
            $year = null;
        }

        $page = $input['page_number'] ?? null;
        if ($page !== null && $page !== '' && (!is_string($page) || Support::textLength(trim($page)) > 30)) {
            $errors['page_number'][] = 'Nomor halaman maksimal 30 karakter.';
        }

        $notes = $input['notes'] ?? null;
        if ($notes !== null && !is_string($notes)) {
            $errors['notes'][] = 'Catatan harus berupa teks.';
        }

        return [
            'errors' => $errors,
            'values' => [
                'material_id' => $materialId,
                'source_title' => is_string($sourceTitle) ? trim($sourceTitle) : $sourceTitle,
                'institution' => is_string($institution) ? trim($institution) : null,
                'publication_year' => $year,
                'page_number' => is_string($page) ? trim($page) : null,
                'notes' => is_string($notes) ? trim($notes) : null,
            ],
        ];
    }
}
