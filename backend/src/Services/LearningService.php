<?php

declare(strict_types=1);

namespace IsyaratQu\Services;

use IsyaratQu\Support\MaterialContentSupport as Support;
use PDO;
use Throwable;

/** Mengelola progres materi dan catatan sesi praktik Learner. */
final class LearningService
{
    public function __construct(private readonly PDO $pdo)
    {
    }

    /** Mengambil ringkasan belajar, kuis, dan praktik milik satu Learner. */
    public function getProgress(int $userId): array
    {
        if ($userId <= 0) {
            return Support::failure(401, 'Identitas pengguna tidak valid.');
        }

        $materialSummary = $this->pdo->prepare(
            "SELECT
                COUNT(*) AS total_materials,
                SUM(CASE WHEN ump.progress_status = 'completed' THEN 1 ELSE 0 END) AS completed_materials,
                SUM(CASE WHEN ump.progress_status = 'in_progress' THEN 1 ELSE 0 END) AS in_progress_materials
             FROM materials m
             LEFT JOIN user_material_progress ump
                ON ump.material_id = m.id AND ump.user_id = :user_id
             WHERE m.publication_status = 'published'"
        );
        $materialSummary->execute(['user_id' => $userId]);
        $material = $materialSummary->fetch(PDO::FETCH_ASSOC) ?: [];

        $totalMaterials = (int) ($material['total_materials'] ?? 0);
        $completedMaterials = (int) ($material['completed_materials'] ?? 0);
        $inProgressMaterials = (int) ($material['in_progress_materials'] ?? 0);

        $quizSummary = $this->pdo->prepare(
            "SELECT
                COUNT(*) AS total_attempts,
                SUM(CASE WHEN attempt_status = 'completed' THEN 1 ELSE 0 END) AS completed_attempts,
                AVG(CASE WHEN attempt_status = 'completed' THEN score ELSE NULL END) AS average_score
             FROM quiz_attempts
             WHERE user_id = :user_id"
        );
        $quizSummary->execute(['user_id' => $userId]);
        $quiz = $quizSummary->fetch(PDO::FETCH_ASSOC) ?: [];

        $practiceSummary = $this->pdo->prepare(
            'SELECT
                COUNT(*) AS total_sessions,
                SUM(CASE WHEN ended_at IS NOT NULL THEN 1 ELSE 0 END) AS completed_sessions,
                COALESCE(SUM(duration_seconds), 0) AS total_duration_seconds
             FROM practice_sessions
             WHERE user_id = :user_id'
        );
        $practiceSummary->execute(['user_id' => $userId]);
        $practice = $practiceSummary->fetch(PDO::FETCH_ASSOC) ?: [];

        $latestMaterials = $this->pdo->prepare(
            "SELECT
                m.id AS material_id,
                m.title,
                ump.progress_status,
                ump.first_opened_at,
                ump.completed_at,
                ump.updated_at,
                m.publication_status
             FROM user_material_progress ump
             INNER JOIN materials m ON m.id = ump.material_id
             WHERE ump.user_id = :user_id
             ORDER BY ump.updated_at DESC, ump.id DESC
             LIMIT 5"
        );
        $latestMaterials->execute(['user_id' => $userId]);

        $latestQuizzes = $this->pdo->prepare(
            'SELECT
                qa.id AS attempt_id,
                q.id AS quiz_id,
                q.title AS quiz_title,
                qv.version_number,
                qa.attempt_number,
                qa.attempt_status,
                qa.total_questions,
                qa.correct_answers,
                qa.score,
                qa.started_at,
                qa.completed_at
             FROM quiz_attempts qa
             INNER JOIN quiz_versions qv ON qv.id = qa.quiz_version_id
             INNER JOIN quizzes q ON q.id = qv.quiz_id
             WHERE qa.user_id = :user_id
             ORDER BY qa.started_at DESC, qa.id DESC
             LIMIT 5'
        );
        $latestQuizzes->execute(['user_id' => $userId]);

        $latestPractice = $this->pdo->prepare(
            'SELECT
                ps.id AS session_id,
                ps.material_id,
                m.title AS material_title,
                ps.practice_type,
                ps.assessment_status,
                ps.started_at,
                ps.ended_at,
                ps.duration_seconds
             FROM practice_sessions ps
             INNER JOIN materials m ON m.id = ps.material_id
             WHERE ps.user_id = :user_id
             ORDER BY ps.started_at DESC, ps.id DESC
             LIMIT 5'
        );
        $latestPractice->execute(['user_id' => $userId]);

        return [
            '_http_status' => 200,
            'success' => true,
            'message' => 'Progres belajar berhasil diambil.',
            'data' => [
                'materials' => [
                    'total' => $totalMaterials,
                    'completed' => $completedMaterials,
                    'in_progress' => $inProgressMaterials,
                    'not_started' => max(0, $totalMaterials - $completedMaterials - $inProgressMaterials),
                    'recent' => $latestMaterials->fetchAll(PDO::FETCH_ASSOC),
                ],
                'quizzes' => [
                    'total_attempts' => (int) ($quiz['total_attempts'] ?? 0),
                    'completed_attempts' => (int) ($quiz['completed_attempts'] ?? 0),
                    'average_score' => $quiz['average_score'] === null
                        ? null
                        : round((float) $quiz['average_score'], 2),
                    'recent' => $latestQuizzes->fetchAll(PDO::FETCH_ASSOC),
                ],
                'practice' => [
                    'total_sessions' => (int) ($practice['total_sessions'] ?? 0),
                    'completed_sessions' => (int) ($practice['completed_sessions'] ?? 0),
                    'total_duration_seconds' => (int) ($practice['total_duration_seconds'] ?? 0),
                    'recent' => $latestPractice->fetchAll(PDO::FETCH_ASSOC),
                ],
            ],
        ];
    }

    /** Admin dapat membuka laporan progres milik satu pengguna. */
    public function getAdminUserProgress(mixed $targetUserId): array
    {
        $id = Support::validPositiveId($targetUserId);
        if ($id === null) {
            return Support::failure(422, 'ID pengguna tidak valid.');
        }

        $userQuery = $this->pdo->prepare(
            'SELECT id, username, display_name, account_status
             FROM users WHERE id = :user_id LIMIT 1'
        );
        $userQuery->execute(['user_id' => $id]);
        $user = $userQuery->fetch(PDO::FETCH_ASSOC);
        if (!$user) {
            return Support::failure(404, 'Pengguna tidak ditemukan.');
        }

        $progress = $this->getProgress($id);
        if (($progress['success'] ?? false) !== true) {
            return $progress;
        }

        $progress['message'] = 'Laporan progres pengguna berhasil diambil.';
        $progress['data']['user'] = [
            'id' => (int) $user['id'],
            'username' => $user['username'],
            'display_name' => $user['display_name'],
            'account_status' => $user['account_status'],
        ];
        return $progress;
    }

    /** Mengambil status materi published, termasuk status not_started. */
    public function getMaterialProgress(int $userId, mixed $materialId = null): array
    {
        if ($userId <= 0) {
            return Support::failure(401, 'Identitas pengguna tidak valid.');
        }

        $id = null;
        if ($materialId !== null && $materialId !== '') {
            $id = Support::validPositiveId($materialId);
            if ($id === null) {
                return Support::failure(422, 'ID materi tidak valid.');
            }
        }

        $sql = "SELECT
                    m.id AS material_id,
                    m.title,
                    COALESCE(ump.progress_status, 'not_started') AS progress_status,
                    ump.first_opened_at,
                    ump.completed_at,
                    ump.updated_at,
                    m.publication_status
                FROM materials m
                LEFT JOIN user_material_progress ump
                    ON ump.material_id = m.id AND ump.user_id = :user_id
                WHERE (m.publication_status = 'published' OR ump.id IS NOT NULL)";
        $params = ['user_id' => $userId];

        if ($id !== null) {
            $sql .= ' AND m.id = :material_id';
            $params['material_id'] = $id;
        }

        $sql .= ' ORDER BY m.display_order ASC, m.id ASC';
        $query = $this->pdo->prepare($sql);
        $query->execute($params);
        $rows = $query->fetchAll(PDO::FETCH_ASSOC);

        if ($id !== null && $rows === []) {
            return Support::failure(404, 'Materi tidak ditemukan atau belum diterbitkan.');
        }

        return [
            '_http_status' => 200,
            'success' => true,
            'message' => 'Progres materi berhasil diambil.',
            'data' => [
                'materials' => array_map([$this, 'formatProgressRow'], $rows),
                'total' => count($rows),
            ],
        ];
    }

    /** Menandai bahwa Learner mulai mempelajari materi. */
    public function openMaterial(int $userId, mixed $materialId): array
    {
        $id = Support::validPositiveId($materialId);
        if ($userId <= 0) {
            return Support::failure(401, 'Identitas pengguna tidak valid.');
        }
        if ($id === null) {
            return Support::failure(422, 'ID materi tidak valid.');
        }
        if (!$this->isPublishedMaterial($id)) {
            return Support::failure(404, 'Materi tidak ditemukan atau belum diterbitkan.');
        }

        $query = $this->pdo->prepare(
            "INSERT INTO user_material_progress
                (user_id, material_id, progress_status, first_opened_at)
             VALUES
                (:user_id, :material_id, 'in_progress', CURRENT_TIMESTAMP)
             ON DUPLICATE KEY UPDATE
                progress_status = CASE
                    WHEN progress_status = 'completed' THEN 'completed'
                    ELSE 'in_progress'
                END,
                first_opened_at = COALESCE(first_opened_at, CURRENT_TIMESTAMP)"
        );
        $query->execute([
            'user_id' => $userId,
            'material_id' => $id,
        ]);

        return $this->getOneMaterialProgress($userId, $id, 'Materi berhasil dibuka dan progres diperbarui.');
    }

    /** Menyelesaikan materi hanya setelah Learner memilih tindakan selesai. */
    public function completeMaterial(int $userId, mixed $materialId): array
    {
        $id = Support::validPositiveId($materialId);
        if ($userId <= 0) {
            return Support::failure(401, 'Identitas pengguna tidak valid.');
        }
        if ($id === null) {
            return Support::failure(422, 'ID materi tidak valid.');
        }
        if (!$this->isPublishedMaterial($id)) {
            return Support::failure(404, 'Materi tidak ditemukan atau belum diterbitkan.');
        }

        $query = $this->pdo->prepare(
            "INSERT INTO user_material_progress
                (user_id, material_id, progress_status, first_opened_at, completed_at)
             VALUES
                (:user_id, :material_id, 'completed', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
             ON DUPLICATE KEY UPDATE
                progress_status = 'completed',
                first_opened_at = COALESCE(first_opened_at, CURRENT_TIMESTAMP),
                completed_at = COALESCE(completed_at, CURRENT_TIMESTAMP)"
        );
        $query->execute([
            'user_id' => $userId,
            'material_id' => $id,
        ]);

        return $this->getOneMaterialProgress($userId, $id, 'Materi berhasil ditandai selesai.');
    }

    /** Membuat sesi praktik tanpa memberikan penilaian ketepatan gerakan. */
    public function startPracticeSession(int $userId, array $input): array
    {
        $materialId = Support::validPositiveId($input['material_id'] ?? null);
        $practiceType = $input['practice_type'] ?? null;

        if ($userId <= 0) {
            return Support::failure(401, 'Identitas pengguna tidak valid.');
        }
        if ($materialId === null) {
            return Support::failure(422, 'ID materi tidak valid.');
        }
        if (!is_string($practiceType) || !in_array($practiceType, ['camera', 'guided'], true)) {
            return Support::failure(422, 'Jenis praktik tidak valid.', [
                'practice_type' => ['Gunakan camera atau guided.'],
            ]);
        }
        if (!$this->isPublishedMaterial($materialId)) {
            return Support::failure(404, 'Materi tidak ditemukan atau belum diterbitkan.');
        }

        $query = $this->pdo->prepare(
            "INSERT INTO practice_sessions
                (user_id, material_id, practice_type, assessment_status)
             VALUES
                (:user_id, :material_id, :practice_type, 'not_assessed')"
        );
        $query->execute([
            'user_id' => $userId,
            'material_id' => $materialId,
            'practice_type' => $practiceType,
        ]);

        $sessionId = (int) $this->pdo->lastInsertId();
        $session = $this->getPracticeSessionRow($userId, $sessionId);

        return [
            '_http_status' => 201,
            'success' => true,
            'message' => 'Sesi praktik berhasil dimulai.',
            'data' => ['session' => $session],
        ];
    }

    /** Mengakhiri sesi praktik dan menghitung durasi berdasarkan waktu server. */
    public function endPracticeSession(int $userId, mixed $sessionId): array
    {
        $id = Support::validPositiveId($sessionId);
        if ($userId <= 0) {
            return Support::failure(401, 'Identitas pengguna tidak valid.');
        }
        if ($id === null) {
            return Support::failure(422, 'ID sesi praktik tidak valid.');
        }

        try {
            $this->pdo->beginTransaction();
            $query = $this->pdo->prepare(
                'SELECT id, ended_at
                 FROM practice_sessions
                 WHERE id = :session_id AND user_id = :user_id
                 FOR UPDATE'
            );
            $query->execute([
                'session_id' => $id,
                'user_id' => $userId,
            ]);
            $session = $query->fetch(PDO::FETCH_ASSOC);

            if (!$session) {
                $this->pdo->rollBack();
                return Support::failure(404, 'Sesi praktik tidak ditemukan.');
            }
            if ($session['ended_at'] !== null) {
                $this->pdo->rollBack();
                return Support::failure(409, 'Sesi praktik sudah diakhiri.');
            }

            $update = $this->pdo->prepare(
                'UPDATE practice_sessions
                 SET ended_at = CURRENT_TIMESTAMP,
                     duration_seconds = GREATEST(0, TIMESTAMPDIFF(SECOND, started_at, CURRENT_TIMESTAMP)),
                     assessment_status = \'not_assessed\'
                 WHERE id = :session_id AND user_id = :user_id'
            );
            $update->execute([
                'session_id' => $id,
                'user_id' => $userId,
            ]);
            $this->pdo->commit();

            return [
                '_http_status' => 200,
                'success' => true,
                'message' => 'Sesi praktik berhasil diakhiri.',
                'data' => ['session' => $this->getPracticeSessionRow($userId, $id)],
            ];
        } catch (Throwable $exception) {
            Support::rollback($this->pdo);
            throw $exception;
        }
    }

    /** Mengambil riwayat sesi praktik milik Learner yang sedang login. */
    public function getPracticeSessions(int $userId, mixed $materialId = null): array
    {
        if ($userId <= 0) {
            return Support::failure(401, 'Identitas pengguna tidak valid.');
        }

        $id = null;
        if ($materialId !== null && $materialId !== '') {
            $id = Support::validPositiveId($materialId);
            if ($id === null) {
                return Support::failure(422, 'ID materi tidak valid.');
            }
        }

        $sql = 'SELECT
                    ps.id AS session_id,
                    ps.material_id,
                    m.title AS material_title,
                    ps.practice_type,
                    ps.assessment_status,
                    ps.started_at,
                    ps.ended_at,
                    ps.duration_seconds
                FROM practice_sessions ps
                INNER JOIN materials m ON m.id = ps.material_id
                WHERE ps.user_id = :user_id';
        $params = ['user_id' => $userId];

        if ($id !== null) {
            $sql .= ' AND ps.material_id = :material_id';
            $params['material_id'] = $id;
        }

        $sql .= ' ORDER BY ps.started_at DESC, ps.id DESC LIMIT 100';
        $query = $this->pdo->prepare($sql);
        $query->execute($params);
        $rows = $query->fetchAll(PDO::FETCH_ASSOC);

        return [
            '_http_status' => 200,
            'success' => true,
            'message' => 'Riwayat praktik berhasil diambil.',
            'data' => [
                'sessions' => array_map([$this, 'formatPracticeRow'], $rows),
                'total' => count($rows),
            ],
        ];
    }

    private function isPublishedMaterial(int $materialId): bool
    {
        $query = $this->pdo->prepare(
            "SELECT id FROM materials
             WHERE id = :material_id AND publication_status = 'published'
             LIMIT 1"
        );
        $query->execute(['material_id' => $materialId]);
        return $query->fetchColumn() !== false;
    }

    private function getOneMaterialProgress(int $userId, int $materialId, string $message): array
    {
        $query = $this->pdo->prepare(
            "SELECT
                m.id AS material_id,
                m.title,
                ump.progress_status,
                ump.first_opened_at,
                ump.completed_at,
                ump.updated_at,
                m.publication_status
             FROM user_material_progress ump
             INNER JOIN materials m ON m.id = ump.material_id
             WHERE ump.user_id = :user_id AND ump.material_id = :material_id
             LIMIT 1"
        );
        $query->execute([
            'user_id' => $userId,
            'material_id' => $materialId,
        ]);
        $row = $query->fetch(PDO::FETCH_ASSOC);

        return [
            '_http_status' => 200,
            'success' => true,
            'message' => $message,
            'data' => ['material' => $row ? $this->formatProgressRow($row) : null],
        ];
    }

    private function getPracticeSessionRow(int $userId, int $sessionId): ?array
    {
        $query = $this->pdo->prepare(
            'SELECT
                ps.id AS session_id,
                ps.material_id,
                m.title AS material_title,
                ps.practice_type,
                ps.assessment_status,
                ps.started_at,
                ps.ended_at,
                ps.duration_seconds
             FROM practice_sessions ps
             INNER JOIN materials m ON m.id = ps.material_id
             WHERE ps.id = :session_id AND ps.user_id = :user_id
             LIMIT 1'
        );
        $query->execute([
            'session_id' => $sessionId,
            'user_id' => $userId,
        ]);
        $row = $query->fetch(PDO::FETCH_ASSOC);
        return $row ? $this->formatPracticeRow($row) : null;
    }

    private function formatProgressRow(array $row): array
    {
        return [
            'material_id' => (int) $row['material_id'],
            'title' => $row['title'],
            'progress_status' => $row['progress_status'],
            'publication_status' => $row['publication_status'] ?? 'published',
            'first_opened_at' => $row['first_opened_at'],
            'completed_at' => $row['completed_at'],
            'updated_at' => $row['updated_at'],
        ];
    }

    private function formatPracticeRow(array $row): array
    {
        return [
            'session_id' => (int) $row['session_id'],
            'material_id' => (int) $row['material_id'],
            'material_title' => $row['material_title'],
            'practice_type' => $row['practice_type'],
            'assessment_status' => 'not_assessed',
            'started_at' => $row['started_at'],
            'ended_at' => $row['ended_at'],
            'duration_seconds' => $row['duration_seconds'] === null
                ? null
                : (int) $row['duration_seconds'],
        ];
    }
}
