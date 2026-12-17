<?php

declare(strict_types=1);

namespace IsyaratQu\Services;

use IsyaratQu\Support\MaterialContentSupport as Support;
use PDO;
use Throwable;

/** Provides legacy review history and material withdrawal. */
final class ReviewService
{
    public function __construct(private readonly PDO $pdo)
    {
    }

    public function getReviews(mixed $materialId): array
    {
        $id = Support::validPositiveId($materialId);
        if ($id === null) {
            return Support::failure(422, 'ID materi tidak valid.');
        }
        if (!Support::materialExists($this->pdo, $id)) {
            return Support::failure(404, 'Materi tidak ditemukan.');
        }

        $query = $this->pdo->prepare(
            'SELECT r.id, r.material_id, r.reviewer_id,
                    u.display_name AS reviewer_name, r.review_status,
                    r.reviewed_version, r.notes, r.reviewed_at
             FROM material_reviews r
             INNER JOIN users u ON u.id = r.reviewer_id
             WHERE r.material_id = :material_id
             ORDER BY r.reviewed_at DESC, r.id DESC'
        );
        $query->execute(['material_id' => $id]);

        $reviews = array_map(
            static fn (array $row): array => [
                'id' => (int) $row['id'],
                'material_id' => (int) $row['material_id'],
                'reviewer' => [
                    'id' => (int) $row['reviewer_id'],
                    'display_name' => $row['reviewer_name'],
                ],
                'review_status' => $row['review_status'],
                'reviewed_version' => (int) $row['reviewed_version'],
                'notes' => $row['notes'],
                'reviewed_at' => $row['reviewed_at'],
            ],
            $query->fetchAll(PDO::FETCH_ASSOC)
        );

        return [
            '_http_status' => 200,
            'success' => true,
            'message' => 'Riwayat telaah historis berhasil diambil.',
            'data' => ['reviews' => $reviews, 'total' => count($reviews)],
        ];
    }

    public function createReview(array $input, int $adminId): array
    {
        if ($adminId <= 0) {
            return Support::failure(401, 'Identitas Admin tidak valid.');
        }

        return Support::failure(
            410,
            'Telaah manual tidak digunakan. Materi diterbitkan otomatis setelah persyaratan lengkap.'
        );
    }

    public function publish(mixed $materialId, int $adminId): array
    {
        if ($adminId <= 0) {
            return Support::failure(401, 'Identitas Admin tidak valid.');
        }

        return Support::failure(
            410,
            'Publikasi manual tidak digunakan. Materi diterbitkan otomatis setelah persyaratan lengkap.'
        );
    }

    public function withdraw(array $input, int $adminId): array
    {
        if ($adminId <= 0) {
            return Support::failure(401, 'Identitas Admin tidak valid.');
        }
        $id = Support::validPositiveId($input['material_id'] ?? null);
        if ($id === null) {
            return Support::failure(422, 'ID materi tidak valid.');
        }
        $reason = $input['reason'] ?? null;
        if (!is_string($reason) || trim($reason) === '') {
            return Support::failure(422, 'Alasan penarikan wajib diisi.', [
                'reason' => ['Alasan penarikan tidak boleh kosong.'],
            ]);
        }

        try {
            $this->pdo->beginTransaction();
            $query = $this->pdo->prepare(
                'SELECT id, title, publication_status FROM materials WHERE id = :id FOR UPDATE'
            );
            $query->execute(['id' => $id]);
            $material = $query->fetch(PDO::FETCH_ASSOC);
            if (!$material) {
                $this->pdo->rollBack();
                return Support::failure(404, 'Materi tidak ditemukan.');
            }
            if ($material['publication_status'] !== 'published') {
                $this->pdo->rollBack();
                return Support::failure(409, 'Hanya materi published yang dapat ditarik.');
            }

            $update = $this->pdo->prepare(
                "UPDATE materials SET publication_status = 'withdrawn' WHERE id = :id"
            );
            $update->execute(['id' => $id]);

            Support::logAdminActivity(
                $this->pdo,
                $adminId,
                'material_withdrawn',
                'material',
                $id,
                'Menarik materi. Alasan: ' . trim($reason)
            );
            $this->pdo->commit();

            return [
                '_http_status' => 200,
                'success' => true,
                'message' => 'Materi berhasil ditarik.',
                'data' => ['material_id' => $id, 'publication_status' => 'withdrawn'],
            ];
        } catch (Throwable $exception) {
            Support::rollback($this->pdo);
            throw $exception;
        }
    }
}
